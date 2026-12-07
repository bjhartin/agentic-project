package com.bjhartin.orders

import cats.MonadThrow
import cats.effect.Clock
import cats.effect.std.UUIDGen
import cats.syntax.flatMap.*
import cats.syntax.functor.*
import com.bjhartin.orders.models.{NewOrder, Order, OrderStatus}

import java.util.UUID

/** Every input is already valid: patterns, ranges and cross-field rules are enforced by the models
  * at decode.
  */
trait OrderService[F[_]] {
  def createOrder(newOrder: NewOrder): F[Either[OrderError, Order]]
  def getOrderById(id: UUID): F[Either[OrderError, Order]]
  def replaceOrderById(id: UUID, newOrder: NewOrder): F[Either[OrderError, Order]]
  def deleteOrderById(id: UUID): F[Either[OrderError, Unit]]
}

object OrderService {
  private val Shipped = Set(OrderStatus.Shipped, OrderStatus.Delivered)

  def apply[F[_]: MonadThrow: Clock: UUIDGen](repo: OrderRepository[F]): OrderService[F] =
    new OrderService[F] {
      def createOrder(newOrder: NewOrder): F[Either[OrderError, Order]] =
        for {
          id <- UUIDGen[F].randomUUID
          now <- Clock[F].realTimeInstant
          order = Order(id, OrderStatus.Pending, newOrder.total, newOrder.currency, now)
          inserted <- repo.insert(order)
        } yield Either.cond(inserted, order, OrderError.Duplicate(id))

      def getOrderById(id: UUID): F[Either[OrderError, Order]] =
        repo.find(id).map(_.toRight(OrderError.NotFound(id)))

      // NotFound first, then the state rule: a shipped order can no longer be replaced.
      def replaceOrderById(id: UUID, newOrder: NewOrder): F[Either[OrderError, Order]] =
        repo
          .update(id) { existing =>
            if (Shipped.contains(existing.status))
              Left(OrderError.AlreadyShipped(id, existing.status))
            else Right(existing.copy(total = newOrder.total, currency = newOrder.currency))
          }
          .map(_.toRight(OrderError.NotFound(id)).flatten)

      def deleteOrderById(id: UUID): F[Either[OrderError, Unit]] =
        repo.remove(id).map(removed => Either.cond(removed, (), OrderError.NotFound(id)))
    }
}
