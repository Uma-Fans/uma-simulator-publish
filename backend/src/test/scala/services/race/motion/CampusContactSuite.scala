package services.race

import scala.math.*
import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*

class CampusContactSuite extends munit.FunSuite:
  private val race = TacticalFixture.solo(10301,version=RaceSetup.Campus)
  private val entry = race.setup.entries.head
  private val power = RaceInitialization.adjust(entry,race.track.layout,Condition.Firm,Map.empty)
  private val me = race.initial.field.head.copy(metres=100,previous=98.7,lane=6,speed=20,actual=20,dash=false)
  private val obstacle = FieldFixture.engine(count=2).initial.field.find(_.runnerId != me.runnerId).get
    .copy(metres=100.62,previous=100.62,lane=6,speed=0,actual=0)
  private val w = RunnerIntent(1,0,0)
  private def step(m: Motion, axes: RunnerIntent = w, lead: Option[Motion] = None,
      travel: Double = 0): Motion =
    val field = lead.toVector :+ m
    val f = new RaceFacts(race.setup,race.track,entry,field,field.size,100,me.hp,0)
    val plan = new CampusMotion(f,m,axes,power,20,.3,0,1.0/15)
    val next = lead.toVector.map(o => o.copy(metres=o.metres+travel)) :+ m
    new InertialContact(field,next,Some(race.track),Some(plan)).resolve(100,race.track.length).last

  test("frontal contact removes relative normal speed, recovery is capped and cannot stack") {
    val stop = step(me,lead=Some(obstacle))
    assertEqualsDouble(stop.metres,100,1e-9)
    assertEqualsDouble(stop.actual,0,1e-8)
    assertEqualsDouble(stop.hp,me.hp,1e-8)
    assertEquals(stop.recoverySpeed,20.0)
    val pinned = Vector.iterate(stop,12)(s => step(s,lead=Some(obstacle))).last
    assertEquals(pinned.recoverySpeed,20.0)
    assertEqualsDouble(pinned.metres,100,1e-8)
    val resume = Vector.iterate(pinned,12)(m => step(m))
    assertEquals(resume.indexWhere(_.speed == 20),10)
    assertEquals(resume.last.recoverySpeed,0.0)
    assertEquals(step(pinned,RunnerIntent(0,0,0)).recoverySpeed,0.0)
    assertEquals(step(pinned,RunnerIntent(0,1,0)).recoverySpeed,0.0)
    val boost = ActiveEffect(SkillId(100281),21,3,300,0,0)
    val collision = step(me.copy(effects=Vector(boost),actual=23),lead=Some(obstacle),travel=.8)
    assertEqualsDouble(collision.actual,12,1e-7)
    assertEquals(collision.recoverySpeed,20.0)
    val brush = step(me,lead=Some(obstacle),travel=1.1)
    assertEquals(brush.recoverySpeed,0.0)
    val exhausted = step(me.copy(hp=0),lead=Some(obstacle))
    assertEquals(exhausted.recoverySpeed,0.0)
    println(f"v5 recovery stopped=${stop.actual}%.6f back=${collision.actual}%.4f after10=${resume(10).actual}%.3f")
  }

  test("a moving shoulder can exceed the old slider cap without tunnelling or gaining speed") {
    val axes = RunnerIntent(cos(Pi/6),sin(Pi/6),0)
    val free = step(me.copy(heading=Pi/6),axes)
    assert(free.lateral > 9.99)
    for i <- 0 to 50 do
      val lead = obstacle.copy(metres=101.2+i*.018,lane=6.69)
      val after = step(me.copy(heading=Pi/6),axes,Some(lead))
      val dx = max(0,abs(after.metres-lead.metres)-.47)
      val dy = max(0,abs(after.lane-lead.lane)-.50)
      assert(hypot(dx,dy) >= .15-1e-8)
      assert(hypot(after.metres-me.metres,after.lane-me.lane) <= 20.0/15 + 1e-9)
      assert(after.speed <= 20 && after.hp < me.hp)
  }

  test("rail tangent is stable and perpendicular rail pressure buys no forward motion") {
    for sign <- List(-1,1) do
      val rail = if sign < 0 then .43 else race.track.path.width-.43
      val edge = me.copy(lane=rail)
      val slide = Vector.iterate(edge,31)(m => step(m,RunnerIntent(1,sign,0))).last
      val straight = Vector.iterate(edge,31)(m => step(m)).last
      assertEqualsDouble(slide.metres,straight.metres,1e-8)
      assertEqualsDouble(slide.lane,rail,1e-8)
      assertEqualsDouble(slide.hp,straight.hp,1e-8)
      val into = edge.copy(heading=sign*Pi/2)
      val stopped = step(into,RunnerIntent(0,sign,0))
      assertEqualsDouble(stopped.metres,100,1e-8)
      assertEqualsDouble(stopped.actual,0,1e-8)
      assertEquals(stopped.recoverySpeed,0.0)
  }

  test("a left-right weave bills the resolved arc, not the shorter chord") {
    val trace = (0 until 60).foldLeft(me) { (m,i) =>
      val angle = if (i/2)%2 == 0 then .18 else -.18
      step(m, RunnerIntent(cos(angle),sin(angle),0))
    }
    val straight = Vector.iterate(me,61)(m => step(m)).last
    assert(trace.metres < straight.metres && trace.speed <= straight.speed)
    assertEqualsDouble(trace.hp,straight.hp,1e-7)
  }
