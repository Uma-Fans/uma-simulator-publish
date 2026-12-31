package services.race.utils

/** Counter-based draws keep replays stable when the field or effect evaluation order changes. */
private[race] object Draw:
  private[race] def unit(seed: Long, runner: Int, purpose: Int, index: Int = 0): Double =
    var z = seed ^ (0x9e3779b97f4a7c15L * runner) ^ (0xbf58476d1ce4e5b9L * purpose) ^ (0x94d049bb133111ebL * index)
    z = (z ^ (z >>> 30)) * 0xbf58476d1ce4e5b9L
    z = (z ^ (z >>> 27)) * 0x94d049bb133111ebL
    ((z ^ (z >>> 31)) >>> 11).toDouble / 9007199254740992.0
