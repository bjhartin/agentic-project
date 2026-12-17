package com.bjhartin.orders

import cats.MonadThrow

trait OrderService[F[_]]:
  def createOrder(order: String): F[Either[OrderError, String]]
  def getOrderById(id: String): F[Either[OrderError, String]]

object OrderService:
  def apply[F[_]: MonadThrow](repo: OrderRepository[F]): OrderService[F] = ???
