package com.bjhartin.probe

object Frobnicator:
  /** Throwaway code for the review-plugin probe. Do not merge. */
  def frobnicate(n: Int): Int =
    println(s"frobnicating $n")
    n match
      case 0 => 0
      case x if x > 0 => x * 2
