package com.bjhartin.orders

import cats.effect.IO
import cats.effect.testing.scalatest.AsyncIOSpec
import com.bjhartin.orders.models.Arbitraries.given
import com.bjhartin.orders.models.{NewOrder, OrderStatus}
import org.scalacheck.{Arbitrary, Gen, Test}
import org.scalatest.Assertion
import org.scalatest.freespec.AsyncFreeSpec
import org.scalatest.matchers.should.Matchers
import org.scalacheck.effect.PropF

import java.util.UUID

class OrderServiceSpec extends AsyncFreeSpec with AsyncIOSpec with Matchers {
  private val validOrder: Gen[NewOrder] =
    Arbitrary.arbitrary[NewOrder].flatMap { n =>
      Gen.oneOf(Some("USD"), Some("EUR"), None).map(c => n.copy(total = n.total.abs, currency = c))
    }

  private val service: IO[OrderService[IO]] =
    OrderRepository.inMemory[IO].map(OrderService[IO](_))

  private def property(prop: PropF[IO]): IO[Assertion] =
    prop.check().map(result => (result.status == Test.Passed) shouldBe true)

  private def forAllIO[A](g: Gen[A])(f: A => IO[Boolean]): PropF[IO] =
    PropF.forAllF(g)(a => f(a).map(PropF.boolean[IO]))

  private def forAllIO[A, B](ga: Gen[A], gb: Gen[B])(f: (A, B) => IO[Boolean]): PropF[IO] =
    PropF.forAllF(ga, gb)((a, b) => f(a, b).map(PropF.boolean[IO]))

  "OrderService" - {
    "createOrder returns a pending order that getOrderById can read back" in property(
      forAllIO(validOrder) { newOrder =>
        for {
          svc <- service
          created <- svc.createOrder(newOrder)
          order = created.toOption.get
          fetched <- svc.getOrderById(order.id)
        } yield order.status == OrderStatus.Pending &&
          order.total == newOrder.total &&
          order.currency == newOrder.currency &&
          fetched == Right(order)
      }
    )

    "createOrder rejects a negative total" in {
      for {
        svc <- service
        result <- svc.createOrder(NewOrder(total = -1.0))
      } yield result.isLeft shouldBe true
    }

    "createOrder rejects a malformed currency" in {
      for {
        svc <- service
        result <- svc.createOrder(NewOrder(total = 1.0, currency = Some("dollars")))
      } yield result.isLeft shouldBe true
    }

    "getOrderById reports NotFound for an unknown id" in property(
      forAllIO(Arbitrary.arbitrary[UUID]) { id =>
        service.flatMap(_.getOrderById(id)).map(_ == Left(OrderError.NotFound(id)))
      }
    )

    "replaceOrderById replaces total and currency but keeps id, status and createdAt" in property(
      forAllIO(validOrder, validOrder) { (first, second) =>
        for {
          svc <- service
          created <- svc.createOrder(first)
          original = created.toOption.get
          replaced <- svc.replaceOrderById(original.id, second)
          fetched <- svc.getOrderById(original.id)
        } yield {
          val expected = Right(original.copy(total = second.total, currency = second.currency))
          replaced == expected && fetched == expected
        }
      }
    )

    "replaceOrderById reports NotFound for an unknown id" in property(
      forAllIO(validOrder, Arbitrary.arbitrary[UUID]) { (newOrder, id) =>
        service
          .flatMap(_.replaceOrderById(id, newOrder))
          .map(_ == Left(OrderError.NotFound(id)))
      }
    )

    "replaceOrderById rejects an invalid order and leaves the stored one unchanged" in {
      for {
        svc <- service
        created <- svc.createOrder(NewOrder(total = 5.0))
        original = created.toOption.get
        replaced <- svc.replaceOrderById(original.id, NewOrder(total = -5.0))
        fetched <- svc.getOrderById(original.id)
      } yield (replaced.isLeft, fetched) shouldBe (true, Right(original))
    }

    "deleteOrderById removes the order, and a second delete is NotFound" in property(
      forAllIO(validOrder) { newOrder =>
        for {
          svc <- service
          created <- svc.createOrder(newOrder)
          id = created.toOption.get.id
          first <- svc.deleteOrderById(id)
          afterDelete <- svc.getOrderById(id)
          second <- svc.deleteOrderById(id)
        } yield first == Right(()) &&
          afterDelete == Left(OrderError.NotFound(id)) &&
          second == Left(OrderError.NotFound(id))
      }
    )
  }
}
