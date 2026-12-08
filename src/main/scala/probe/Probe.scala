package probe

object Probe:
  private var counter = 0

  def next: Int =
    counter += 1
    counter
