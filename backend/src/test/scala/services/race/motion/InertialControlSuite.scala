package services.race

import io.circe.syntax.*
import scala.math.*
import services.catalog.objects.SkillId
import services.race.objects.*
import services.race.utils.*
import services.race.TacticalFixture.*

class InertialControlSuite extends munit.FunSuite:
  private val race = solo(10301, version = RaceSetup.Inertial)
  private val stride = 1.0 / 15
  private val start = race.initial.field.head.copy(metres = 100, previous = 100 - 20 * stride,
    speed = 20, actual = 20, lane = 6)
  private val moving = race.initial.copy(tick = 100, field = Vector(start))

  private def step(s: RaceState, pace: Double = 0, side: Double = 0, effort: Double = 0): RaceState =
    race.advance(s, Some(RaceInput(s.tick,pace,side,effort)))

  test("two grace ticks, exact stopping distance and no free last step") {
    val coast = Vector.iterate(moving,11)(s => step(s)).map(_.field.head)
    assertEqualsDouble(coast(1).speed,20 - 8 * stride,1e-9)
    val second = 20 - 16 * stride
    assertEqualsDouble(coast(2).speed,second,1e-9)
    assertEqualsDouble(coast(3).speed,second - 42 * stride,1e-9)
    assertEquals(coast.indexWhere(_.speed == 0),9)
    val distance = (20 + second) * stride + second * second / 84
    assertEqualsDouble(coast(9).metres,100 + distance,1e-9)
    assert(coast(9).hp < coast(8).hp)
    assertEquals(coast(10).hp,coast(9).hp)
    assertEquals(coast(10).metres,coast(9).metres)
    val reverse = Vector.iterate(moving,8)(s => step(s,-1)).map(_.field.head)
    assertEquals(reverse.indexWhere(_.speed == 0),6)
    assertEqualsDouble(reverse(6).metres,100 + 400.0/108,1e-9)
    assert(reverse(7).metres < reverse(6).metres)
    println(f"20 m/s glide=$distance%.5f m (9 ticks) brake=${reverse(6).metres-100}%.5f m (6 ticks) " +
      f"final partial charge=${coast(8).hp-coast(9).hp}%.6f HP")
  }

  test("alternating side, heartbeats, near-perpendicular axes, boosts and RMB cannot renew momentum") {
    val boost = ActiveEffect(SkillId(100281),22,2,103,0,0)
    val rolling = moving.copy(field = Vector(start.copy(effects = Vector(boost), actual = 22, downhill = true)))
    var s = rolling
    var plain = moving
    for i <- 0 until 30 do
      s = step(s,if i % 3 == 0 then .0001 else 0,if i % 2 == 0 then 1 else -1,1)
      plain = step(plain)
      assertEqualsDouble(s.field.head.metres,plain.field.head.metres,1e-8)
      assertEquals(s.field.head.coastTicks,min(2,i+1))
    val atRest = moving.copy(field = Vector(start.copy(previous = 100,speed = 0,actual = 0)))
    val side = Vector.iterate(atRest,15)(s => step(s,0,1,1)).last
    assertEquals(side.field.head.metres,100.0)
    assert(side.field.head.lane > 8 && side.field.head.hp < start.hp)
    assert(step(side,1).field.head.speed < 1)
    assertEquals(step(atRest,0,0,1).field.head.hp,start.hp)
    assertEquals(step(atRest,0,0,1).field.head.metres,100.0)
  }

  test("diagonal restarts outside the stalls cannot stall on side acceleration or bank a sidestep") {
    val idle = moving.copy(field = Vector(start.copy(previous = 100, speed = 0, actual = 0)))
    for direction <- List(-1,1); side <- List(-1,1) do
      val running = Vector.iterate(idle,16)(s => step(s,direction,side))
      assert(running(1).field.head.speed < 1)
      assert((running(1).field.head.metres - 100) * direction > 0)
      assert((running.last.field.head.metres - 100) * direction > 2)
      assert(running.last.field.head.speed > 6)
      val sidestep = Vector.iterate(moving,10)(s => step(s,0,side)).last
      assert(sidestep.field.head.speed >= 3)
      assert(step(sidestep,direction).field.head.speed < 1)
  }

  test("both rails return unused lateral budget and free steering projects the goal once") {
    for sign <- List(-1,1) do
      val lane = if sign < 0 then .43 else race.track.path.width - .43
      val rail = moving.copy(field = Vector(start.copy(lane = lane)))
      val diagonal = Vector.iterate(rail,31)(s => step(s,1,sign)).last.field.head
      val straight = Vector.iterate(rail,31)(s => step(s,1)).last.field.head
      assertEqualsDouble(diagonal.metres,straight.metres,1e-8)
      assertEqualsDouble(diagonal.actual,straight.actual,1e-8)
      assertEqualsDouble(diagonal.hp,straight.hp,1e-8)
    val a = Pi / 4 + .2
    val free = step(moving,cos(a),sin(a)).field.head
    assertEqualsDouble(free.speed,19.84,1e-8)
    assert(hypot(free.metres-100, free.lane-6) <= 20 * stride)
    println(f"free steering Pi/4+.2 from 20 m/s: ${free.speed}%.3f m/s, 30-tick rail delta < 1e-8")
  }

  test("contact charges the part of a tick spent moving and never charges a stationary pin") {
    val original = FieldFixture.engine(10301,count = 2,human = true).setup
    val setup = original.copy(physicsVersion = Some(RaceSetup.Inertial), manualMovement = Some(true))
    val run = RaceEngine(setup,FieldFixture.data,FieldFixture.geometry(10301))
    val (held, others) = run.initial.field.partition(m => setup.controlled.contains(m.runnerId))
    val leader = held.head.copy(metres = 101,previous = 101,lane = 6)
    val follower = others.head.copy(metres = 100,previous = 99,lane = 6,speed = 20,actual = 20)
    val blocked = run.advance(run.initial.copy(tick = 100,field = Vector(leader,follower)),None)
    val m = blocked.field.last
    assertEqualsDouble(m.metres,100.38,1e-8)
    assertEqualsDouble(m.actual,0.0,1e-8)
    assert(m.hp < follower.hp)
    val pinned = run.advance(blocked,None).field.last
    assertEqualsDouble(pinned.hp,m.hp,1e-9)
    assertEqualsDouble(pinned.metres,m.metres,1e-9)
  }

  test("one and two tick key gaps leave recoverable losses on a flat 20 m/s target") {
    val flat = solo(10104,version = RaceSetup.Inertial)
    val facts = RaceFacts(flat.setup,flat.track,flat.setup.entries.head,Vector(start),1,100,start.hp,0)
    def loss(gap: Int, v4: Boolean): Double =
      var m = start
      for i <- 0 until 120 do
        val axis = RunnerIntent(if i < gap then 0 else 1,0,0)
        m = ManualMotion.tactical(facts,m,axis,true,stride,20,.30,100,0,v4)
      start.metres + 120 * stride * 20 - m.metres
    for gap <- List(1,2) do
      val before = loss(gap,false)
      val now = loss(gap,true)
      println(f"$gap-tick gap at 20 m/s v3=$before%.4f m v4=$now%.4f m")
      assert(before > 20 && now > 0 && now < .7)
  }

  test("Schema 7 historical logs omit hardStop and a pause replays the exact glide state") {
    val old = AppliedInput(0,forward(0))
    assert(!old.asJson.hcursor.downField("hardStop").succeeded)
    assertEquals(old.asJson.as[AppliedInput].toOption.get,old)
    val log = Vector(old,AppliedInput(100,RaceInput(1,0,0,0)))
    val paused = race.replay(log,101)
    val next = race.replay(log,102)
    assertEquals(race.advance(paused,None),next)
    val hard = AppliedInput(101,RaceInput(2,0,0,0),hardStop = Some(true))
    val resumed = race.replay((log :+ hard).asJson.as[Vector[AppliedInput]].toOption.get,102)
    assertEquals(resumed.field.head.metres,paused.field.head.metres)
    assertEquals(resumed.field.head.actual,0.0)
    assert(next.field.head.metres > resumed.field.head.metres)
  }
