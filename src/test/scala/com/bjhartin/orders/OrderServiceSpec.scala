package com.bjhartin.orders

import cats.effect.IO
import cats.syntax.all.*
import cats.effect.testing.scalatest.AsyncIOSpec
import com.bjhartin.orders.models.Arbitraries.given
import com.bjhartin.orders.models.{NewOrder, OrderStatus}
import java.util.UUID
import org.scalacheck.effect.PropF
import org.scalatest.freespec.AsyncFreeSpec
import org.scalatest.matchers.should.Matchers

class OrderServiceSpec extends AsyncFreeSpec with AsyncIOSpec with Matchers:

  private val service: IO[OrderService[IO]] = OrderRepository.inMemory[IO].map(OrderService[IO](_))
  private val valid = NewOrder(total = 12.5, currency = Some("USD"))

  "createOrder" - {
    "creates a pending order that can be fetched" in {
      service.flatMap { s =>
        for
          created <- s.createOrder(valid)
          fetched <- created.traverse(o => s.getOrderById(o.id)).map(_.flatten)
        yield (created.map(_.status), fetched) shouldBe (Right(OrderStatus.Pending), created)
      }
    }

    "rejects a negative total" in {
      service.flatMap(_.createOrder(valid.copy(total = -1.0))).asserting {
        _ shouldBe Left(OrderError.Invalid("total must not be negative"))
      }
    }

    "round-trips any valid order" in {
      service.flatMap { s =>
        PropF
          .forAllF { (generated: NewOrder) =>
            val n = generated.copy(total = generated.total.abs)
            s.createOrder(n)
              .map(r =>
                PropF.boolean[IO](r.map(o => (o.total, o.currency)) == Right((n.total, n.currency)))
              )
          }
          .check()
          .asserting(r => assert(r.passed))
      }
    }
  }

  "getOrderById" - {
    "reports NotFound for an unknown id" in {
      val id = UUID.randomUUID()
      service.flatMap(_.getOrderById(id)).asserting(_ shouldBe Left(OrderError.NotFound(id)))
    }
  }

  "replaceOrderById" - {
    "updates total and currency but keeps id, status and createdAt" in {
      service.flatMap { s =>
        for
          created <- s.createOrder(valid).map(_.toOption.get)
          replaced <- s.replaceOrderById(created.id, NewOrder(total = 1.0, currency = None))
        yield replaced shouldBe Right(created.copy(total = 1.0, currency = None))
      }
    }

    "reports NotFound for an unknown id" in {
      val id = UUID.randomUUID()
      service
        .flatMap(_.replaceOrderById(id, valid))
        .asserting(_ shouldBe Left(OrderError.NotFound(id)))
    }
  }

  "deleteOrderById" - {
    "deletes once, then reports NotFound" in {
      service.flatMap { s =>
        for
          created <- s.createOrder(valid).map(_.toOption.get)
          first <- s.deleteOrderById(created.id)
          second <- s.deleteOrderById(created.id)
        yield (first, second) shouldBe (Right(()), Left(OrderError.NotFound(created.id)))
      }
    }
  }
