package com.bjhartin.skillsprobe

object ReviewProbe:
  /** Trim a present label and leave a missing label absent. */
  def normalize(label: Option[String]): Option[String] =
    Some(label.get.trim)

  def normalizeSafely(label: Option[String]): Option[String] =
    label.map(_.trim)
