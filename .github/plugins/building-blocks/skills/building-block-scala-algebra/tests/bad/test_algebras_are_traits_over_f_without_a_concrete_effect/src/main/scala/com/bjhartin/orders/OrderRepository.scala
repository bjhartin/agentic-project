package com.bjhartin.orders

import cats.effect.IO

trait OrderRepository[F[_]]:
  def insert(order: String): IO[Boolean]
  def update(order: String): F[Boolean]
  def remove(id: String): F[Boolean]
