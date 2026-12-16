package com.bjhartin.orders.http

import cats.effect.Concurrent
import cats.syntax.applicative.*
import cats.syntax.flatMap.*
import cats.syntax.semigroupk.*
import com.bjhartin.orders.models.NewOrder
import com.bjhartin.orders.OrderValidator.given
import com.bjhartin.orders.{OrderError, OrderService}
import io.circe.Json
import io.circe.syntax.*
import org.http4s.*
import org.http4s.circe.CirceEntityDecoder.*
import org.http4s.circe.CirceEntityEncoder.*
import org.http4s.dsl.Http4sDsl
import org.http4s.headers.Location
import org.typelevel.ci.*

final class OrdersRoutes[F[_]: Concurrent](service: OrderService[F]) extends Http4sDsl[F] {
  private val versionHeader = Header.Raw(ci"endpoint_version", "1")

  private def errorBody(message: String): Json = Json.obj("error" -> message.asJson)

  private def failure(error: OrderError): F[Response[F]] = error match {
    case OrderError.NotFound(id) => NotFound(errorBody(s"Order $id not found"))
    case OrderError.AlreadyShipped(id, status) =>
      Conflict(errorBody(s"Order $id is $status and can no longer be replaced"))
    case OrderError.Duplicate(id) =>
      InternalServerError(errorBody(s"Order id $id is already taken"))
  }

  private def respond[A](result: Either[OrderError, A])(
      success: A => F[Response[F]]
  ): F[Response[F]] =
    result.fold(failure, success)

  private def withBody(req: Request[F])(use: NewOrder => F[Response[F]]): F[Response[F]] =
    req.attemptAs[NewOrder].value.flatMap {
      case Right(newOrder) => use(newOrder)
      case Left(problem)   => BadRequest(errorBody(problem.getMessage))
    }

  private val unrouted: HttpRoutes[F] =
    HttpRoutes.of[F] { case _ => Response[F](Status.NotFound).pure[F] }

  private val api: HttpRoutes[F] = HttpRoutes.of[F] {
    // @op:createOrder
    case req @ POST -> Root / "orders" =>
      withBody(req) { newOrder =>
        service.createOrder(newOrder).flatMap { result =>
          respond(result)(order =>
            Created(order, Location(Uri.unsafeFromString(s"/orders/${order.id}")))
          )
        }
      }

    // @op:getOrderById
    case GET -> Root / "orders" / UUIDVar(id) =>
      service.getOrderById(id).flatMap(respond(_)(order => Ok(order)))

    // @op:replaceOrderById
    case req @ PUT -> Root / "orders" / UUIDVar(id) =>
      withBody(req) { newOrder =>
        service.replaceOrderById(id, newOrder).flatMap(respond(_)(order => Ok(order)))
      }

    // @op:deleteOrderById
    case DELETE -> Root / "orders" / UUIDVar(id) =>
      service.deleteOrderById(id).flatMap(respond(_)(_ => NoContent()))
  }

  val routes: HttpRoutes[F] = (api <+> unrouted).map(_.putHeaders(versionHeader))
}
