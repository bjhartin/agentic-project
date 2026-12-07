package com.bjhartin.orders

import cats.Functor
import cats.effect.Ref
import cats.syntax.functor.*
import com.bjhartin.orders.models.Order

import java.util.UUID

trait OrderRepository[F[_]] {
  def find(id: UUID): F[Option[Order]]

  /** Returns false, leaving the stored order untouched, if the id is already taken. */
  def insert(order: Order): F[Boolean]

  /** Atomically applies `f` to the stored order. None means no such order; a Left from `f` leaves
    * it unchanged.
    */
  def update[E](id: UUID)(f: Order => Either[E, Order]): F[Option[Either[E, Order]]]

  /** Returns true if an order was removed. */
  def remove(id: UUID): F[Boolean]
}

object OrderRepository {
  def inMemory[F[_]: Functor: Ref.Make]: F[OrderRepository[F]] =
    Ref.of[F, Map[UUID, Order]](Map.empty).map { ref =>
      new OrderRepository[F] {
        def find(id: UUID): F[Option[Order]] = ref.get.map(_.get(id))

        def insert(order: Order): F[Boolean] =
          ref.modify { orders =>
            if (orders.contains(order.id)) (orders, false)
            else (orders.updated(order.id, order), true)
          }

        def update[E](id: UUID)(f: Order => Either[E, Order]): F[Option[Either[E, Order]]] =
          ref.modify { orders =>
            orders.get(id) match {
              case None => (orders, None)
              case Some(existing) =>
                f(existing) match {
                  case Left(error)    => (orders, Some(Left(error)))
                  case Right(updated) => (orders.updated(id, updated), Some(Right(updated)))
                }
            }
          }

        def remove(id: UUID): F[Boolean] =
          ref.modify(orders => (orders - id, orders.contains(id)))
      }
    }
}
