package com.bjhartin.specs

import cats.effect.{IO, Ref, Resource}
import com.bjhartin.orders.OrderValidator.given
import com.bjhartin.orders.http.OrdersRoutes
import com.bjhartin.orders.models.Order
import com.bjhartin.orders.{OrderRepository, OrderService}
import com.comcast.ip4s.{host, port}
import io.circe.{Json, parser}
import org.http4s.*
import org.http4s.circe.CirceEntityEncoder.*
import org.http4s.client.Client
import org.http4s.ember.client.EmberClientBuilder
import org.http4s.ember.server.EmberServerBuilder
import org.typelevel.ci.*

import java.time.Instant

/** Binds the world to the real routes served over HTTP, with a fresh in-memory repository. */
object OrdersHttpWorld {
  private val version = Header.Raw(ci"endpoint_version", "1")

  // A cell that parses as a JSON number is a number, anything else a string, so malformed values reach the server unchanged.
  private def cell(raw: String): Json =
    parser.parse(raw).toOption.filter(_.isNumber).getOrElse(Json.fromString(raw))

  private def body(row: Map[String, String]): Json =
    Json.obj(row.toList.filter(_._2.nonEmpty).map((k, v) => k -> cell(v))*)

  private def world(
      repo: OrderRepository[IO],
      client: Client[IO],
      baseUri: Uri,
      last: Ref[IO, Option[(Method, Status, Json)]]
  ): OrdersWorld = new OrdersWorld {
    private def call(request: Request[IO]): IO[Unit] =
      client.run(request.putHeaders(version)).use { res =>
        res.bodyText.compile.string.flatMap { text =>
          last.set(Some((request.method, res.status, parser.parse(text).getOrElse(Json.Null))))
        }
      }

    private def orderUri(id: String): Uri = baseUri / "orders" / id

    def seed(order: Map[String, String]): IO[Unit] =
      IO.fromEither(
        body(order + ("createdAt" -> Instant.EPOCH.toString)).as[Order]
      ).flatMap(repo.insert)
        .void

    def place(order: Map[String, String]): IO[Unit] =
      call(Request[IO](Method.POST, baseUri / "orders").withEntity(body(order)))

    def read(id: String): IO[Unit] = call(Request[IO](Method.GET, orderUri(id)))

    def replace(id: String, order: Map[String, String]): IO[Unit] =
      call(Request[IO](Method.PUT, orderUri(id)).withEntity(body(order)))

    def delete(id: String): IO[Unit] = call(Request[IO](Method.DELETE, orderUri(id)))

    def outcome: IO[Outcome] =
      last.get.flatMap {
        case Some((method, status, _)) =>
          (method, status.code) match {
            case (_, 201)          => IO.pure(Outcome.Created)
            case (Method.PUT, 200) => IO.pure(Outcome.Replaced)
            case (_, 204)          => IO.pure(Outcome.Deleted)
            case (_, 200)          => IO.pure(Outcome.Found)
            case (_, 404)          => IO.pure(Outcome.NotFound)
            case (_, 400)          => IO.pure(Outcome.Rejected)
            case (_, 409)          => IO.pure(Outcome.AlreadyShipped)
            case (_, other) => IO.raiseError(new IllegalStateException(s"Unexpected status $other"))
          }
        case None => IO.raiseError(new IllegalStateException("No request was made"))
      }

    def status: IO[Option[String]] =
      last.get.map(_.flatMap((_, _, json) => json.hcursor.get[String]("status").toOption))
  }

  def acquire: IO[(OrdersWorld, IO[Unit])] =
    (for {
      repo <- Resource.eval(OrderRepository.inMemory[IO])
      routes = new OrdersRoutes[IO](OrderService[IO](repo)).routes
      server <- EmberServerBuilder
        .default[IO]
        .withHost(host"localhost")
        .withPort(port"0")
        .withHttpApp(routes.orNotFound)
        .build
      client <- EmberClientBuilder.default[IO].build
      last <- Resource.eval(Ref.of[IO, Option[(Method, Status, Json)]](None))
    } yield world(repo, client, server.baseUri, last)).allocated
}
