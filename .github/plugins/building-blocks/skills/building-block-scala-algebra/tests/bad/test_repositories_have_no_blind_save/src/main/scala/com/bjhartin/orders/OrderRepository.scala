package com.bjhartin.orders

trait OrderRepository[F[_]]:
  def save(order: String): F[Boolean]
  def remove(id: String): F[Boolean]
