package com.bjhartin.orders

import com.bjhartin.orders.models.CurrencyCode
import org.scalacheck.{Arbitrary, Gen}

object CurrencyCodeArbitrary {
  given Arbitrary[CurrencyCode] = Arbitrary(
    Gen
      .listOfN(3, Gen.alphaUpperChar)
      .map(_.mkString)
      .flatMap(code => CurrencyCode.from(code).fold(_ => Gen.fail, Gen.const))
  )
}
