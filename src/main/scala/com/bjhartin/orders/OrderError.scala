package com.bjhartin.orders

import java.util.UUID

enum OrderError {
  case NotFound(id: UUID)
  case Invalid(reason: String)
}
