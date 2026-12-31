package services.race.utils

import services.race.objects.*

private[race] final case class Competitor(
    entry: RaceEntry,
    abilities: Abilities,
    maxHp: Double,
    delay: Double,
    rushSection: Int,
    program: Vector[Trigger],
    initial: Motion
)
