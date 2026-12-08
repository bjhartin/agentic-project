package com.bjhartin.orders.http

import cats.effect.std.Env
import cats.effect.{IO, IOApp, Resource}
import com.bjhartin.orders.{OrderRepository, OrderService}
import com.comcast.ip4s.{Host, Port}
import org.http4s.ember.server.EmberServerBuilder
import org.http4s.server.Server

object OrdersApp extends IOApp.Simple {
  private def setting[A](name: String, default: String)(parse: String => Option[A]): IO[A] =
    Env[IO].get(name).map(_.getOrElse(default)).flatMap { raw =>
      IO.fromOption(parse(raw))(
        new IllegalArgumentException(s"Invalid $name: '$raw'")
      )
    }

  val server: Resource[IO, Server] =
    for {
      host <- Resource.eval(setting("HOST", "0.0.0.0")(Host.fromString))
      port <- Resource.eval(setting("PORT", "8080")(Port.fromString))
      repo <- Resource.eval(OrderRepository.inMemory[IO])
      routes = new OrdersRoutes[IO](OrderService[IO](repo)).routes
      server <- EmberServerBuilder
        .default[IO]
        .withHost(host)
        .withPort(port)
        .withHttpApp(routes.orNotFound)
        .build
    } yield server

  def run: IO[Unit] = server.useForever
}
