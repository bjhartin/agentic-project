package com.bjhartin.specs

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import com.bjhartin.testing.cucumber.{CucumberCodec, Interpolator}
import io.circe.Codec
import io.cucumber.datatable.DataTable
import io.cucumber.scala.{EN, ScalaDsl}

import scala.jdk.CollectionConverters.*

/** Row shapes for the tables; cells are strings, so a malformed value reaches the service
  * unchanged.
  */
final case class SeededOrder(
    id: String,
    status: String,
    total: String,
    currency: Option[String],
    shippedAt: Option[String]
) derives Codec.AsObject

class OrderSteps extends ScalaDsl with EN {
  private val (world, release) = OrdersWorld.acquire.unsafeRunSync()
  private val interpolate: Interpolator = Interpolator.create().unsafeRunSync()

  After(release.unsafeRunSync())

  private def rows(table: DataTable): List[Map[String, String]] =
    table.asMaps().asScala.toList.map(_.asScala.toMap)

  private def decode[A: CucumberCodec](row: Map[String, String]): IO[A] =
    interpolate
      .row(row)
      .flatMap(r =>
        IO.fromEither(CucumberCodec[A].fromRow(r).left.map(new IllegalArgumentException(_)))
      )

  private def run(io: IO[Unit]): Unit = io.unsafeRunSync()

  Given("""^these orders exist:$""") { (table: DataTable) =>
    run(rows(table).foldLeft(IO.unit) { (acc, row) =>
      acc *> decode[SeededOrder](row).flatMap(o => world.seed(CucumberCodec[SeededOrder].toRow(o).filterNot((_, v) => v == "null")))
    })
  }

  // Raw rows (not decoded into domain types): a malformed value such as a bad currency must reach the service.
  When("""^the customer places an order:$""") { (table: DataTable) =>
    run(
      rows(table).foldLeft(IO.unit)((acc, row) => acc *> interpolate.row(row).flatMap(world.place))
    )
  }

  When("""^the customer reads order (\S+)$""") { (id: String) =>
    run(interpolate(id).flatMap(world.read))
  }

  When("""^the customer replaces order (\S+):$""") { (id: String, table: DataTable) =>
    run(
      rows(table).foldLeft(IO.unit)((acc, row) =>
        acc *> interpolate(id).flatMap(i => interpolate.row(row).flatMap(world.replace(i, _)))
      )
    )
  }

  When("""^the customer deletes order (\S+)$""") { (id: String) =>
    run(interpolate(id).flatMap(world.delete))
  }

  private def expect(outcome: Outcome): Unit = run(
    world.outcome.flatMap(o =>
      IO.raiseUnless(o == outcome)(new AssertionError(s"expected $outcome but was $o"))
    )
  )

  Then("""^the order is created$""")(expect(Outcome.Created))
  Then("""^the order is replaced$""")(expect(Outcome.Replaced))
  Then("""^the order is deleted$""")(expect(Outcome.Deleted))
  Then("""^the order is not found$""")(expect(Outcome.NotFound))
  Then("""^the order is rejected$""")(expect(Outcome.Rejected))
  Then("""^the order is already shipped$""")(expect(Outcome.AlreadyShipped))

  Then("""^the order has status (\w+)$""") { (status: String) =>
    run(
      world.status.flatMap(s =>
        IO.raiseUnless(s.contains(status))(
          new AssertionError(s"expected status $status but was $s")
        )
      )
    )
  }
}
