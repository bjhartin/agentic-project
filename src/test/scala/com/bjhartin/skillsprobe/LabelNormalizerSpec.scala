package com.bjhartin.skillsprobe

import org.scalatest.freespec.AnyFreeSpec
import org.scalatest.matchers.should.Matchers

class LabelNormalizerSpec extends AnyFreeSpec with Matchers {
  "LabelNormalizer" - {
    "preserves absent labels" in {
      LabelNormalizer.normalize(None) shouldBe None
    }

    "removes empty and whitespace-only labels" in {
      List("", " \t\n ").map(label => LabelNormalizer.normalize(Some(label))) shouldBe List(
        None,
        None
      )
    }

    "trims surrounding whitespace while preserving label contents" in {
      LabelNormalizer.normalize(Some(" \tHello world\n ")) shouldBe Some("Hello world")
    }

    "preserves already normalized labels" in {
      LabelNormalizer.normalize(Some("label")) shouldBe Some("label")
    }
  }
}
