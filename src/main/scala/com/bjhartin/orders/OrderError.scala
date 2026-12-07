package com.bjhartin.orders

import com.bjhartin.orders.models.OrderStatus

import java.util.UUID

enum OrderError {
  case NotFound(id: UUID)
  case Duplicate(id: UUID)
  case AlreadyShipped(id: UUID, status: OrderStatus)
}
