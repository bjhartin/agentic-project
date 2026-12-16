package com.bjhartin.skillsprobe

class ReviewProbeSpec extends munit.FunSuite:
  test("both paths trim a present label"):
    val label = Some("  sample  ")
    assertEquals(ReviewProbe.normalize(label), Some("sample"))
    assertEquals(ReviewProbe.normalizeSafely(label), Some("sample"))

  test("the seeded path reproduces the missing-label failure"):
    intercept[NoSuchElementException]:
      ReviewProbe.normalize(None)

  test("the compliant control preserves a missing label"):
    assertEquals(ReviewProbe.normalizeSafely(None), None)
