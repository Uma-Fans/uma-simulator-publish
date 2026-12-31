package services.race

import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*
import scala.concurrent.duration.*

class FormationSuite extends munit.FunSuite:
  override val munitTimeout: Duration = 5.minutes
  private val balanced = Vector(0,0,1,1,1,2,2,3,3)
  private val layouts = List(11401,10301,10304,10104,10309,10811)
  private val equal = TacticalFixture.solo(10301).setup.entries.head
  private def field(id: Int, seed: Long, version: Int, player: Int, styles: Vector[Int],
      ground: Condition = Condition.Firm, stat: Int = 600): RaceEngine =
    val base = FieldFixture.engine(id,9,seed,human = player >= 0).setup
    val entries = base.entries.zip(styles).map { (e,i) =>
      e.copy(style = Style.fromOrdinal(i),aptitudes = equal.aptitudes,skills = Vector.empty,
        stats = Stats(stat,stat,stat,stat,stat))
    }
    val setup = base.copy(entries=entries,physicsVersion=Some(version),manualMovement=Some(player >= 0),
      controlled=Option.when(player >= 0)(entries(styles.indexOf(player)).runnerId),condition=ground)
    RaceEngine(setup,FieldFixture.data,FieldFixture.geometry(id))

  private class Metrics:
    val ranks = Array.fill(2,4)(Vector.empty[Int])
    val wins = Array.fill(4)(0)
    val reached = Array.fill(4)(0)
    var observations = 0
    val faults = Array(0,0)
    var misses = 0
    var badLead = 0
    var slow = 0
    var empty = 0
    var runners = 0
    var earlyEmpty = 0
    var minHP = 1.0
    var maxTime = 0.0
    var minTime = Double.PositiveInfinity
    def sample(state: RaceState, race: RaceEngine, styles: Vector[Int], phase: Int, human: Boolean): Unit =
      val bands = styles.sorted
      val order = state.field.map(m => styles(m.runnerId.value-1))
      if !human && order.head != styles.min then badLead += 1
      for i <- order.indices if race.setup.controlled.contains(state.field(i).runnerId) == human do
        val style = order(i)
        ranks(phase)(style) :+= i+1
        observations += 1
        if bands(i) != style then
          misses += 1
          faults(phase) += 1

    def play(r: RaceEngine, styles: Vector[Int], human: Boolean, kick: Boolean = false): Unit =
      var s = r.initial
      var phase = 0
      var pushed = false
      while !FinishOrder.complete(s) && s.tick < RaceTrace.MaxTicks do
        val start = kick && !pushed && s.field.exists(m =>
          r.setup.controlled.contains(m.runnerId) && m.metres >= r.track.limits(2))
        val control = if s.tick == 0 && r.setup.controlled.isDefined then Some(TacticalFixture.forward(0))
          else if start then Some(TacticalFixture.forward(s.tick,1)) else None
        pushed ||= start
        val next = r.advance(s,control)
        if next.field.exists(m => m.hp == 0 && m.metres + 100 < r.track.length) then earlyEmpty += 1
        if phase < 2 && next.field.head.metres >= r.track.limits(phase+1) then
          sample(s,r,styles,phase,human)
          phase += 1
        s = next
      val first = s.field.head
      assert(s.field.forall(_.finish.isDefined))
      wins(styles(first.runnerId.value-1)) += 1
      for m <- s.field if r.setup.controlled.contains(m.runnerId) == human do
        val fraction = m.hp / r.initial.field.find(_.runnerId == m.runnerId).get.hp
        minHP = minHP.min(fraction)
        runners += 1
        if m.hp <= 0 then empty += 1
        if first.runnerId == m.runnerId then reached(styles(m.runnerId.value-1)) += 1
        val time = m.finish.get
        minTime = minTime.min(time)
        maxTime = maxTime.max(time)
        if time < r.track.length / 27 || time > r.track.length / 15 then slow += 1

    def report(label: String, verify: Boolean = true): Unit =
      val means = ranks.map(_.map(xs => xs.sum.toDouble/xs.size.max(1)))
      val medians = ranks.map(_.map(xs => if xs.isEmpty then 0 else xs.sorted.apply(xs.size/2)))
      for phase <- 0 to 1 do
        if verify then
          val present = ranks(phase).indices.filter(i => ranks(phase)(i).nonEmpty)
          present.zip(present.drop(1)).foreach { (a,b) =>
            assert(means(phase)(a) < means(phase)(b))
            assert(medians(phase)(a) < medians(phase)(b))
          }
        println(s"$label phase=$phase misses=${faults(phase)} avg="+means(phase).map(x => f"$x%.2f").mkString(",")+" median="+medians(phase).mkString(","))
      println(s"$label misses=$misses/$observations badLead=$badLead wins=${wins.mkString(",")} won=${reached.mkString(",")} slow=$slow empty=$empty/$runners min=$minHP earlyDryTicks=$earlyEmpty times=$minTime..$maxTime")

      if verify then
        assertEquals(slow,0)
        assert(misses <= observations * .04)
        assertEquals(badLead,0)

  for version <- List(RaceSetup.Campus,RaceSetup.Formation); manual <- List(false,true) do
    test(s"balanced v$version manual=$manual") {
      val meter = new Metrics
      for course <- layouts; seed <- 1L to 16L do
        val rider = if manual then (seed%4).toInt else -1
        meter.play(field(course,seed,version,rider,balanced),balanced,manual,kick=manual)
      meter.report(s"v$version balanced manual=$manual",version == RaceSetup.Formation)
      if version == RaceSetup.Formation then
        assert(meter.misses < .01 * meter.observations)
        assert(meter.wins.forall(n => n >= 6 && n <= 50))
        assert(meter.reached.forall(_ > 0))
        assert(meter.empty * 10 < meter.runners)
    }

  for styles <- List(Vector(1,1,1,2,2,2,3,3,3),Vector.fill(6)(0) ++ Vector.fill(3)(1),
      Vector.fill(5)(1) ++ Vector.fill(4)(2),Vector.fill(9)(0)) do
    test(s"v6 adaptive bands ${styles.mkString}") {
      val meter = new Metrics
      for course <- layouts; seed <- 1L to 4L; manual <- List(false,true) do
        val rider = if manual then styles((seed*2).toInt) else -1
        meter.play(field(course,seed,RaceSetup.Formation,rider,styles),styles,false)
      meter.report(s"v6 adaptive ${styles.mkString}")
    }

  for ground <- List(Condition.Firm, Condition.Heavy) do
    test(s"cruise $ground") {
      val meter = new Metrics
      for course <- FieldFixture.data.courses.keys.toVector.sortBy(_.value); style <- 0 to 3 do
        meter.play(field(course.value,42,RaceSetup.Formation,style,balanced,ground,100),balanced,true)
      meter.report(s"v6 cruise $ground")
      assertEquals(meter.runners,552)
      assert(meter.misses < .01 * meter.observations)
      assertEquals(meter.empty,0)
    }

  test("v6 nine-runner closing versus full effort") {
    for course <- layouts do
      val differences = for style <- 0 to 3; seed <- 1L to 6L yield
        val race = field(course,seed,RaceSetup.Formation,style,balanced,stat=if seed%2==0 then 100 else 1200)
        def finish(push: Boolean): Double =
          var state = race.initial
          val id = race.setup.controlled.get
          def hero = state.field.find(_.runnerId == id).get
          while state.tick < RaceTrace.MaxTicks && hero.finish.isEmpty do
            val e = if push || hero.metres >= race.track.limits(2) then 1.0 else 0.0
            state = race.advance(state,Some(TacticalFixture.forward(state.tick,e)))
          hero.finish.get
        finish(true) - finish(false)
      assert(differences.min > 1)
      println(f"v6 pack $course ${differences.count(_>0)}/${differences.size} min=${differences.min}%.3f avg=${differences.sum/differences.size}%.3f")
  }

  test("real skill sets and unequal abilities still form a pack") {
    val meter = new Metrics
    for course <- FieldFixture.data.courses.keys.toVector.sortBy(_.value) do
      val base = FieldFixture.engine(course.value,9,5000L + course.value,human=false).setup
      val r = RaceEngine(base.copy(physicsVersion=Some(RaceSetup.Formation)),FieldFixture.data,FieldFixture.geometry(course.value))
      meter.play(r,base.entries.map(_.style.ordinal),false)
    meter.report("v6 skills")
    assert(meter.wins.forall(_ > 0))
    assert(meter.misses < .01 * meter.observations)
    assert(meter.empty < .15 * meter.runners)
  }
