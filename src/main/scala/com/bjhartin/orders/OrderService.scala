package com.bjhartin.orders

import cats.MonadThrow
import cats.data.EitherT
import cats.effect.std.UUIDGen
import cats.effect.Clock
import cats.syntax.all.*
import com.bjhartin.orders.models.{NewOrder, Order, OrderStatus}
import java.util.UUID

/** The orders contract as an algebra: one method per operationId, failures as `Left[OrderError]`.
  */
trait OrderService[F[_]]:
  def createOrder(order: NewOrder): F[Either[OrderError, Order]]
  def getOrderById(id: UUID): F[Either[OrderError, Order]]
  def replaceOrderById(id: UUID, order: NewOrder): F[Either[OrderError, Order]]
  def deleteOrderById(id: UUID): F[Either[OrderError, Unit]]

object OrderService:

  def apply[F[_]: MonadThrow: Clock: UUIDGen](repo: OrderRepository[F]): OrderService[F] =
    new OrderService[F]:
      def createOrder(order: NewOrder): F[Either[OrderError, Order]] =
        EitherT
          .fromEither[F](validate(order))
          .semiflatMap { valid =>
            for
              id <- UUIDGen[F].randomUUID
              now <- Clock[F].realTimeInstant
              created = Order(id, OrderStatus.Pending, valid.total, valid.currency, now)
              _ <- repo.insert(created)
            yield created
          }
          .value

      def getOrderById(id: UUID): F[Either[OrderError, Order]] =
        repo.find(id).map(_.toRight(OrderError.NotFound(id)))

      def replaceOrderById(id: UUID, order: NewOrder): F[Either[OrderError, Order]] =
        (for
          valid <- EitherT.fromEither[F](validate(order))
          existing <- EitherT.fromOptionF(repo.find(id), OrderError.NotFound(id): OrderError)
          updated = existing.copy(total = valid.total, currency = valid.currency)
          _ <- EitherT.liftF[F, OrderError, Boolean](repo.replace(updated))
        yield updated).value

      def deleteOrderById(id: UUID): F[Either[OrderError, Unit]] =
        repo.delete(id).map(found => Either.cond(found, (), OrderError.NotFound(id)))

  private def validate(order: NewOrder): Either[OrderError, NewOrder] =
    Either.cond(order.total >= 0.0, order, OrderError.Invalid("total must not be negative"))
