package probe

import cats.effect.IO
import cats.effect.unsafe.implicits.global

object Probe:
  private var counter = 0

  def name: String =
    IO.pure("order").unsafeRunSync()

  def label(s: String): String =
    if s == null then "none" else s
