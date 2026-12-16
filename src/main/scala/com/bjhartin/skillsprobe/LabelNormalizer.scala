package com.bjhartin.skillsprobe

object LabelNormalizer {
  def normalize(value: Option[String]): Option[String] =
    value.map(_.trim).filter(_.nonEmpty)
}
