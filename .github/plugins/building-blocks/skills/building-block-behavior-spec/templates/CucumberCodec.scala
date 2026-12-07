package com.bjhartin.testing.cucumber

import cats.effect.{IO, Ref}
import io.circe.{Codec, Json, JsonObject}
import io.circe.CursorOp.DownField
import io.circe.parser.parse

import java.time.Instant
import java.util.UUID
import scala.annotation.tailrec

/** Converts a Gherkin table row (header -> cell) to and from a domain type, via its circe Codec. */
trait CucumberCodec[A]:
  def fromRow(row: Map[String, String]): Either[String, A]
  def toRow(a: A): Map[String, String]

object CucumberCodec:
  def apply[A](using c: CucumberCodec[A]): CucumberCodec[A] = c

  given derived[A](using codec: Codec[A]): CucumberCodec[A] with
    // Cells are strings. Start with every cell as a string so "123" stays a string for string
    // fields; each field the codec rejects is retried as parsed JSON (number, boolean, nested value).
    def fromRow(row: Map[String, String]): Either[String, A] =
      @tailrec def go(json: JsonObject, retried: Set[String]): Either[String, A] =
        codec.decodeJson(Json.fromJsonObject(json)) match
          case Right(a) => Right(a)
          case Left(failure) =>
            val field = failure.history.collectFirst { case DownField(name) => name }
            field.filter(f => row.contains(f) && !retried(f)).flatMap(f => parse(row(f)).toOption.map(f -> _)) match
              case Some((f, parsed)) => go(json.add(f, parsed), retried + f)
              case None => Left(failure.getMessage)
      go(JsonObject.fromMap(row.view.mapValues(Json.fromString).toMap), Set.empty)

    def toRow(a: A): Map[String, String] =
      codec(a).asObject.fold(Map.empty[String, String])(
        _.toMap.map((k, j) => k -> j.asString.getOrElse(j.noSpaces))
      )

/** Replaces `{name}` and `{name:ref}` placeholders. Named refs are stable within a scenario. */
final class Interpolator private (
    generators: Map[String, IO[String]],
    refs: Ref[IO, Map[String, String]]
):
  private val Placeholder = raw"\{([a-z]+)(?::([A-Za-z0-9_-]+))?\}".r

  def apply(cell: String): IO[String] =
    Placeholder.findAllMatchIn(cell).toList.foldLeft(IO.pure(cell)) { (acc, m) =>
      acc.flatMap { s =>
        val kind = m.group(1)
        val ref = Option(m.group(2))
        generators.get(kind) match
          case None => IO.pure(s)
          case Some(gen) => value(kind, ref, gen).map(v => s.replace(m.matched, v))
      }
    }

  def row(r: Map[String, String]): IO[Map[String, String]] =
    r.toList.traverseCells(apply).map(_.toMap)

  private def value(kind: String, ref: Option[String], gen: IO[String]): IO[String] =
    ref match
      case None => gen
      case Some(name) =>
        val key = s"$kind:$name"
        refs.get.flatMap(_.get(key) match
          case Some(v) => IO.pure(v)
          case None => gen.flatMap(v => refs.update(_ + (key -> v)).as(v)))

  extension (cells: List[(String, String)])
    private def traverseCells(f: String => IO[String]): IO[List[(String, String)]] =
      import cats.syntax.all.*
      cells.traverse((k, v) => f(v).map(k -> _))

object Interpolator:
  val defaults: Map[String, IO[String]] = Map(
    "uuid" -> IO(UUID.randomUUID().toString),
    "now" -> IO(Instant.now().toString)
  )

  /** Add generators (e.g. "email" -> ...) via `extra`; they are usable as `{email}` / `{email:name}`. */
  def create(extra: Map[String, IO[String]] = Map.empty): IO[Interpolator] =
    Ref.of[IO, Map[String, String]](Map.empty).map(new Interpolator(defaults ++ extra, _))
