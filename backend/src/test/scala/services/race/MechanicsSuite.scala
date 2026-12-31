package services.race

import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*

class MechanicsSuite extends munit.FunSuite:
  test("2,400 m Tokyo example from the race design") {
    val base = 20 - (2400 - 2000) / 1000.0
    val a = Abilities(800, 600, 600, 500, 500, Grade.A, Grade.A)
    val style = Style.PaceChaser
    assertEqualsDouble(PaceRules.target(base, style, a, Phase.Early), 19.1688, .0001)
    assertEqualsDouble(PaceRules.target(base, style, a, Phase.Late), 20.3749, .0001)
    assertEqualsDouble(PaceRules.target(base, style, a.copy(distance = Grade.C), Phase.Late), 20.1219, .0001)
    assertEqualsDouble(EnduranceRules.initial(2400, style, a.stamina), 2827.2, .0001)
    assertEqualsDouble(PaceRules.acceleration(a, style, Phase.Late, 0.0), .3273, .0001)
    assertEqualsDouble(EnduranceRules.rate(21.6, base, a.guts, false, Surface.Turf, Condition.Firm), 27.2222, .0001)
    assert(PaceRules.acceleration(a, style, Phase.Late, 2) < PaceRules.acceleration(a, style, Phase.Late, 0))
    assert(PaceRules.minimum(base, a.copy(guts = 900)) > PaceRules.minimum(base, a))
    assertEquals(RaceInitialization.base(1500), 1350.0)
  }
