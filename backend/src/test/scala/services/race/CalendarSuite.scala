package services.race

import cats.effect.unsafe.implicits.global
import io.circe.Json
import io.circe.syntax.*
import services.account.api.ResolveSessionMessage
import services.career.CareerFixture
import services.career.objects.*
import services.career.objects.apiTypes.*
import services.catalog.objects.*
import services.career.tables.CareerTable.CareerTable
import services.npc.api.PlanNpcTurnMessage
import services.race.api.FinishRaceMessage
import services.race.utils.{RaceDay, RaceInitialization}
import services.race.objects.*
import services.race.objects.apiTypes.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.DatabaseFault
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

class CalendarSuite extends services.system.DatabaseTest:
  private def recorded(f: CareerFixture, v: CareerView, view: RaceAttemptView): RaceAttempt =
    f.db.read(c => RaceAttemptTable.find(c,v.careerId,view.attemptId)).unsafeRunSync().get

  // Controlled placements isolate career branching from stochastic tactics and skills.
  private def place(f: CareerFixture, v: CareerView, race: RaceAttemptView, position: Int,
      dnfFrom: Option[Int] = None): CareerView =
    val others = race.field.map(_.runnerId).filterNot(_ == v.trainee)
    require(position <= race.field.size)
    val order = others.patch(position - 1, Vector(v.trainee), 0).zipWithIndex.map((id,i) =>
      Finish(id,if dnfFrom.exists(_ <= i + 1) then Finish.DidNotFinish else 100.0+i,Vector.empty))
    val result = RaceResult(race.attemptId,race.courseId,order,if dnfFrom.isDefined then RaceLimits.MaxTicks else 1750)
    val prior = recorded(f,v,race)
    val revision = f.resume(v).revision
    val session = f.db.transaction { c =>
      for
        identity <- ResolveSessionMessage(f.token).plan(c)
        claimed <- RaceAttemptTable.claim(c,v.careerId,race.attemptId,"fixture")
        saved <- RaceAttemptTable.checkpoint(c,prior,result.ticks,Vector.empty,"fixture")
      yield
        require(claimed && saved)
        identity
    }.unsafeRunSync()
    val command = FinishRaceMessage(session,revision,"fixture",prior.copy(tick = result.ticks),result)
    f.db.transaction(c => command.plan(c)).unsafeRunSync()
    assertEquals(intercept[RuleViolation](f.db.transaction(c => command.plan(c)).unsafeRunSync()).code,
      ErrorCode.InvalidStage)
    f.resume(v)

  private def untilGoal(f: CareerFixture, v: CareerView): CareerView =
    var current = v
    while !current.goals.exists(_.turn == current.turn) do
      val actions = f.rest(current).actions
      assertEquals(actions.map(_.runnerId).distinct.size,37)
      current = f.resume(current)
    current

  test("every profile has five suitable courses, valid paths and a complete, disjoint field on each goal day") {
    val f = CareerFixture(fresh())
    val data = FieldFixture.data
    for p <- data.profiles.values do
      val v = f.start(p.profileId.value)
      val roster = v.runners.map(_.record)
      val initial = f.db.read(c => CareerTable.findOwned(c, f.user, v.careerId)).unsafeRunSync().get
      for goal <- v.goals do
        val layout = data.courses(goal.courseId)
        val label = s"${p.slug}: ${goal.stage} / ${layout.courseId.value}"
        assert(RaceInitialization.surface(p.aptitudes, layout.surface).ordinal <= Grade.B.ordinal, label)
        assert(RaceInitialization.distance(p.aptitudes, layout.distance).ordinal <= Grade.B.ordinal, label)
        val path = FieldFixture.geometry(goal.courseId.value)
        assertEquals(path.points.last.metres, layout.length.toDouble)
        val plans = f.db.read(c => PlanNpcTurnMessage(data, roster, v.trainee, goal.turn, initial.seed).plan(c))
          .unsafeRunSync()
        val field = RaceDay.select(initial.copy(turn = goal.turn, plans = plans), layout, roster)
        val others = plans.filter(_.courseId.exists(_ != goal.courseId)).groupBy(_.courseId).values
        assertEquals(field.distinct.size, 9, label)
        assert(others.forall(group => group.size >= 2 && group.size <= 9), label)
        assert(!others.flatten.exists(plan => field.contains(plan.runnerId)), label)
        assert(field.contains(v.trainee), label)
        assert(plans.filter(_.courseId.contains(goal.courseId)).forall(plan => field.contains(plan.runnerId)), label)
  }

  test("an optional win does not satisfy a future goal, fourth misses a top-three finish and a retry changes style") {
    val f = CareerFixture(fresh())
    var v = f.start()
    val early = f.enter(v, v.goals.head.courseId)
    assertEquals(early.goal, None)
    v = place(f, v, early, 1)
    for goal <- v.goals.take(2) do
      v = untilGoal(f, v)
      val race = f.enter(v, goal.courseId)
      assertEquals(race.goal, Some(goal))
      v = place(f, v, race, 1)
    v = untilGoal(f, v)
    val classic = f.enter(v, v.goals(2).courseId)
    assertEquals(classic.goal.get.top, 3)
    val failed = place(f, v, classic, 4)
    assertEquals(failed.status, CareerStatus.AwaitingRetry)
    val q = RetryRequest(v.careerId, failed.revision, f.key, classic.attemptId, Style.FrontRunner)
    val next = f.call[RaceAttemptView]("retryrace", q.asJson)
    assertEquals(f.resume(v).race.map(_.attemptId), Some(next.attemptId))
    assertEquals(f.call[RaceAttemptView]("retryrace", q.asJson), next)
    val setup = recorded(f, v, next).setup
    assertEquals(setup.entries.find(_.runnerId == v.trainee).get.style, Style.FrontRunner)
    val passed = place(f, v, next, 3)
    assertEquals(passed.turn, v.turn + 1)
    assertEquals(passed.retries, 2)
  }

  test("short and long careers reach finals with individual deadlines, all other races settle once") {
    for id <- Vector(112001,100101) do
      val f = CareerFixture(fresh())
      var v = f.start(id)
      for g <- v.goals do
        v = untilGoal(f,v)
        assertEquals(v.turn,g.turn)
        assertEquals(intercept[RuleViolation](f.rest(v)).code,ErrorCode.InvalidStage)
        val race = f.enter(v,g.courseId)
        assertEquals(race.goal,Some(g))
        val plans = v.runners.flatMap(_.plan).filter(_.courseId.isDefined)
        val active = f.resume(v)
        assertEquals(active.status,CareerStatus.Racing)
        v = place(f,active,race,if g.stage == Stage.Qualifier then 4 else 1)
        val result = v.latest.get
        val placements = (result.otherEvents ++ result.race).flatMap(e => e.order.map(_.runnerId -> e.courseId))
        assertEquals(placements.map(_._1).distinct.size,placements.size)
        assert(plans.forall(p => placements.contains(p.runnerId -> p.courseId.get)))
        assertEquals(result.actions.map(_.runnerId).distinct.size,37)
        assert(v.runners.find(_.record.runnerId == v.trainee).get.record.goals.exists(_.goal == g))
      assertEquals(v.status,CareerStatus.Champion)
      assertEquals(v.retries,3)
      val log = f.call[ReviewList]("racehistory",CareerRequest(v.careerId).asJson)
      assertEquals(log.attempts.size,5)
      assertEquals(f.resume(v),v)
  }

  test("three retries keep the exact field and other events, winning the last one still counts") {
    val f = CareerFixture(fresh())
    val v = untilGoal(f,f.start())
    var race = f.enter(v,v.goals.head.courseId)
    val first = recorded(f,v,race)
    assertEquals(first.setup.physicsVersion, Some(RaceSetup.Formation))
    for remaining <- Vector(3,2,1) do
      val failed = place(f,v,race,6)
      assertEquals(failed.status,CareerStatus.AwaitingRetry)
      assertEquals(failed.retries,remaining)
      assertEquals(failed.runners,v.runners)
      assertEquals(failed.turn,v.turn)
      val q = RetryRequest(v.careerId,failed.revision,f.key,race.attemptId,Style.LateSurger)
      race = f.call[RaceAttemptView]("retryrace",q.asJson)
      assertEquals(f.call[RaceAttemptView]("retryrace",q.asJson),race)
      val retried = recorded(f,v,race)
      assertEquals(retried.setup.gateSeed, first.setup.gateSeed)
      assertEquals(retried.setup.physicsVersion, first.setup.physicsVersion)
      assertEquals(retried.setup.entries.filterNot(_.runnerId == v.trainee),
        first.setup.entries.filterNot(_.runnerId == v.trainee))
      assertEquals(retried.otherEvents,first.otherEvents)
      assertNotEquals(retried.setup.seed,first.setup.seed)
      assertEquals(f.resume(v).retries,remaining-1)
      assertEquals(intercept[RuleViolation](f.call[Json]("retryrace",q.copy(requestId = f.key).asJson)).code,
        ErrorCode.StaleRevision)
    val passed = place(f,v,race,5)
    assertEquals(passed.status,CareerStatus.Exploring)
    assertEquals(passed.turn,v.turn+1)
    assertEquals(passed.retries,0)
    val history = f.call[ReviewList]("racehistory",CareerRequest(v.careerId).asJson)
    assertEquals(history.attempts.count(_.status == AttemptStatus.Superseded),3)
    assertEquals(history.attempts.count(_.status == AttemptStatus.Finished),1)
  }

  test("accepting a loss and failing the final retry terminate the career without more actions") {
    val f = CareerFixture(fresh())
    for accept <- Vector(true,false) do
      var v = untilGoal(f,f.start())
      var race = f.enter(v,v.goals.head.courseId)
      v = place(f,v,race,6)
      if accept then
        val confirm = AcceptLossRequest(v.careerId,v.revision,f.key,race.attemptId)
        val result = f.call[TurnResult]("acceptloss",confirm.asJson)
        assertEquals(f.call[TurnResult]("acceptloss",confirm.asJson),result)
        v = f.resume(v)
      else
        for i <- 1 to 3 do
          val q = RetryRequest(v.careerId,v.revision,f.key,race.attemptId,Style.EndCloser)
          race = f.call[RaceAttemptView]("retryrace",q.asJson)
          v = place(f,v,race,6)
      assertEquals(v.status,CareerStatus.Ended)
      assertEquals(v.latest.get.actions.size,37)
      assertEquals(intercept[RuleViolation](f.rest(v)).code,ErrorCode.InvalidStage)
  }

  test("a DNF inside the top five misses the goal, retries preserve physics and conceding ends the career") {
    for revision <- PhysicsRevision.values do
      val f = CareerFixture(fresh())
      val v = untilGoal(f,f.start())
      val race = f.enter(v,v.goals.head.courseId)
      assert(race.goal.exists(_.top >= 2))
      // Install the same starting grid under each supported revision without changing the rules for new races.
      val original = recorded(f,v,race).setup.physicsVersion
      val update = s"""UPDATE race_attempts SET state = replace(state,
        '"physicsVersion":${original.asJson.noSpaces}', '"physicsVersion":${revision.code.asJson.noSpaces}')
        WHERE id='${race.attemptId.value}'"""
      f.db.transaction(c => DatabaseFault.execute(c,update)).unsafeRunSync()
      assertEquals(recorded(f,v,race).setup.physicsVersion,revision.code)
      val missed = place(f,v,race,2,Some(2))
      assertEquals(missed.status,CareerStatus.AwaitingRetry)
      val before = missed.race.get.result.get.order
      assertEquals(before(1).runnerId,v.trainee)
      assert(Finish.crossed(before.head) && before.tail.forall(f => !Finish.crossed(f)))
      val retry = RetryRequest(v.careerId,missed.revision,f.key,race.attemptId,Style.EndCloser)
      val next = f.call[RaceAttemptView]("retryrace",retry.asJson)
      assertEquals(recorded(f,v,next).setup.physicsVersion,revision.code)
      val lost = place(f,v,next,1,Some(1))
      val accept = AcceptLossRequest(v.careerId,lost.revision,f.key,next.attemptId)
      val settled = f.call[TurnResult]("acceptloss",accept.asJson)
      val player = settled.actions.find(_.runnerId == v.trainee).get
      assertEquals(player.position,Some(1))
      assert(!player.success)
      assertEquals(f.resume(v).status,CareerStatus.Ended)
  }
