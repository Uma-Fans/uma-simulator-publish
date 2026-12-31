package services.race

import io.circe.syntax.*
import services.career.objects.RunnerId
import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*
import services.race.FieldFixture.*

class FieldSuite extends munit.FunSuite:
  private val pair = engine(10606,2)
  private val bodies = pair.initial.field.sortBy(_.runnerId.value)
  private def motion(i: Int, m: Double, lane: Double, v: Double) =
    bodies(i).copy(metres = m, previous = m - v / 15, lane = lane, actual = v, speed = v,
      dash = false, hp = 1800, rank = 2-i)

  test("older pace-control attempts still replay with their original speed curve") {
    val single = engine(10606, 1)
    val race = RaceEngine(single.setup.copy(directControl = Some(true)), data, geometry(10606))
    val braking = Vector(AppliedInput(0, RaceInput(0, -1, 1, 0)))
    assertEquals(race.replay(braking, 3).field.head.lane, race.initial.field.head.lane)
    assert(!race.replay(braking, 45).field.head.dash)
    assert(race.replay(braking).field.head.finish.nonEmpty)
    val start = race.replay(Vector.empty, 120)
    def drive(pace: Double, effort: Double): Motion =
      race.replay(Vector(AppliedInput(120, RaceInput(0, pace, 0, effort))), 150).field.head
    val slow = drive(-1, 0)
    val steady = drive(0, 0)
    val push = drive(1, 0)
    val sprint = drive(1, 1)
    assert(slow.speed < steady.speed - 4 && slow.speed >= .65 * race.track.base)
    assert(sprint.speed > push.speed + 1 && push.speed > steady.speed + 1)
    assert(sprint.hp < push.hp && push.hp < steady.hp && steady.hp < slow.hp)
    val input = RaceInput(0, 1, 1, 1)
    val turned = race.advance(start, Some(input))
    assert(turned.field.head.lane > start.field.head.lane)
    assertEquals(turned, race.replay(Vector(AppliedInput(120, input)), 121))
    val legacy = single.setup.asJson.mapObject(_.remove("directControl")).as[RaceSetup].toOption.get
    assertEquals(legacy, single.setup)
    assertEquals(RaceEngine(legacy, data, geometry(10606)).replay(trace), single.replay(trace))
  }

  test("manual input starts at rest, stops on release and moves in all four directions") {
    val single = engine(10606, 1)
    val race = RaceEngine(single.setup.copy(manualMovement = Some(true)), data, geometry(10606))
    val still = race.replay(Vector(AppliedInput(0, RaceInput(0,0,0,1))), 60)
    assertEquals(still.field.head.metres, 0.0)
    assertEquals(still.field.head.actual, 0.0)
    assertEquals(still.field.head.hp, race.initial.field.head.hp)
    val run = race.replay(Vector(AppliedInput(0, RaceInput(0,1,0,0))), 60)
    val fast = race.replay(Vector(AppliedInput(0, RaceInput(0,1,0,1))), 60)
    assert(fast.field.head.metres > run.field.head.metres && fast.field.head.hp < run.field.head.hp)
    def step(x: Double, y: Double) = race.advance(run, Some(RaceInput(1,x,y,0))).field.head
    val m = run.field.head
    assertEquals(step(0,0).metres, m.metres)
    assertEquals(step(0,0).actual, 0.0)
    assert(step(-1,0).metres < m.metres)
    assert(step(0,-1).lane < m.lane && step(0,1).lane > m.lane)
    assertEquals(step(0,1).metres, m.metres)
    assert(step(1,1).actual <= step(1,0).actual + 1e-6)
    val tired = run.copy(field = Vector(m.copy(hp = 0)))
    assertEquals(race.advance(tired, Some(RaceInput(1,0,0,1))).field.head.actual, 0.0)
    val switched = single.replay(Vector(AppliedInput(10,RaceInput(0,0,0,0),Some(true))), 30)
    assertEquals(switched.field.head.metres, single.replay(Vector.empty,10).field.head.metres)
  }

  test("a stationary runner stays at the grid, other runners finish and the cutoff records DNF") {
    val group = engine(10301,9)
    val race = RaceEngine(group.setup.copy(manualMovement = Some(true)), data, geometry(10301))
    val end = race.replay(Vector.empty)
    val hero = end.field.last
    assertEquals(hero.metres,0.0)
    assertEquals(hero.finish,None)
    assertEquals(hero.runnerId,RunnerId(1))
    assert(end.field.init.forall(_.finish.nonEmpty))
    assertEquals(race.result(end).order.last.seconds,-1.0)
    assertEquals(end.tick,RaceTrace.MaxTicks)
    assert(race.snapshot(end).finished)
  }

  test("moving backward, crossing a lane and standing still cannot pass through another runner") {
    val hero = motion(0,100,5,25)
    val rival = motion(1,98,5,25)
    def resolve(other: Motion, first: Motion, second: Motion) =
      LaneRules.resolve(Vector(hero,other),Vector(first,second),100,1000,Some(hero.runnerId))
    val headOn = resolve(rival,hero.copy(metres = 98.4),rival.copy(metres = 99.6))
    assert(headOn.head.metres - headOn.last.metres >= .62)
    val crossing = resolve(rival.copy(metres = 100,lane = 6),hero.copy(lane = 6.6),rival.copy(metres = 100,lane = 6))
    assert(crossing.last.lane - crossing.head.lane >= .65)
    val still = resolve(rival,hero,rival.copy(metres = 100))
    assertEquals(still.head.metres,100.0)
    assertEquals(still.head.speed,0.0)
    assert(still.head.metres - still.last.metres >= .62)
  }

  test("ease off behind a blocked path, steer clear, then pass on the outside") {
    val pursuer = motion(0,1050,4,20)
    val leader = motion(1,1051.1,4,18.7)
    val ordered = Vector(leader,pursuer)
    var state = pair.initial.copy(tick = 800,field = ordered)
    val old = state
    state = pair.advance(state,Some(RaceInput(0,-1,0,0)))
    assert(state.field.last.actual < pursuer.actual)
    assertEquals(state.field.last.history.frontTime, 1)
    val blocked = pair.advance(old,Some(RaceInput(1,1,0,1)))
    assert(blocked.field.last.metres < blocked.field.head.metres)
    var passed = false
    for tick <- 2 to 110 do
      val steering = if tick <= 12 then 1.0 else 0.0
      state = pair.advance(state,Some(RaceInput(tick,1,steering,1)))
      val (a, b) = state.field.head -> state.field.last
      if a.runnerId == pursuer.runnerId then passed = true
      assert(a.metres - b.metres >= .61 || math.abs(a.lane - b.lane) >= .64)
      assert(state.field.forall(m => m.lane >= .43 && m.lane <= 11.57))
    assert(passed)
  }

  test("two simultaneous requests for the same gap cannot swap sides or overlap") {
    val a = motion(0,300,5,19)
    val b = motion(1,300,6,19)
    val left = a.copy(metres = 301.2,lane = 5.34)
    val right = b.copy(metres = 301.2,lane = 5.66)
    val field = LaneRules.resolve(Vector(a,b),Vector(left,right),240,2400)
    assert(field.last.lane - field.head.lane >= .65 - 1e-7)
    assertEquals(field.head.lane,5.34)
    assertEqualsDouble(field.last.lane,5.99,1e-7)
  }

  test("use sub-tick crossing times on the last circuit even when progress is tied") {
    val a = motion(0,2398.9,4,18)
    val b = motion(1,2398.85,6,21)
    val finish = LaneRules.resolve(Vector(a,b),Vector(a.copy(metres=2400.1),b.copy(metres=2400.25)),1800,2400)
    assertEquals(finish.map(_.metres),Vector(2400.0,2400.0))
    assertEqualsDouble(finish.head.finish.get,120+1.1/1.2/15,1e-9)
    assertEqualsDouble(finish.last.finish.get,120+1.15/1.4/15,1e-9)
    assertEquals(FinishOrder.ordered(finish).head.runnerId, b.runnerId)
    val track = engine(10507,2)
    for lap <- Vector(1,2) do
      val m = track.track.length - lap * track.track.path.period
      val earlier = track.initial.copy(tick = 100,field = Vector(a.copy(metres=m-.4),b.copy(metres=m-.5)))
      assert(track.advance(earlier,None).field.forall(r => r.metres > m && r.finish.isEmpty))
  }

  test("an uphill recovery can turn a previously unaffordable last spurt into a sprint") {
    val heal = SkillId(201282)
    val runner = pair.setup.entries.head.copy(skills = Vector(heal))
    val seed = (1L to 500L).find(s => SkillActivation.allowed(data.skills(heal),runner,s)).get
    val setup = pair.setup.copy(seed = seed,entries = Vector(runner))
    val active = RaceEngine(setup,data,geometry(10606))
    val plain = RaceEngine(setup.copy(entries = Vector(runner.copy(skills = Vector.empty))),data,geometry(10606))
    val stats = RaceInitialization.adjust(runner,active.track.layout,setup.condition,Map.empty)
    val gate = (300 to 950).map(_.toDouble).find { hp =>
      EnduranceRules.spurt(active.track,runner,stats,hp,1960,setup,1530).level == 2
    }.get
    val stalled = Spurt(2400,18,0)
    val old = motion(0,1960,2,19).copy(hp = gate-10, spurt = Some(stalled))
    val state = active.initial.copy(tick = 1530,field = Vector(old))
    val result = active.advance(state,Some(RaceInput(3,1,0,1))).field.head
    val tired = plain.advance(state,Some(RaceInput(3,1,0,1))).field.head
    assertEquals(result.spurt.get.level,2)
    assertEquals(tired.spurt.get,stalled)
    assert(result.hp - tired.hp > 35)
    assertEquals(result.history.used.keySet,Set(2012820))
  }

  test("the live spurt flag follows player effort, available HP and the previous tick's vision timeout") {
    val hero = motion(0, 1950, 2, 20).copy(spurt = Some(Spurt(1900, 23, 2)),
      effects = Vector(ActiveEffect(SkillId(110581), 8, 5, 1530, 0, 0)))
    val field = Vector(motion(1, 1972, 2, 18), hero)
    val entry = pair.setup.entries.find(_.runnerId == hero.runnerId).get
    def observed(t: Int) = new RaceFacts(pair.setup, pair.track, entry, field, 2, t, 2200, 0)
    assert(observed(1529).overtake)
    assert(!observed(1530).overtake)
    val old = pair.initial.copy(tick = 1530, field = field)
    def flag(s: RaceState) = pair.snapshot(s).field.find(_.runnerId == hero.runnerId).get.spurt
    val passive = pair.advance(old, None)
    assert(!flag(passive))
    val pushed = pair.advance(passive, Some(RaceInput(1, 1, 0, 0)))
    assert(flag(pushed))
    assert(!flag(pair.advance(pushed, Some(RaceInput(2, 0, 0, 0)))))
    assert(!flag(pair.advance(old.copy(field = field.updated(1, hero.copy(hp = 0))), Some(RaceInput(3, 1, 0, 0)))))
  }

  test("a temporary speed effect can decide a pass and expires without a persistent boost") {
    val bonus = ActiveEffect(SkillId(110581),21,1.5,1231,0,0)
    val noBase = pair.setup.entries.map(_.copy(skills = Vector.empty))
    val race = RaceEngine(pair.setup.copy(entries=noBase), data, geometry(10606))
    val hero = motion(0,1800,2,20)
    val other = motion(1,1800.06,4,20)
    val prior = race.initial.copy(tick = 1230, field = Vector(other,hero))
    val withBonus = prior.copy(field = Vector(other,hero.copy(effects = Vector(bonus))))
    val first = race.advance(withBonus,None)
    val later = race.advance(first,None)
    assertEquals(first.field.head.runnerId,RunnerId(1))
    assertEquals(race.advance(prior,None).field.head.runnerId,RunnerId(2))
    val after = later.field.find(_.runnerId == RunnerId(1)).get
    assertEquals(after.history.passes,1)
    assert(after.effects.isEmpty)
    assertEqualsDouble(after.actual,after.speed,1e-10)
    val gradual = bonus.copy(kind = 22)
    val another = prior.copy(field = Vector(other,hero.copy(effects = Vector(gradual))))
    val retained = race.advance(race.advance(another,None),None).field.find(_.runnerId == RunnerId(1)).get
    assert(retained.effects.isEmpty && retained.speed > after.speed + 1.2)
  }

  test("body separation holds across full fields of simultaneous steering and timing changes") {
    for seed <- 1L to 6L do
      val race = engine(10606,9,seed)
      var s = race.initial
      while s.tick < 2300 && s.field.exists(_.finish.isEmpty) do
        val t = s.tick
        s = race.advance(s,Option.when(t % 23 == 0)(RaceInput(t,.8,if t%46==0 then -1 else 1,.35)))
        val field = s.field.filter(_.finish.isEmpty)
        for i <- field.indices; j <- 0 until i do
          val gap = math.abs(field(i).metres-field(j).metres)
          val width = math.abs(field(i).lane-field(j).lane)
          if gap < .61999 && width < .64999 then
            fail(s"Contact at seed $seed, tick $t: $gap m forward, $width m sideways")
      assert(s.field.forall(_.finish.isDefined))
  }
