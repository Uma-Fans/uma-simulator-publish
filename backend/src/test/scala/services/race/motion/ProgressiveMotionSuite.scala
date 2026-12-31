package services.race

import io.circe.syntax.*
import services.catalog.objects.*
import services.race.FieldFixture.{data, engine, geometry}
import services.race.objects.*
import services.race.utils.*

class ProgressiveMotionSuite extends munit.FunSuite:
  private val forward = RaceInput(0,1,0,0)
  private val push = forward.copy(effort = 1)
  private val still = forward.copy(pace = 0)

  private def setup(course: Int, count: Int, seed: Long): RaceSetup =
    val field = engine(course,count,seed).setup
    val profile = data.profiles(ProfileId(112001))
    val matched = field.entries.map(e => RaceEntry(e.runnerId,profile.profileId,Style.FrontRunner,
      profile.stats,profile.aptitudes,Vector.empty))
    field.copy(entries = matched, manualMovement = Some(true), physicsVersion = Some(RaceSetup.Progressive))

  private def simulate(s: RaceSetup): RaceEngine = RaceEngine(s,data,geometry(s.courseId.value))
  private val solo = simulate(setup(10301,1,133))
  private def step(state: RaceState, input: RaceInput): RaceState =
    solo.advance(state,Some(input.copy(sequence = state.tick)))

  test("the same entrant draws the same start and builds the same speed under W or NPC control") {
    for course <- Vector(10301,10106,10606); seed <- 1L to 12L do
      val s = setup(course,9,seed)
      val player = simulate(s)
      val npc = simulate(s.copy(controlled = None,manualMovement = Some(false)))
      assert(player.initial.field.forall(m => m.actual == 0 && m.speed == 0 && m.metres == 0))
      val start = player.replay(Vector(AppliedInput(0,forward)),15)
      val automated = npc.replay(Vector.empty,15)
      val me = start.field.find(m => s.controlled.contains(m.runnerId)).get
      val other = automated.field.find(_.runnerId == me.runnerId).get
      assertEqualsDouble(me.metres,other.metres,1e-8)
      assertEqualsDouble(me.speed,other.speed,1e-8)
      assertEqualsDouble(me.hp,other.hp,1e-8)
      assert(start.field.head.metres - me.metres < 1.0)
  }

  test("equal fields have a close start without requiring a right mouse boost") {
    def gap(s: RaceSetup, input: RaceInput, ticks: Int): Double =
      val field = simulate(s).replay(Vector(AppliedInput(0,input)),ticks).field
      val (me, opponents) = field.partition(m => s.controlled.contains(m.runnerId))
      opponents.map(_.metres).max - me.head.metres
    val fields = (1L to 36L).map(setup(10301,9,_))
    val regular = fields.map(gap(_,forward,15))
    val previous = fields.map(s => gap(s.copy(physicsVersion = None),forward,15))
    val boosted = fields.map(gap(_,push,75))
    assert(previous.sum / fields.size > 3)
    assert(regular.sum / fields.size < .5)
    assert(regular.max < 1.0)
    assert(boosted.min > -7.0)
  }

  test("a standing start tapers into cruise and effort builds and eases over multiple strides") {
    val states = Vector.iterate(solo.initial,121)(s => step(s,forward)).map(_.field.head)
    assert(states(15).speed > 6 && states(15).speed < 10)
    assert(states(30).speed > 12 && states(30).speed < 16)
    assert(states(45).speed - states(30).speed < states(30).speed - states(15).speed)
    assert(states(90).speed > 19 && states(90).speed < 22)
    for (a,b) <- states.zip(states.tail) do
      assert(b.metres >= a.metres && b.speed - a.speed < .75)
    val cruising = solo.replay(Vector(AppliedInput(0,forward)),120)
    val initial = cruising.field.head
    val pressed = step(cruising,push).field.head
    assert(pressed.speed > initial.speed && pressed.speed < initial.speed + .2)
    val fast = Vector.iterate(cruising,31)(s => step(s,push)).last
    val steady = Vector.iterate(cruising,31)(s => step(s,forward)).last
    assert(fast.field.head.speed > steady.field.head.speed + 1)
    assert(fast.field.head.hp < steady.field.head.hp)
    val eased = step(fast,forward)
    assertEqualsDouble(fast.field.head.speed - eased.field.head.speed,2.4 / 15,1e-8)
    val relaxed = Vector.iterate(eased,21)(s => step(s,forward)).last
    assert(relaxed.field.head.speed < fast.field.head.speed - 1)
    val empty = fast.copy(field = fast.field.map(_.copy(hp = 0)))
    assertEquals(step(empty,push).field,step(empty,forward).field)
    assertEquals(step(fast,still).field.head.actual,0.0)
    assertEquals(step(fast,still).field.head.metres,fast.field.head.metres)
  }

  test("stall partitions do not repeatedly sap a diagonal launch or push a stationary runner") {
    val diagonal = forward.copy(steering = 1)
    val straight = solo.replay(Vector(AppliedInput(0,forward)),8).field.head
    val angled = solo.replay(Vector(AppliedInput(0,diagonal)),8).field.head
    assertEqualsDouble(angled.metres,straight.metres,1e-8)
    assertEqualsDouble(angled.speed,straight.speed,1e-8)
    assertEquals(angled.lane,straight.lane)
    for input <- List(still,still.copy(steering = 1),still.copy(effort = 1),forward.copy(pace = -1)) do
      val idle = solo.replay(Vector(AppliedInput(0,input)),8).field.head
      assertEquals(idle.metres,0.0)
      assertEquals(idle.lane,straight.lane)
      assertEquals(idle.actual,0.0)
      assertEquals(idle.hp,solo.initial.field.head.hp)
  }

  test("steering shares the speed budget and cannot instantly reverse or bank speed against a rail") {
    val moving = solo.replay(Vector(AppliedInput(0,push)),100)
    val prior = moving.field.head
    val angled = step(moving,push.copy(steering = 1)).field.head
    val straight = step(moving,push).field.head
    assert(angled.lane > prior.lane && angled.lane - prior.lane < .15)
    assertEqualsDouble(math.hypot(angled.metres - prior.metres,angled.lane - prior.lane),
      straight.metres - prior.metres,1e-8)
    val reverse = step(moving,push.copy(pace = -1)).field.head
    assert(reverse.metres < prior.metres && reverse.speed < 1)
    val rail = moving.copy(field = Vector(prior.copy(lane = .43)))
    val blocked = step(rail,still.copy(steering = -1))
    assertEquals(blocked.field.head.speed,0.0)
    assert(step(blocked,forward).field.head.speed < 1)
  }

  test("steering corrections preserve drive and sidesteps do not launch down the course") {
    val zigzag = Vector.iterate(solo.initial,31) { s =>
      step(s,forward.copy(steering = if s.tick % 2 == 0 then 1 else -1))
    }
    val straight = solo.replay(Vector(AppliedInput(0,forward)),30)
    assertEqualsDouble(zigzag.last.field.head.speed,straight.field.head.speed,1e-6)
    assert(zigzag.last.field.head.metres < straight.field.head.metres)
    val sideways = still.copy(steering = 1)
    val side = Vector.iterate(solo.initial.copy(tick = 30),11)(s => step(s,sideways)).last
    val run = Vector.iterate(solo.initial.copy(tick = 30),11)(s => step(s,forward)).last
    assertEqualsDouble(side.field.head.speed,run.field.head.speed,1e-7)
    assertEquals(side.field.head.metres,0.0)
    val across = step(straight,sideways.copy(pace = .001)).field.head
    assert(across.metres - straight.field.head.metres < .001)
    assert(across.lane > straight.field.head.lane)
  }

  test("blocked opponents must build speed again when a gap opens") {
    val race = simulate(setup(10301,2,131))
    val blocked = race.initial.field.find(m => !race.setup.controlled.contains(m.runnerId)).get
      .copy(metres = 32,previous = 32,speed = 20,actual = 0,dash = false)
    val open = race.initial.copy(tick = 70,field = Vector(blocked))
    val moving = race.advance(open,None).field.head
    assert(moving.actual > 0 && moving.actual < 1)
    assert(moving.metres > blocked.metres && moving.metres < blocked.metres + .05)
  }

  test("a temporary speed modifier counts once per stride and does not act like a collision") {
    val race = simulate(setup(10301,1,131).copy(controlled = None,manualMovement = Some(false)))
    val cruising = race.replay(Vector.empty,120)
    def strides(effects: Vector[ActiveEffect]) =
      // Start mid-effect. The previous snapshot already includes the change.
      val field = cruising.field.map(m => m.copy(effects = effects, actual = m.speed + effects.map(_.value).sum))
      Vector.iterate(cruising.copy(field = field),6)(s => race.advance(s,None)).map(_.field.head)
    val normal = strides(Vector.empty)
    val slowed = strides(Vector(ActiveEffect(SkillId(200881),21,-.15,123,0,0)))
    for i <- 1 to 3 do
      assertEqualsDouble(slowed(i).speed,normal(i).speed,1e-8)
      assertEqualsDouble(slowed(i).actual,normal(i).actual - .15,1e-8)
    assertEqualsDouble(slowed(4).actual,normal(4).actual,1e-8)
    val boosted = strides(Vector(ActiveEffect(SkillId(100281),22,.25,123,0,0)))
    assertEqualsDouble(boosted(3).actual,normal(3).actual + .25,1e-8)
    assert(boosted(4).actual > normal(4).actual)
    assertEqualsDouble(boosted(5).actual,normal(5).actual,1e-8)
  }

  test("power affects acceleration and the finishing spurt cannot reduce an active push") {
    val entry = solo.setup.entries.head
    def start(power: Int) =
      val revised = entry.copy(stats = entry.stats.copy(power = power))
      simulate(solo.setup.copy(entries = Vector(revised))).replay(Vector(AppliedInput(0,forward)),30).field.head
    assert(start(1200).speed > start(100).speed)
    val regular = PaceRules.manualTarget(20,None,1)
    assertEquals(PaceRules.manualTarget(20,Some(Spurt(700,20.25,1)),1),regular)
    val full = PaceRules.manualTarget(20,Some(Spurt(700,23,2)),1)
    assert(full > 23 && full < 24)
    val rates = (0 to 22).map(v => EnduranceRules.rate(v,21,500,false,Surface.Turf,Condition.Firm,
      progressive = true))
    assertEquals(rates.head,0.0)
    assert(rates.zip(rates.tail).forall((a,b) => a < b))
  }

  test("saved manual attempts without a version keep the old grid and curve, unknown rules fail closed") {
    val current = setup(10301,9,132)
    val json = current.asJson.mapObject(_.remove("physicsVersion"))
    val old = simulate(json.as[RaceSetup].toOption.get)
    assertEquals(old.initial.field.count(_.speed == 3),8)
    val start = old.replay(Vector(AppliedInput(0,push)),15)
    assert(start.field.find(m => current.controlled.contains(m.runnerId)).get.speed > 22)
    assert(current.copy(physicsVersion = Some(99)).asJson.as[RaceSetup].isLeft)
  }
