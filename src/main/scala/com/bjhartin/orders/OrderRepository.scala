package com.bjhartin.orders

import cats.Functor
import cats.effect.Ref
import cats.syntax.functor.*
import com.bjhartin.orders.models.Order

import java.util.UUID

trait OrderRepository[F[_]] {
  def find(id: UUID): F[Option[Order]]
  def save(order: Order): F[Unit]

  /** Atomically applies `f` to the stored order, returning the updated order if it exists. */
  def update(id: UUID)(f: Order => Order): F[Option[Order]]

  /** Returns true if an order was removed. */
  def remove(id: UUID): F[Boolean]
}

object OrderRepository {
  def inMemory[F[_]: Functor: Ref.Make]: F[OrderRepository[F]] =
    Ref.of[F, Map[UUID, Order]](Map.empty).map { ref =>
      new OrderRepository[F] {
        def find(id: UUID): F[Option[Order]] = ref.get.map(_.get(id))

        def save(order: Order): F[Unit] = ref.update(_.updated(order.id, order))

        def update(id: UUID)(f: Order => Order): F[Option[Order]] =
          ref.modify { orders =>
            orders.get(id) match {
              case Some(existing) =>
                val updated = f(existing)
                (orders.updated(id, updated), Some(updated))
              case None => (orders, None)
            }
          }

        def remove(id: UUID): F[Boolean] =
          ref.modify(orders => (orders - id, orders.contains(id)))
      }
    }
}
