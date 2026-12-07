package com.bjhartin.orders.http

import cats.effect.Concurrent
import cats.syntax.flatMap.*
import cats.syntax.functor.*
import com.bjhartin.orders.OrderValidator.given
import com.bjhartin.orders.models.{NewOrder, Order}
import com.bjhartin.orders.{OrderError, OrderService}
import io.circe.Json
import org.http4s.circe.CirceEntityDecoder.*
import org.http4s.circe.CirceEntityEncoder.*
import org.http4s.dsl.Http4sDsl
import org.http4s.headers.Location
import org.http4s.syntax.literals.*
import org.http4s.{Header, HttpRoutes, Request, Response}
import org.typelevel.ci.*

/** Maps each contract operation to the algebra and each OrderError to a status. Contract:
  * contracts/openapi/orders.yaml. Every response carries the endpoint_version header.
  */
final class OrderRoutes[F[_]: Concurrent](service: OrderService[F]) extends Http4sDsl[F] {
  private val version = Header.Raw(ci"endpoint_version", "1.0")

  val routes: HttpRoutes[F] = HttpRoutes
    .of[F] {
      // @op:createOrder
      case req @ POST -> Root / "orders" =>
        body[NewOrder](req)(n => service.createOrder(n).flatMap(created))

      // @op:getOrderById
      case GET -> Root / "orders" / UUIDVar(id) =>
        service.getOrderById(id).flatMap(ok)

      // @op:replaceOrderById
      case req @ PUT -> Root / "orders" / UUIDVar(id) =>
        body[NewOrder](req)(n => service.replaceOrderById(id, n).flatMap(ok))

      // @op:deleteOrderById
      case DELETE -> Root / "orders" / UUIDVar(id) =>
        service.deleteOrderById(id).flatMap(_.fold(failed, _ => NoContent()))
    }
    .map(_.putHeaders(version))

  // A body the models reject (malformed JSON, pattern or range violations) is a 400 naming the problem.
  private def body[A: io.circe.Decoder](req: Request[F])(use: A => F[Response[F]]): F[Response[F]] =
    req.attemptAs[A].value.flatMap {
      case Right(a) => use(a)
      case Left(f)  => BadRequest(problem(f.message))
    }

  private def created(result: Either[OrderError, Order]): F[Response[F]] =
    result.fold(
      failed,
      o => Created(o).map(_.putHeaders(Location(uri"/orders" / o.id.toString)))
    )

  private def ok(result: Either[OrderError, Order]): F[Response[F]] =
    result.fold(failed, Ok(_))

  // Exhaustive: a new OrderError case does not compile until it has a status.
  private def failed(error: OrderError): F[Response[F]] = error match {
    case OrderError.NotFound(id)           => NotFound(problem(s"order $id not found"))
    case OrderError.AlreadyShipped(id, st) => Conflict(problem(s"order $id is $st and can no longer be replaced"))
    case OrderError.Duplicate(id)          => InternalServerError(problem(s"order id $id collided"))
  }

  private def problem(message: String): Json = Json.obj("error" -> Json.fromString(message))
}
