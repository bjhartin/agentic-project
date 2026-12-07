package com.bjhartin.orders

import cats.syntax.validated.*
import com.bjhartin.orders.models.{Order, Validator, Violation}

object OrderValidator {

  /** The rule stated on the Order schema: shippedAt, if present, must not be before createdAt. */
  given orderValidator: Validator[Order] = order =>
    order.shippedAt match {
      case Some(shippedAt) if shippedAt.isBefore(order.createdAt) =>
        Violation("shippedAt", "must not be before createdAt").invalidNel
      case _ => order.validNel
    }
}
