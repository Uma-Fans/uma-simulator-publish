package services.race

import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*
import services.race.TacticalFixture.*

class TacticalSkillSuite extends munit.FunSuite:
  private val run = solo(10301)
  private val held = Vector(AppliedInput(0,forward(0)))
  private val cruising = run.replay(held,120)

  test("the eligibility floor increases only for tactical races, high wit and guaranteed skills retain their chances") {
    val entry = run.setup.entries.head
    val skill = FieldFixture.data.skills(SkillId(200452))
    val unique = FieldFixture.data.skills(SkillId(100281))
    def eligible(wit: Int, tactical: Boolean): Int =
      val runner = entry.copy(stats = entry.stats.copy(wit = wit))
      (1L to 10000L).count(seed => SkillActivation.allowed(skill,runner,seed,tactical))
    val old = eligible(100,false)
    val current = eligible(100,true)
    val trained = eligible(1200,true)
    println(s"ordinary roll 10000 seeds wit100 v2=$old v3=$current wit1200=$trained")
    assert(old >= 1800 && old <= 2200 && current >= 4300 && current <= 4700)
    assertEquals(trained,eligible(1200,false))
    assert(trained > 9000)
    assert((1L to 100L).forall(seed => SkillActivation.allowed(unique,entry,seed,true)))
  }

  test("real positioning skills add lateral response in v3 and v4, without a free forward boost") {
    for (id,seed) <- List((200452,2L),(200502,4L)); version <- List(RaceSetup.Progressive,RaceSetup.Tactical,RaceSetup.Inertial) do
      val race = solo(10304,version = version,seed = seed,skills = Vector(SkillId(id)))
      var state = race.initial
      while state.field.head.effects.isEmpty && state.field.head.finish.isEmpty do
        state = race.advance(state,Some(forward(state.tick)))
      val m = state.field.head
      assert(m.effects.exists(_.kind == 28),s"skill $id v$version did not activate")
      def turn(start: Motion): Motion =
        val input = RaceInput(state.tick,1,1,0)
        val moved = race.advance(state.copy(field = Vector(start)),Some(input))
        Vector.iterate(moved,4)(s => race.advance(s,None)).last.field.head
      val plain = turn(m.copy(effects = Vector.empty))
      val boosted = turn(m)
      val extra = boosted.lane - plain.lane
      println(f"positioning $id v$version tick=${state.tick} 4-tick extra shift=$extra%.4f m")
      if version == RaceSetup.Progressive then assertEquals(extra,0.0)
      else assert(extra > .045 && boosted.metres <= plain.metres)
  }

  test("target lane 35 helps only when moving toward the target, or under automatic control") {
    val m = cruising.field.head.copy(lane = 4)
    val aim = ActiveEffect(SkillId(201262),35,.5,200,0,0)
    def move(axis: Double, assist: Boolean, manual: Boolean = true) =
      LaneRules.tacticalVelocity(m,axis,manual,500,if assist then Vector(aim) else Vector.empty,12,1.0/15)
    assertEquals(move(0,true),0.0)
    assert(move(1,true) > move(1,false))
    assertEquals(move(-1,true),move(-1,false))
    assert(move(0,true,false) > 0)
  }

  test("21 changes instantaneous velocity, 22 eases off once, neither multiplies HP costs or moves an idle runner") {
    def strides(hits: Vector[ActiveEffect]) =
      val field = cruising.field.map(_.copy(effects = hits))
      Vector.iterate(cruising.copy(field = field),6)(s => run.advance(s,None)).map(_.field.head)
    val normal = strides(Vector.empty)
    val slow = strides(Vector(ActiveEffect(SkillId(200881),21,-.15,123,0,0)))
    val boost = ActiveEffect(SkillId(100281),22,.25,123,0,0)
    val fast = strides(Vector(boost))
    for i <- 1 to 3 do
      assertEqualsDouble(slow(i).actual,normal(i).actual - .15,1e-8)
      assertEqualsDouble(fast(i).actual,normal(i).actual + .25,1e-8)
      assertEqualsDouble(fast(i).hp,normal(i).hp,1e-8)
      assertEqualsDouble(slow(i).hp,normal(i).hp,1e-8)
    assertEqualsDouble(slow(4).actual,normal(4).actual,1e-8)
    assertEqualsDouble(fast(4).actual,normal(4).actual + .09,1e-8)
    assertEqualsDouble(fast(5).actual,normal(5).actual,1e-8)
    val idle = run.initial.copy(tick = 12,field = run.initial.field.map(_.copy(effects = Vector(boost))))
    assertEquals(run.advance(idle,None).field.head.metres,0.0)
  }
