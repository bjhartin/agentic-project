package com.bjhartin.testing

import cats.effect.IO
import org.scalacheck.{Gen, Test}
import org.scalacheck.effect.PropF
import org.scalatest.Assertion
import org.scalatest.matchers.should.Matchers

trait PropertyIO extends Matchers:
  def property(prop: PropF[IO]): IO[Assertion] =
    prop.check().map(result => (result.status == Test.Passed) shouldBe true)

  def forAllIO[A](g: Gen[A])(f: A => IO[Boolean]): PropF[IO] =
    PropF.forAllF(g)(a => f(a).map(PropF.boolean[IO]))

  def forAllIO[A, B](ga: Gen[A], gb: Gen[B])(f: (A, B) => IO[Boolean]): PropF[IO] =
    PropF.forAllF(ga, gb)((a, b) => f(a, b).map(PropF.boolean[IO]))
