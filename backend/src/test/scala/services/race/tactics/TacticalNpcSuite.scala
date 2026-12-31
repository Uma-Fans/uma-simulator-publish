package services.race

import scala.math.abs
import services.catalog.objects.{CourseId,Style}
import services.catalog.objects.Style.{FrontRunner,LateSurger,PaceChaser}
import services.race.objects.*
import services.race.utils.*

class TacticalNpcSuite extends munit.FunSuite:
  private val baseline = TacticalFixture.solo(10606).setup.entries.head

  private def race(course: Int, seed: Long, manual: Boolean, version: Int = RaceSetup.Tactical,
      styles: Vector[Style] = Vector.empty): RaceEngine =
    val source = FieldFixture.engine(course,9,seed,human = manual).setup
    val entries = source.entries.zipWithIndex.map { (e,i) =>
      e.copy(style = styles.lift(i).getOrElse(e.style), stats = baseline.stats,
        aptitudes = baseline.aptitudes, skills = Vector.empty)
    }
    val setup = source.copy(entries = entries, manualMovement = Some(manual), physicsVersion = Some(version))
    RaceEngine(setup,FieldFixture.data,FieldFixture.geometry(course))

  private val trial = race(10606,1L,false)
  private val starters = trial.initial.field.sortBy(_.runnerId.value)
  private def runner(id: Int, x: Double, lane: Double, v: Double = 20): Motion =
    starters(id-1).copy(metres = x, previous = x-v/15, lane = lane, speed = v, actual = v, dash = false)

  private def plan(tick: Int, runners: Motion*): Vector[RunnerIntent] = planAt(trial, tick, runners*)

  private def planAt(r: RaceEngine, tick: Int, runners: Motion*): Vector[RunnerIntent] =
    val field = FinishOrder.ordered(runners.toVector)
    val facts = field.zipWithIndex.map { (m,i) =>
      val entry = r.setup.entries.find(_.runnerId == m.runnerId).get
      new RaceFacts(r.setup,r.track,entry,field,i+1,tick,m.hp,0)
    }
    RaceTactics.tactical(facts)

  test("front runners take the rail early, closers anticipate the bend from the straight") {
    val lead = runner(1,120,2.64)
    val closer = runner(4,120,2.64)
    assertEquals(plan(7,lead).head.steering,0.0)
    assert(plan(8,lead).head.steering < 0)
    assertEquals(plan(200,closer).head.steering,0.0)
    assertEquals(trial.track.at(315).corner,0)
    assert(plan(200,runner(4,315,2.64)).head.steering < 0)
  }

  test("a closer chooses an outside exit and holds the direction until the next decision") {
    val leader = runner(1,2302,6,16)
    val closer = runner(4,2300,6,21)
    assert(plan(200,leader,closer).last.steering > 0)
    // Remove the blocker on a bend. A fresh decision would now favour the rail.
    val moving = runner(4,315,6.1).copy(lateral = .9)
    for tick <- 201 to 211 do assert(plan(tick,moving).head.steering > 0)
    assert(plan(212,runner(4,315,7.12)).head.steering < 0)
  }

  test("rank priority reserves the only available slot and a boxed runner yields") {
    val blocker = runner(1,302,.55,18)
    val inner = runner(2,300,.55)
    val outer = runner(3,299.8,2.64)
    val intents = plan(200,blocker,inner,outer)
    assert(intents(1).steering > 0)
    assertEquals(intents(2).steering,0.0)
    val boxed = plan(200,runner(1,301,.55,18),inner,runner(3,299.8,1.52))(1)
    assertEquals(boxed.steering,0.0)
    assert(boxed.pace < 0)
  }

  test("v4 can leave a nearly aligned leader after a full window, without crossing an outside reservation") {
    val current = race(10606, 1L, false, RaceSetup.Inertial)
    val lead = runner(1, 300.62, .56)
    val me = runner(2, 300, .55)
    val queued = me.copy(history = me.history.copy(frontTime = 12))
    assertEquals(plan(200, lead, queued).last.steering, 0.0)
    assertEquals(planAt(current, 200, lead, me).last.steering, 0.0)
    assert(planAt(current, 200, lead, queued).last.steering > 0)
    val boxed = planAt(current, 200, lead, queued, runner(3, 299.9, 1.52))
    assertEquals(boxed(1).steering, 0.0)
  }

  test("drafting cannot pull a runner back into the pocket it just left") {
    val outside = runner(1,120,2.64)
    assertEquals(plan(200,runner(2,122.6,1.52),outside).last.steering,0.0)
    assert(plan(200,runner(2,124.6,1.52),outside).last.steering < 0)
  }

  test("wait for space before moving into another blocked lane") {
    val me = runner(1,1050,1.52)
    val ahead = runner(2,1051.2,1.52)
    val inner = runner(3,1051.8,.55)
    val outside = runner(4,1050,2.64)
    // Both leaders are within the two-metre passing distance.
    // Wait for the inside runner to open a usable lead.
    val boxed = plan(200,me,ahead,inner,outside)(2)
    assertEquals(boxed.steering,0.0)
    assert(boxed.pace < 0)
    assert(plan(200,me,ahead,runner(3,1055,.55),outside)(2).steering < 0)
  }

  private final class RunnerTrack(val origin: Double):
    var moved = false
    var direction = 0
    var lastChange = 0
    var slow = 0
    var following = 0
    var minLane = origin

  private final class FieldMetrics:
    var early = 0
    var inward = 0
    var shifts = 0
    var quickReversals = 0
    var within12 = 0
    var within24 = 0
    var outer = 0
    var joined = 0
    var movedIn = 0
    var slowTicks = 0
    var runningTicks = 0
    var stopped = 0
    var maxSlow = 0
    var maxRail = 0
    var maxFollowing = 0
    var maxSpread = 0.0
    var times = Vector.empty[Double]

    private def record(m: Motion, t: RunnerTrack, tick: Int, track: CourseProgress): Unit =
      val delta = m.lane - t.origin
      if !t.moved && abs(delta) >= .25 then
        t.moved = true
        if m.metres < 100 then
          early += 1
          if delta < 0 then inward += 1
      // Count the first lateral run and each subsequent change of sign.
      // Ignore small residual velocities while settling on a slot.
      if abs(m.lateral) > .3 then
        val sign = if m.lateral > 0 then 1 else -1
        if t.direction != sign then
          if t.direction != 0 then
            val elapsed = tick - t.lastChange
            if elapsed < 10 then quickReversals += 1
            if elapsed <= 12 then within12 += 1
            if elapsed <= 24 then within24 += 1
          t.direction = sign
          t.lastChange = tick
          shifts += 1
      if m.metres <= track.length / 2 then t.minLane = t.minLane.min(m.lane)
      // Exclude the launch and the partial final stride from speed checks.
      if m.metres >= 100 && m.finish.isEmpty then
        runningTicks += 1
        val advance = (m.metres - m.previous) * 15
        if advance < .1 then stopped += 1
        if advance < .7 * track.base then
          t.slow += 1
          slowTicks += 1
          maxSlow = maxSlow.max(t.slow)
        else t.slow = 0
        maxFollowing = maxFollowing.max(m.history.frontTime)
        if m.lane < 2 && m.history.frontTime > 0 then
          t.following += 1
          maxRail = maxRail.max(t.following)
        else t.following = 0

    private def checkClear(state: RaceState, i: Int, width: Double, inertial: Boolean, context: String): Unit =
      val m = state.field(i)
      if m.lane < .42999 || m.lane > width - .42999 then fail(s"rail violation $context $m")
      var j = 0
      while j < i do
        val other = state.field(j)
        if other.finish.isEmpty && abs(m.metres-other.metres) < .61999 &&
            abs(m.lane-other.lane) < .64999 then
          val dx = (abs(m.metres - other.metres) - .47).max(0)
          val dy = (abs(m.lane - other.lane) - .50).max(0)
          if !inertial || dx * dx + dy * dy < .14999 * .14999 then
            fail(s"overlap $context tick=${state.tick} $m $other")
        j += 1

    def observe(r: RaceEngine): Unit =
      val tactical = r.setup.physics.usesTacticalRules
      val inertial = r.setup.physics.usesInertialContact
      val human = r.setup.controlled
      val context = s"${r.setup.courseId} manual=${human.isDefined} seed=${r.setup.seed}"
      var state = r.initial
      // FieldFixture IDs run from 1 to 9. Race order changes every tick.
      val runners = state.field.sortBy(_.runnerId.value).map(m => new RunnerTrack(m.lane))
      while state.tick < RaceTrace.MaxTicks && !FinishOrder.complete(state) &&
          (tactical || state.field.exists(_.metres < 100)) do
        state = r.advance(state,Option.when(human.isDefined && state.tick == 0)(TacticalFixture.forward(0)))
        var i = 0
        while i < state.field.size do
          val m = state.field(i)
          if !human.contains(m.runnerId) then record(m,runners(m.runnerId.value - 1),state.tick,r.track)
          if tactical && m.finish.isEmpty then checkClear(state,i,r.track.path.width,inertial,context)
          i += 1
      if tactical then
        assert(state.field.forall(_.finish.nonEmpty),s"DNF $context")
        for m <- r.initial.field.takeRight(3) if !human.contains(m.runnerId) do
          outer += 1
          val y = runners(m.runnerId.value - 1).minLane
          if y <= r.track.path.width * .5 + .05 then joined += 1
          if y <= m.lane - 1.0 then movedIn += 1
        val finish = state.field.filterNot(m => human.contains(m.runnerId)).map(_.finish.get)
        maxSpread = maxSpread.max(finish.max - finish.min)
        times ++= finish

  test("nine-runner fields leave their stalls, avoid overlap and finish in manual and automatic races") {
    for course <- List(10301,10101,10506,10606,10811); manual <- List(false,true) do
      val old = new FieldMetrics
      val current = new FieldMetrics
      for seed <- 1L to 12L do
        old.observe(race(course,seed,manual,RaceSetup.Progressive))
        current.observe(race(course,seed,manual))
      import current.*
      val total = 12 * (if manual then 8 else 9)
      println(s"NPC $course manual=$manual n=$total first 100 m v2=${old.early} v3=$early inward=$inward " +
        s"direction runs=$shifts quick reversals=$quickReversals <=12=$within12 <=24=$within24")
      assert(inward > total / 5)
      assert(early > old.early)
      assertEquals(quickReversals,0)
      assert(within12 < shifts * .15, s"$course manual=$manual 12-tick reversals $within12/$shifts")
      assert(within24 < shifts * .25, s"$course manual=$manual 24-tick reversals $within24/$shifts")
  }

  private val fields = List(
    "6F3P" -> (Vector.fill(6)(FrontRunner) ++ Vector.fill(3)(PaceChaser)),
    "5P4L" -> (Vector.fill(5)(PaceChaser) ++ Vector.fill(4)(LateSurger)),
    "9F" -> Vector.fill(9)(FrontRunner))
  for version <- List(RaceSetup.Tactical, RaceSetup.Inertial, RaceSetup.Campus, RaceSetup.Formation); (label, styles) <- fields
      course <- List(11401,10504,10608,10507); manual <- List(false,true) do
    test(s"v$version dense field $label course=$course manual=$manual can converge, follow and pass") {
      val metrics = new FieldMetrics
      for seed <- 1L to 6L do metrics.observe(race(course,seed,manual,version,styles))
      import metrics.*
      println(s"Dense v$version $label $course manual=$manual early=$early inward=$inward " +
        s"shifts=$shifts fast=$quickReversals rev=$within12 outer=$outer moved=$movedIn inner=$joined " +
        s"ticks=$runningTicks slow=$slowTicks maxSlow=$maxSlow stopped=$stopped follow=$maxFollowing maxRail=$maxRail " +
        f"span=$maxSpread%.3f fastest=${times.min}%.3f slowest=${times.max}%.3f")
      assert(early > times.size / 2 && inward > times.size / 2)
      assert(shifts > 0 && within12 < .10 * shifts)
      assertEquals(quickReversals,0)
      assert(outer > 0 && movedIn >= .75 * outer && joined >= .35 * outer)
      assertEquals(stopped,0)
      assert(maxSlow < 12 && slowTicks < .001 * runningTicks)
      assert(maxRail < 225 && maxFollowing < 300)
      assert(maxSpread < .06 * times.min)
      val reference = FieldFixture.data.courses(CourseId(course)).length
      assert(times.min > reference / 25.0 && times.max < reference / 16.0)
    }
