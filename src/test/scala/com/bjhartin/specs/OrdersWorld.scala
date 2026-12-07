package com.bjhartin.specs

import cats.effect.IO

/** What a customer observes after an action. */
enum Outcome {
  case Created, Replaced, Deleted, Found, NotFound, Rejected
}

/** Test-side view of the orders service in domain terms. The endpoint block implements it over HTTP. */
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
  /** One world per scenario, with its release. Placeholder until the http4s block binds the world to the running app. */
  def acquire: IO[(OrdersWorld, IO[Unit])] = IO.pure((unbound, IO.unit))

  private val unbound: OrdersWorld = new OrdersWorld {
    private def unavailable[A]: IO[A] = IO.raiseError(new IllegalStateException("No OrdersWorld bound: the endpoint block does not exist yet"))
    def seed(order: Map[String, String]): IO[Unit]                  = unavailable
    def place(order: Map[String, String]): IO[Unit]                 = unavailable
    def read(id: String): IO[Unit]                                  = unavailable
    def replace(id: String, order: Map[String, String]): IO[Unit]   = unavailable
    def delete(id: String): IO[Unit]                                = unavailable
    def outcome: IO[Outcome]                                        = unavailable
    def status: IO[Option[String]]                                  = unavailable
  }
}
