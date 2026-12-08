package com.bjhartin.orders.http

import cats.effect.IO
import cats.effect.testing.scalatest.AsyncIOSpec
import com.bjhartin.orders.models.Arbitraries.given
import com.bjhartin.orders.models.{Order, OrderStatus}
import com.bjhartin.orders.{OrderRepository, OrderService}
import io.circe.Json
import org.http4s.circe.CirceEntityDecoder.*
import org.http4s.circe.CirceEntityEncoder.*
import org.http4s.syntax.literals.*
import org.http4s.{Method, Request, Response, Status, Uri}
import org.scalacheck.Arbitrary
import org.scalatest.freespec.AsyncFreeSpec
import org.typelevel.ci.*

import java.util.UUID

// Test names carry [operationId]; checks.sh requires one per contract operation.
class OrderRoutesSpec extends AsyncFreeSpec with AsyncIOSpec {
  private final case class Fixture(repo: OrderRepository[IO], call: Request[IO] => IO[Response[IO]])

  private val setup: IO[Fixture] =
    OrderRepository.inMemory[IO].map { repo =>
      Fixture(repo, new OrderRoutes[IO](OrderService[IO](repo)).routes.orNotFound.run)
    }

  private val order: IO[Order] = IO(Arbitrary.arbitrary[Order].sample.get)
  private val newOrder = Json.obj("total" -> Json.fromDouble(12.5).get, "currency" -> Json.fromString("USD"))
  private def orderUri(id: UUID): Uri = uri"/orders" / id.toString
  private def post(body: Json) = Request[IO](Method.POST, uri"/orders").withEntity(body)

  "OrderRoutes" - {
    "[createOrder] returns 201, a Location and the pending order" in {
      for {
        fx <- setup
        res <- fx.call(post(newOrder))
        body <- res.as[Json]
        id = body.hcursor.get[UUID]("id").toOption
      } yield assert(
        res.status == Status.Created &&
          id.exists(i => res.headers.get(ci"Location").exists(_.head.value == orderUri(i).renderString)) &&
          body.hcursor.get[String]("status") == Right("pending")
      )
    }

    "[createOrder] returns 400 for a malformed currency" in {
      setup.flatMap(_.call(post(Json.obj("total" -> Json.fromInt(1), "currency" -> Json.fromString("usd"))))).map(r =>
        assert(r.status == Status.BadRequest)
      )
    }

    "[getOrderById] returns the created order and 404 for an unknown id" in {
      for {
        fx <- setup
        created <- fx.call(post(newOrder)).flatMap(_.as[Json])
        id = created.hcursor.get[UUID]("id").getOrElse(UUID.randomUUID())
        found <- fx.call(Request[IO](Method.GET, orderUri(id)))
        foundBody <- found.as[Json]
        missing <- fx.call(Request[IO](Method.GET, orderUri(UUID.randomUUID())))
      } yield assert(found.status == Status.Ok && foundBody == created && missing.status == Status.NotFound)
    }

    "[replaceOrderById] returns 200 for a pending order, 404 for unknown, 409 once shipped" in {
      for {
        fx <- setup
        created <- fx.call(post(newOrder)).flatMap(_.as[Json])
        id = created.hcursor.get[UUID]("id").getOrElse(UUID.randomUUID())
        replaced <- fx.call(Request[IO](Method.PUT, orderUri(id)).withEntity(newOrder))
        missing <- fx.call(Request[IO](Method.PUT, orderUri(UUID.randomUUID())).withEntity(newOrder))
        shipped <- order.map(_.copy(status = OrderStatus.Shipped))
        _ <- fx.repo.insert(shipped)
        conflict <- fx.call(Request[IO](Method.PUT, orderUri(shipped.id)).withEntity(newOrder))
      } yield assert(
        replaced.status == Status.Ok && missing.status == Status.NotFound && conflict.status == Status.Conflict
      )
    }

    "[deleteOrderById] returns 204 once, then 404" in {
      for {
        fx <- setup
        created <- fx.call(post(newOrder)).flatMap(_.as[Json])
        id = created.hcursor.get[UUID]("id").getOrElse(UUID.randomUUID())
        first <- fx.call(Request[IO](Method.DELETE, orderUri(id)))
        second <- fx.call(Request[IO](Method.DELETE, orderUri(id)))
      } yield assert(first.status == Status.NoContent && second.status == Status.NotFound)
    }

    "every response carries the endpoint_version header" in {
      setup.flatMap(_.call(Request[IO](Method.GET, orderUri(UUID.randomUUID())))).map(r =>
        assert(r.headers.get(ci"endpoint_version").exists(_.head.value == "1"))
      )
    }

    "a request without endpoint_version is served with the default version" in {
      for {
        fx <- setup
        res <- fx.call(post(newOrder))
      } yield assert(res.status == Status.Created && res.headers.get(ci"endpoint_version").exists(_.head.value == "1"))
    }
  }
}
