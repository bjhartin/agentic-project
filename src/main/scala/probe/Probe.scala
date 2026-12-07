package probe

import cats.effect.IO
import cats.effect.unsafe.implicits.global

object Probe:
  private var counter = 0

  def next: Int =
    counter += 1
    counter

  def loadName: String =
    IO.pure("order").unsafeRunSync()
