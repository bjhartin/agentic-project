package com.bjhartin.orders

import cats.effect.IO
import cats.effect.testing.scalatest.AsyncIOSpec
import com.bjhartin.orders.models.Arbitraries.given
import com.bjhartin.orders.models.{NewOrder, Order, OrderStatus}
import com.bjhartin.testing.PropertyIO
import org.scalacheck.Arbitrary
import org.scalatest.freespec.AsyncFreeSpec

import java.util.UUID

class OrderServiceSpec extends AsyncFreeSpec with AsyncIOSpec with PropertyIO {
  private final case class Fixture(repo: OrderRepository[IO], svc: OrderService[IO])

  private val setup: IO[Fixture] =
    OrderRepository.inMemory[IO].map(repo => Fixture(repo, OrderService[IO](repo)))

  private val newOrder = Arbitrary.arbitrary[NewOrder]
  private val order = Arbitrary.arbitrary[Order]
  private val uuid = Arbitrary.arbitrary[UUID]

  "OrderService" - {
    "createOrder returns a pending order that getOrderById reads back" in property(
      forAllIO(newOrder) { n =>
        for {
          fx <- setup
          created <- fx.svc.createOrder(n)
          fetched <- created.fold(e => IO.pure(Left(e)), o => fx.svc.getOrderById(o.id))
        } yield created.exists(o =>
          o.status == OrderStatus.Pending && o.total == n.total && o.currency == n.currency
        ) && fetched == created
      }
    )

    "getOrderById reports NotFound for an unknown id" in property(
      forAllIO(uuid) { id =>
        setup.flatMap(_.svc.getOrderById(id)).map(_ == Left(OrderError.NotFound(id)))
      }
    )

    "replaceOrderById replaces total and currency but keeps id, status and createdAt" in property(
      forAllIO(order, newOrder) { (existing, n) =>
        val pending = existing.copy(status = OrderStatus.Paid)
        for {
          fx <- setup
          _ <- fx.repo.insert(pending)
          replaced <- fx.svc.replaceOrderById(pending.id, n)
          fetched <- fx.svc.getOrderById(pending.id)
          expected = Right(pending.copy(total = n.total, currency = n.currency))
        } yield replaced == expected && fetched == expected
      }
    )

    "replaceOrderById reports NotFound for an unknown id" in property(
      forAllIO(newOrder, uuid) { (n, id) =>
        setup.flatMap(_.svc.replaceOrderById(id, n)).map(_ == Left(OrderError.NotFound(id)))
      }
    )

    "replaceOrderById refuses a shipped order and leaves it unchanged" in property(
      forAllIO(order, newOrder) { (existing, n) =>
        val shipped = existing.copy(status = OrderStatus.Shipped)
        for {
          fx <- setup
          _ <- fx.repo.insert(shipped)
          replaced <- fx.svc.replaceOrderById(shipped.id, n)
          fetched <- fx.svc.getOrderById(shipped.id)
        } yield replaced == Left(OrderError.AlreadyShipped(shipped.id, OrderStatus.Shipped)) &&
          fetched == Right(shipped)
      }
    )

    "deleteOrderById removes the order, and a second delete is NotFound" in property(
      forAllIO(newOrder) { n =>
        for {
          fx <- setup
          created <- fx.svc.createOrder(n)
          id = created.fold(_ => UUID.randomUUID, _.id)
          first <- fx.svc.deleteOrderById(id)
          afterDelete <- fx.svc.getOrderById(id)
          second <- fx.svc.deleteOrderById(id)
        } yield first == Right(()) &&
          afterDelete == Left(OrderError.NotFound(id)) &&
          second == Left(OrderError.NotFound(id))
      }
    )
  }

  "OrderRepository.insert" - {
    "reports false and keeps the stored order when the id is taken" in property(
      forAllIO(order, order) { (first, other) =>
        val second = other.copy(id = first.id)
        for {
          fx <- setup
          inserted <- fx.repo.insert(first)
          again <- fx.repo.insert(second)
          stored <- fx.repo.find(first.id)
        } yield inserted && !again && stored.contains(first)
      }
    )
  }
}
