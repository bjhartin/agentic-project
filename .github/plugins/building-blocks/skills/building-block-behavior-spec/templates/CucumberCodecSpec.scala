package com.bjhartin.testing.cucumber

import cats.effect.unsafe.implicits.global
import io.circe.Codec
import org.scalatest.funsuite.AnyFunSuite

final class CucumberCodecSpec extends AnyFunSuite:
  final case class Sample(id: String, count: Int, active: Boolean, tags: List[String]) derives Codec.AsObject

  test("decodes string cells into numbers, booleans and nested JSON") {
    val row = Map("id" -> "123", "count" -> "3", "active" -> "true", "tags" -> """["a","b"]""")
    assert(CucumberCodec[Sample].fromRow(row) == Right(Sample("123", 3, true, List("a", "b"))))
  }

  test("round-trips through a row") {
    val s = Sample("x", 1, false, List("t"))
    assert(CucumberCodec[Sample].fromRow(CucumberCodec[Sample].toRow(s)) == Right(s))
  }

  test("reports an undecodable row as Left") {
    assert(CucumberCodec[Sample].fromRow(Map("id" -> "x")).isLeft)
  }

  test("{uuid:name} is stable within an interpolator, {uuid} is not") {
    val result = (for
      i <- Interpolator.create()
      a <- i("{uuid:alice}")
      b <- i("{uuid:alice}")
      c <- i("{uuid}")
      d <- i("{uuid}")
    yield (a, b, c, d)).unsafeRunSync()
    assert(result._1 == result._2 && result._3 != result._4)
  }

  test("unknown placeholders are left alone and extra generators work") {
    val out = (for
      i <- Interpolator.create(Map("fixed" -> cats.effect.IO.pure("42")))
      a <- i("{fixed}-{nope}")
    yield a).unsafeRunSync()
    assert(out == "42-{nope}")
  }
