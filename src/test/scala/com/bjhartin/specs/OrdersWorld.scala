package com.bjhartin.specs

import cats.effect.IO

/** What a customer observes after an action. */
enum Outcome {
  case Created, Replaced, Deleted, Found, NotFound, Rejected, AlreadyShipped
}

/** Test-side view of the orders service in domain terms. The endpoint block implements it over
  * HTTP.
  */
trait OrdersWorld {
  def seed(order: Map[String, String]): IO[Unit]
  def place(order: Map[String, String]): IO[Unit]
  def read(id: String): IO[Unit]
  def replace(id: String, order: Map[String, String]): IO[Unit]
  def delete(id: String): IO[Unit]
  def outcome: IO[Outcome]
  def status: IO[Option[String]]
}

object OrdersWorld {

  /** One world per scenario, with its release; bound to the running app over HTTP. */
  def acquire: IO[(OrdersWorld, IO[Unit])] = OrdersHttpWorld.acquire
}
