package com.bjhartin.orders.http

import cats.effect.std.Env
import cats.effect.{IO, IOApp, Resource}
import com.bjhartin.orders.{OrderRepository, OrderService}
import com.comcast.ip4s.{Host, Port}
import org.http4s.ember.server.EmberServerBuilder
import org.http4s.server.Server

/** Runs the orders service. HOST (default 0.0.0.0) and PORT (default 8080) come from the environment.
  * The repository is in-memory for now; swap it here.
  */
object OrdersApp extends IOApp.Simple {
  private def setting[A](name: String, default: String)(parse: String => Option[A]): IO[A] =
    Env[IO].get(name).map(_.getOrElse(default)).flatMap { raw =>
      IO.fromOption(parse(raw))(new IllegalArgumentException(s"invalid $name: $raw"))
    }

  val server: Resource[IO, Server] =
    for {
      host <- Resource.eval(setting("HOST", "0.0.0.0")(Host.fromString))
      port <- Resource.eval(setting("PORT", "8080")(Port.fromString))
      repo <- Resource.eval(OrderRepository.inMemory[IO])
      routes = new OrderRoutes[IO](OrderService[IO](repo)).routes
      server <- EmberServerBuilder.default[IO].withHost(host).withPort(port).withHttpApp(routes.orNotFound).build
    } yield server

  def run: IO[Unit] = server.use(s => IO.println(s"orders listening on ${s.address}") *> IO.never)
}
