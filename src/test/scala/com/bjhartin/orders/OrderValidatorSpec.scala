package com.bjhartin.orders

import com.bjhartin.orders.OrderValidator.given
import com.bjhartin.orders.models.*
import com.bjhartin.orders.models.Arbitraries.given
import io.circe.syntax.*
import org.scalatest.freespec.AnyFreeSpec
import org.scalatest.matchers.should.Matchers
import org.scalatestplus.scalacheck.ScalaCheckPropertyChecks

import java.time.Instant

class OrderValidatorSpec extends AnyFreeSpec with Matchers with ScalaCheckPropertyChecks {
  private val validator = summon[Validator[Order]]
  private val createdAt = Instant.parse("2026-01-01T00:00:00Z")

  private def order(shippedAt: Option[Instant]): Order =
    summon[org.scalacheck.Arbitrary[Order]].arbitrary.sample
      .getOrElse(fail("no sample"))
      .copy(createdAt = createdAt, shippedAt = shippedAt)

  "OrderValidator" - {
    "accepts an order that has not shipped" in {
      validator.validate(order(None)).isValid shouldBe true
    }

    "accepts shippedAt equal to or after createdAt" in {
      List(createdAt, createdAt.plusSeconds(1)).map(at =>
        validator.validate(order(Some(at))).isValid
      ) shouldBe List(true, true)
    }

    "rejects shippedAt before createdAt with a Violation on shippedAt" in {
      validator
        .validate(order(Some(createdAt.minusSeconds(1))))
        .toEither
        .left
        .map(_.toList) shouldBe
        Left(List(Violation("shippedAt", "must not be before createdAt")))
    }

    "makes the Order codec reject JSON whose shippedAt precedes createdAt" in {
      val shipped = order(Some(createdAt.minusSeconds(1)))
      val json = shipped
        .copy(shippedAt = Some(createdAt))
        .asJson
        .mapObject(
          _.add("shippedAt", createdAt.minusSeconds(1).asJson)
        )
      json.as[Order].isLeft shouldBe true
    }

    "makes the codec reject malformed constrained values" in {
      val good = order(None).asJson
      List("currency" -> "usd".asJson, "total" -> (-1.0).asJson).map { (field, value) =>
        good.mapObject(_.add(field, value)).as[Order].isLeft
      } shouldBe List(true, true)
    }

    "keeps accepted orders valid through a JSON round trip" in forAll { (o: Order) =>
      o.asJson.as[Order] shouldBe Right(o)
    }
  }
}
