package services.race

import io.circe.syntax.*
import scala.math.*
import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*
import services.race.TacticalFixture.*
import scala.concurrent.duration.*

class TacticalControlSuite extends munit.FunSuite:
  // The full route matrix runs millions of steps alongside the other physics suites.
  override val munitTimeout: Duration = 2.minutes

  private val held = Vector(AppliedInput(0, forward(0)))
  private val player = solo(10301)

  private def race(course: Int, seed: Long, manual: Boolean, count: Int = 9, version: Int = RaceSetup.Tactical): RaceEngine =
    val source = FieldFixture.engine(course, count, seed, human = manual).setup
    val setup = source.copy(physicsVersion = Some(version), manualMovement = Some(manual))
    RaceEngine(setup, FieldFixture.data, FieldFixture.geometry(course))

  test("equal starts, pre-held diagonals, standing still and missed first inputs") {
    val entry = player.setup.entries.head.copy(style = Style.FrontRunner)
    for version <- List(RaceSetup.Progressive, RaceSetup.Tactical, RaceSetup.Inertial, RaceSetup.Campus) do
      def gap(seed: Long, tick: Int): Double =
        val s = FieldFixture.engine(10301, 9, seed).setup
        val entries = s.entries.map(e => entry.copy(runnerId = e.runnerId))
        val config = s.copy(physicsVersion = Some(version), manualMovement = Some(true), entries = entries)
        val run = RaceEngine(config, FieldFixture.data, FieldFixture.geometry(10301))
        val field = run.replay(Vector(AppliedInput(tick, forward(0))), 15).field
        val me = field.find(m => config.controlled.contains(m.runnerId)).get
        field.head.metres - me.metres
      val early = (1L to 36L).map(gap(_,0))
      val late = (1L to 36L).map(gap(_,2))
      println(f"v$version 1s gap vs leader n=36 W mean=${early.sum/36}%.3f max=${early.max}%.3f missing two ticks mean=${late.sum/36}%.3f")
      assert(early.max < 1 && early.sum / 36 < .5)
      assert(late.sum - early.sum > .5 * 36)
    val straight = player.replay(held, 8).field.head
    val angled = player.replay(Vector(AppliedInput(0, RaceInput(0,1,1,0))), 8).field.head
    assertEqualsDouble(straight.metres, angled.metres, 1e-8)
    assertEqualsDouble(straight.lane, angled.lane, 1e-8)
    for input <- List(RaceInput(0,0,0,1), RaceInput(0,0,1,1), RaceInput(0,-1,0,0)) do
      val idle = player.replay(Vector(AppliedInput(0,input)),8).field.head
      assertEquals(idle.actual,0.0)
      assertEquals(idle.metres,0.0)
      assertEquals(idle.hp,player.initial.field.head.hp)
  }

  test("bounded diagonal, braking, reversing and clipping to rails do not store free momentum") {
    for version <- List(RaceSetup.Progressive,RaceSetup.Tactical,RaceSetup.Inertial) do
      val run = solo(10301,version = version)
      val moving = run.replay(held,120)
      val m = moving.field.head
      val angle = run.advance(moving,Some(RaceInput(1,1,1,0)))
      val turn = Vector.iterate(angle,4)(s => run.advance(s,None)).last
      val released = run.advance(turn,Some(forward(2)))
      val coast = Vector.iterate(released,5)(s => run.advance(s,None)).map(_.field.head)
      val stop = coast.indexWhere(m => abs(m.lateral) < 1e-7) + 1
      val side = turn.field.head.lateral
      val drift = coast.last.lane - turn.field.head.lane
      println(f"v$version 4-tick W+D speed=$side%.3f m/s drift=$drift%.3f m stop=$stop ticks")
      if version != RaceSetup.Progressive then
        assert(side >= 3.2 && side <= 4.2 && drift < .11 && stop == 2)
        assertEqualsDouble(strideLength(angle,m),run.advance(moving,None).field.head.metres - m.metres,1e-8)
      if version == RaceSetup.Tactical then
        val back = run.advance(moving,Some(RaceInput(1,-1,0,0))).field.head
        assert(back.metres < m.metres && back.speed < 1)
        val rail = moving.copy(field = Vector(m.copy(lane = .43)))
        val blocked = run.advance(rail,Some(RaceInput(1,0,-1,1))).field.head
        assertEquals(blocked.hp,m.hp)
        assertEquals(blocked.actual,0.0)
        assertEquals(blocked.speed,0.0)
  }

  private def strideLength(ang: RaceState, start: Motion): Double =
    val m = ang.field.head
    hypot(m.metres - start.metres,m.lane - start.lane)

  test("body contact charges only resolved motion and idling cannot gain speed") {
    val run = race(10301,42L,manual = true,count = 2)
    val (leader, rest) = run.initial.field.partition(m => run.setup.controlled.contains(m.runnerId))
    val a = leader.head.copy(metres = 101, previous = 101, lane = 6)
    val b = rest.head.copy(metres = 100.37999, previous = 99, lane = 6, actual = 20, speed = 20)
    def step(y: Double) =
      val field = Vector(a.copy(lane = y),b)
      run.advance(run.initial.copy(tick = 100,field = field),None).field.find(_.runnerId == b.runnerId).get
    val blocked = step(6)
    assertEquals(blocked.metres,b.metres)
    assertEquals(blocked.hp,b.hp)
    assertEquals(blocked.speed,0.0)
    assert(step(3).hp < b.hp)
  }

  test("a tiny effort cannot buy a full closing sprint") {
    val peak = Some(23.0)
    def goal(e: Double) = PaceRules.tacticalTarget(20,peak,e)
    assert(goal(1) > PaceRules.tacticalTarget(20,None,1))
    assertEqualsDouble(goal(.5),(goal(1)+goal(0))*.5,1e-8)
    val late = player.replay(held,580)
    assert(late.field.head.metres >= player.track.length*2/3)
    def next(e: Double) = player.advance(late,Some(forward(1,e))).field.head
    assertEqualsDouble(next(1e-9).actual,next(0).actual,1e-7)
    assertEqualsDouble(next(1e-9).hp,next(0).hp,1e-7)
    assert(!next(1e-9).sprinting && next(1).sprinting)
  }

  test("new attempts replay through a save boundary with or without a player") {
    for course <- List(10301,10606,10811); manual <- List(true,false) do
      val run = race(course,6842L,manual)
      val log = if manual then FieldFixture.trace else Vector.empty
      val setup = run.setup.asJson.as[RaceSetup].toOption.get
      val resumed = RaceEngine(setup,FieldFixture.data,FieldFixture.geometry(course))
      val events = log.map(e => e.tick -> e).toMap
      var state = resumed.replay(log.takeWhile(_.tick < 173),173)
      if manual then assertEquals(resumed.advance(state,Some(forward(1))),resumed.advance(state,None))
      while !FinishOrder.complete(state) && state.tick < RaceTrace.MaxTicks do
        state = resumed.applyEvent(state,events.get(state.tick))
      assert(state.field.forall(_.finish.nonEmpty))
      assertEquals(state,run.replay(log))
      assertEquals(resumed.result(state),run.result(state))
  }

  test("DNF has no crossing time and follows every finisher at the manual cutoff") {
    val run = race(10301,42L,manual = true)
    val end = run.replay(Vector.empty)
    val order = run.result(end).order
    assertEquals(end.tick,RaceTrace.MaxTicks)
    assertEquals(end.field.last.finish,None)
    assertEquals(order.last.seconds,-1.0)
    assert(run.setup.controlled.contains(order.last.runnerId))
    assert(order.init.forall(_.seconds > 0))
  }

  for version <- List(RaceSetup.Tactical,RaceSetup.Inertial,RaceSetup.Campus,RaceSetup.Formation) do
    test(s"v$version all 138 paths finish and replay with nine real skill sets in both modes") {
      val courses = FieldFixture.data.courses.keysIterator.map(_.value).toVector.sorted
      val controls = Vector(AppliedInput(0,forward(0)), AppliedInput(60,forward(1,1)),
        AppliedInput(150,forward(2)), AppliedInput(525,forward(3,1)))
      var ticks = 0L
      var sprinters = 0
      for id <- courses; manual <- List(false,true) do
        val run = race(id,9119L + id,manual,version = version)
        val log = if manual then controls else Vector.empty
        val end = run.replay(log)
        assert(end.field.forall(m => m.finish.nonEmpty && m.hp.isFinite && m.hp >= 0),s"course=$id manual=$manual")
        assertEquals(run.replay(log),end)
        ticks += end.tick
        sprinters += end.field.count(m => !run.setup.controlled.contains(m.runnerId) && m.spurt.exists(_.level > 0))
      println(s"v$version routes=${courses.size} races=${courses.size * 2} replayed steps=$ticks NPCs with closing plans=$sprinters")
      assert(sprinters > courses.size * 10)
    }
