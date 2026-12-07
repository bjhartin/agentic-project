package com.bjhartin.orders

import java.util.UUID

/** Everything that can go wrong in OrderService, as data. The endpoint layer maps these to status
  * codes.
  */
enum OrderError:
  case NotFound(id: UUID)
  case Invalid(reason: String)
