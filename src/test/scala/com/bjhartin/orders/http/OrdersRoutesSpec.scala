package com.bjhartin.orders.http

import cats.effect.IO
import cats.effect.testing.scalatest.AsyncIOSpec
import com.bjhartin.orders.models.{Amount, Order, OrderStatus}
import com.bjhartin.orders.OrderValidator.given
import com.bjhartin.orders.{OrderRepository, OrderService}
import io.circe.Json
import io.circe.syntax.*
import org.http4s.*
import org.http4s.circe.CirceEntityDecoder.*
import org.http4s.circe.CirceEntityEncoder.*
import org.http4s.implicits.*
import org.scalatest.freespec.AsyncFreeSpec
import org.typelevel.ci.*

import java.time.Instant
import java.util.UUID

class OrdersRoutesSpec extends AsyncFreeSpec with AsyncIOSpec {
  private val now = Instant.parse("2026-01-01T00:00:00Z")
  private val version = ci"endpoint_version"

  private def order(status: OrderStatus): IO[Order] =
    IO.fromEither(Amount.from(12.5).left.map(v => new IllegalStateException(v.message)))
      .map(
        Order(UUID.randomUUID(), status, _, None, now)
      )

  private def app: IO[(OrderRepository[IO], Request[IO] => IO[Response[IO]])] =
    OrderRepository.inMemory[IO].map { repo =>
      (
        repo,
        (req: Request[IO]) =>
          new OrdersRoutes[IO](OrderService[IO](repo)).routes.orNotFound.run(req)
      )
    }

  private def versionOf(res: Response[IO]): Option[String] =
    res.headers.get(version).map(_.head.value)

  private val body = Json.obj("total" -> 12.5.asJson, "currency" -> "USD".asJson)

  "OrdersRoutes" - {
    "[createOrder] returns 201 with Location, the order, and the version header" in {
      app.flatMap { (_, run) =>
        run(Request[IO](Method.POST, uri"/orders").withEntity(body)).flatMap { res =>
          res.as[Order].map { created =>
            assert(
              res.status == Status.Created &&
                res.headers
                  .get(ci"Location")
                  .map(_.head.value)
                  .contains(s"/orders/${created.id}") &&
                created.status == OrderStatus.Pending &&
                versionOf(res).contains("1")
            )
          }
        }
      }
    }

    "[createOrder] returns 400 for a body the models reject" in {
      app.flatMap { (_, run) =>
        val bad = Json.obj("total" -> 1.asJson, "currency" -> "usd".asJson)
        val malformed = Request[IO](Method.POST, uri"/orders").withEntity("{nope")
        for {
          r1 <- run(Request[IO](Method.POST, uri"/orders").withEntity(bad))
          r2 <- run(malformed)
          r3 <- run(
            Request[IO](Method.POST, uri"/orders").withEntity(Json.obj("total" -> (-1).asJson))
          )
        } yield {
          assert(
            List(r1, r2, r3).forall(r =>
              r.status == Status.BadRequest && versionOf(r).contains("1")
            )
          )
        }
      }
    }

    "[getOrderById] returns 200 for a known id and 404 for an unknown one" in {
      app.flatMap { (repo, run) =>
        for {
          o <- order(OrderStatus.Paid)
          _ <- repo.insert(o)
          found <- run(Request[IO](Method.GET, Uri.unsafeFromString(s"/orders/${o.id}")))
          body <- found.as[Order]
          missing <- run(
            Request[IO](Method.GET, Uri.unsafeFromString(s"/orders/${UUID.randomUUID()}"))
          )
          notUuid <- run(Request[IO](Method.GET, uri"/orders/abc"))
        } yield {
          assert(
            found.status == Status.Ok && body == o && versionOf(found).contains("1") &&
              missing.status == Status.NotFound && versionOf(missing).contains("1") &&
              notUuid.status == Status.NotFound && versionOf(notUuid).contains("1")
          )
        }
      }
    }

    "[replaceOrderById] returns 200, 400, 404 and 409" in {
      app.flatMap { (repo, run) =>
        def put(id: UUID, json: Json) =
          run(Request[IO](Method.PUT, Uri.unsafeFromString(s"/orders/$id")).withEntity(json))
        for {
          open <- order(OrderStatus.Pending)
          shipped <- order(OrderStatus.Shipped)
          _ <- repo.insert(open)
          _ <- repo.insert(shipped)
          ok <- put(open.id, body)
          updated <- ok.as[Order]
          bad <- put(open.id, Json.obj("total" -> 1.asJson, "currency" -> "euro".asJson))
          missing <- put(UUID.randomUUID(), body)
          conflict <- put(shipped.id, body)
        } yield {
          assert(
            ok.status == Status.Ok && updated.id == open.id &&
              bad.status == Status.BadRequest && missing.status == Status.NotFound &&
              conflict.status == Status.Conflict &&
              List(ok, bad, missing, conflict).forall(versionOf(_).contains("1"))
          )
        }
      }
    }

    "[deleteOrderById] returns 204 then 404" in {
      app.flatMap { (repo, run) =>
        for {
          o <- order(OrderStatus.Pending)
          req = Request[IO](Method.DELETE, Uri.unsafeFromString(s"/orders/${o.id}"))
          _ <- repo.insert(o)
          first <- run(req)
          second <- run(req)
        } yield {
          assert(
            first.status == Status.NoContent && versionOf(first).contains("1") &&
              second.status == Status.NotFound && versionOf(second).contains("1")
          )
        }
      }
    }

    "serves a request without endpoint_version as the default version 1, and accepts an explicit 1" in {
      app.flatMap { (_, run) =>
        val withHeader = Request[IO](Method.POST, uri"/orders")
          .withEntity(body)
          .putHeaders(Header.Raw(version, "1"))
        val without = Request[IO](Method.POST, uri"/orders").withEntity(body)
        for {
          r1 <- run(without)
          r2 <- run(withHeader)
        } yield assert(
          List(r1, r2).forall(r => r.status == Status.Created && versionOf(r).contains("1"))
        )
      }
    }
  }
}
