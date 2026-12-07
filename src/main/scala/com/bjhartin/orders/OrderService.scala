package com.bjhartin.orders

import cats.MonadThrow
import cats.effect.Clock
import cats.effect.std.UUIDGen
import cats.syntax.flatMap.*
import cats.syntax.functor.*
import com.bjhartin.orders.models.{NewOrder, Order, OrderStatus}

import java.util.UUID

trait OrderService[F[_]] {
  def createOrder(newOrder: NewOrder): F[Either[OrderError, Order]]
  def getOrderById(id: UUID): F[Either[OrderError, Order]]
  def replaceOrderById(id: UUID, newOrder: NewOrder): F[Either[OrderError, Order]]
  def deleteOrderById(id: UUID): F[Either[OrderError, Unit]]
}

object OrderService {
  private val CurrencyCode = "[A-Z]{3}".r

  private def validate(newOrder: NewOrder): Either[OrderError, NewOrder] =
    if (newOrder.total.isNaN || newOrder.total.isInfinite || newOrder.total < 0)
      Left(OrderError.Invalid("total must be a non-negative number"))
    else if (newOrder.currency.exists(c => CurrencyCode.matches(c) == false))
      Left(OrderError.Invalid("currency must be an ISO 4217 code"))
    else Right(newOrder)

  def apply[F[_]: MonadThrow: Clock: UUIDGen](repo: OrderRepository[F]): OrderService[F] =
    new OrderService[F] {
      def createOrder(newOrder: NewOrder): F[Either[OrderError, Order]] =
        validate(newOrder) match {
          case Left(error) => MonadThrow[F].pure(Left(error))
          case Right(valid) =>
            for {
              id <- UUIDGen[F].randomUUID
              now <- Clock[F].realTimeInstant
              order = Order(id, OrderStatus.Pending, valid.total, valid.currency, now)
              _ <- repo.save(order)
            } yield Right(order)
        }

      def getOrderById(id: UUID): F[Either[OrderError, Order]] =
        repo.find(id).map(_.toRight(OrderError.NotFound(id)))

      def replaceOrderById(id: UUID, newOrder: NewOrder): F[Either[OrderError, Order]] =
        validate(newOrder) match {
          case Left(error) => MonadThrow[F].pure(Left(error))
          case Right(valid) =>
            repo
              .update(id)(_.copy(total = valid.total, currency = valid.currency))
              .map(_.toRight(OrderError.NotFound(id)))
        }

      def deleteOrderById(id: UUID): F[Either[OrderError, Unit]] =
        repo.remove(id).map(removed => Either.cond(removed, (), OrderError.NotFound(id)))
    }
}
