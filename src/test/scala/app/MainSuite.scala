package app

import munit.CatsEffectSuite

class MainSuite extends CatsEffectSuite:
  test("IO works"):
    assertIO(cats.effect.IO.pure(1 + 1), 2)
