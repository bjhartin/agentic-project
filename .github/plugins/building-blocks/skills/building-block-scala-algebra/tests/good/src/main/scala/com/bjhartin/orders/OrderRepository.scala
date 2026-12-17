package com.bjhartin.orders

trait OrderRepository[F[_]]:
  def insert(order: String): F[Boolean]
  def update(order: String): F[Boolean]
  def remove(id: String): F[Boolean]
