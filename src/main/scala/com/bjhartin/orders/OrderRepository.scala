package com.bjhartin.orders

import cats.Functor
import cats.effect.Ref
import cats.syntax.functor.*
import com.bjhartin.orders.models.Order
import java.util.UUID

/** Storage for orders. Replace and delete report whether the order existed. */
trait OrderRepository[F[_]]:
  def insert(order: Order): F[Unit]
  def find(id: UUID): F[Option[Order]]
  def replace(order: Order): F[Boolean]
  def delete(id: UUID): F[Boolean]

object OrderRepository:

  /** A repository backed by a Ref; for tests and local runs. */
  def inMemory[F[_]: Functor: Ref.Make]: F[OrderRepository[F]] =
    Ref.of[F, Map[UUID, Order]](Map.empty).map { ref =>
      new OrderRepository[F]:
        def insert(order: Order): F[Unit] = ref.update(_.updated(order.id, order))
        def find(id: UUID): F[Option[Order]] = ref.get.map(_.get(id))
        def replace(order: Order): F[Boolean] =
          ref.modify(m =>
            if m.contains(order.id) then (m.updated(order.id, order), true) else (m, false)
          )
        def delete(id: UUID): F[Boolean] =
          ref.modify(m => if m.contains(id) then (m.removed(id), true) else (m, false))
    }
