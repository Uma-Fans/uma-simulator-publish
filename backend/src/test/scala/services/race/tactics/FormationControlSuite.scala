package services.race

import services.catalog.objects.*
import services.race.objects.*
import services.race.TacticalFixture.*
import scala.concurrent.duration.*

class FormationControlSuite extends munit.FunSuite:
  override val munitTimeout: Duration = 3.minutes
  test("brake, neutral and drive have strictly ordered speeds and HP prices for all styles") {
    for style <- Style.values do
      val r = solo(10304,style,RaceSetup.Formation)
      val initial = r.replay(Vector(AppliedInput(0,forward(0))),120)
      val m = initial.field.head
      def hold(radius: Double, effort: Double): RaceState =
        val pressed = r.advance(initial,Some(RaceInput(1,radius,0,effort)))
        (1 until 45).foldLeft(pressed)((s,_) => r.advance(s,None))
      val slow = hold(.80,0)
      val modes = Vector(slow,hold(1,0),hold(1,1)).map(_.field.head)
      val speeds = modes.map(_.speed)
      val costs = modes.map(n => m.hp-n.hp)
      val unit = modes.map(n => (m.hp-n.hp)/(n.metres-m.metres))
      println(s"v6 pedals $style speed=${speeds.mkString(",")} cost3s=${costs.mkString(",")} HP/m=${unit.mkString(",")}")
      assert(speeds(0) + 3 < speeds(1) && speeds(1) + 2 < speeds(2))
      assert(costs(0) < .75 * costs(1) && costs(1) * 1.4 < costs(2))
      assert(unit(0) < .8 * unit(1) && unit(1) < unit(2))
      val released = r.advance(slow,Some(forward(2)))
      assert(released.field.head.speed > speeds(0) && released.field.head.speed < speeds(0)+.7)
      val halted = r.applyEvent(released,Some(AppliedInput(released.tick,RaceInput(3,0,0,0),hardStop=Some(true))))
      assertEquals(halted.field.head.speed,0.0)
  }

  for course <- List(11401,10301,10302,10303,10304,10104,10309,10811) do
    test(s"v6 closing drive beats holding the pedal on $course") {
      val margins = for
        style <- Style.values.toList
        stat <- List(100,300,600,1200)
        seed <- 1L to 12L
      yield
        val r = solo(course,style,RaceSetup.Formation,seed,stamina=stat,guts=stat)
        finish(r,r.track.length).finish.get - finish(r,r.track.length/3).finish.get
      println(f"v6 $course closing wins=${margins.count(_ > 0)}/${margins.size} min=${margins.min}%.4f")
      // The one-second minimum covers miles and longer races. Even in a
      // sprint the held button must lose every comparison.
      val length = FieldFixture.geometry(course).points.last.metres
      assert(margins.min > (if length >= 1600 then 1.0 else 0.0))
    }

  test("v6 short races still reward a deliberate passing move") {
    val leads = for
      course <- List(11401,10301,10302,10303)
      style <- Style.values.toList
      seconds <- 2 to 4
    yield
      val r = solo(course,style,RaceSetup.Formation)
      val start = r.replay(Vector(AppliedInput(0,forward(0))),120)
      def move(e: Double) = (0 until 15 * seconds).foldLeft(start)((s,i) =>
        r.advance(s,Some(forward(i+1,e)))).field.head
      val pass = move(1)
      val pace = move(0)
      assert(pass.hp < pace.hp && pass.hp > 0)
      pass.metres - pace.metres
    println(f"v6 sprint passes=${leads.size} gain=${leads.min}%.3f..${leads.max}%.3f")
    assert(leads.min > 3.5)
  }

  test("v6 solo cruise remains affordable on all routes") {
    for ground <- List(Condition.Firm,Condition.Heavy) do
      val reserves = for
        course <- FieldFixture.data.courses.keys.toVector.sortBy(_.value)
        style <- Style.values
        race = solo(course.value,style,RaceSetup.Formation,ground=ground)
      yield finish(race).hp / race.initial.field.head.hp
      println(f"v6 solo $ground empty=${reserves.count(_ <= 0)}/${reserves.size} min=${100 * reserves.min}%.3f%%")
      assertEquals(reserves.size,552)
      assert(reserves.min > 0)
  }
