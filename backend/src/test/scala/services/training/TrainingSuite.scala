package services.training

import cats.effect.unsafe.implicits.global
import io.circe.Json
import io.circe.syntax.*
import services.catalog.CatalogFixture
import services.catalog.objects.*
import services.career.CareerFixture
import services.career.objects.*
import services.career.tables.RunnerTable.RunnerTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.training.objects.*
import services.training.objects.apiTypes.*
import services.training.tables.TrainingSessionTable.TrainingSessionTable
import services.training.utils.{Drills, FieldCourses, StoredWorkout, TrainingRewards}
import java.nio.file.{Files, Path}

object TrainingSuite:
  val FieldSeed = 22L

class TrainingSuite extends services.system.DatabaseTest:
  private val data = CatalogFixture.current

  private def sample(t: DrillTarget, answer: Int): DrillSample =
    val book = t.books.lift(answer).map(_.shelf)
    val first = book.fold(t.start)(b => FieldPoint(b.x-.72,b.z))
    val last = book.fold(t.finish)(b => FieldPoint(b.x-.72,b.z))
    val time = t.action match
      case DrillAction.Read => 3600
      case DrillAction.Shoot => 1200
      case _ => t.parMs
    val path = Vector.tabulate(13) { i =>
      val f = i / 12.0
      val height = t.action match
        case DrillAction.Swim => .32
        case DrillAction.Read | DrillAction.Shoot => .13
        case DrillAction.Hurdle if i == 12 => .70
        case _ => .05
      DrillPoint(math.round(f*time).toInt, first.x + f*(last.x-first.x) +
        (if book.isDefined then .27*math.sin(f*math.Pi) else 0), height, first.z + f*(last.z-first.z))
    }
    DrillSample(path,book,t.books.lift(answer).fold(t.finishId)(_.shelfId))

  private def perfect(s: TrainingSession) =
    s.targets.zipWithIndex.map((t,i) => sample(t,s.answers.lift(i).getOrElse(-1)))

  test("every activity supports auto and verified manual inputs, including interruption and resume") {
    val f = CareerFixture(fresh())
    for activity <- data.activities; mode <- TrainingMode.values do
      val v = f.start()
      val id = v.careerId
      val start = BeginTrainingRequest(id,0,f.key,activity.kind,activity.facility,mode,Vector.empty,
        Option.when(mode == TrainingMode.Manual)(CatalogFixture.layout.version))
      val view = f.call[TrainingSessionView]("begintraining",start.asJson)
      assertEquals(view.risk,0)
      assertEquals(intercept[RuleViolation](f.call[Json]("begintraining",
        start.copy(expectedRevision = 1, requestId = f.key, mode = TrainingMode.Automatic).asJson)).code,
        ErrorCode.InvalidStage)
      val complete = CompleteTrainingRequest(id,view.revision,f.key,view.id,Vector.empty)
      val q = mode match
        case TrainingMode.Automatic =>
          val wrong = complete.copy(samples = Vector(DrillSample(Vector.empty,None,"invalid")))
          assertEquals(intercept[RuleViolation](f.call[Json]("completetraining",wrong.asJson)).code,
            ErrorCode.InvalidEvidence)
          complete
        case TrainingMode.Manual =>
          val s = f.db.read(c => TrainingSessionTable.find(c,id,view.id,CatalogFixture.venues)).unsafeRunSync().get
          // Advance the test clock without sleeping through the course.
          f.db.transaction(c => TrainingSessionTable.progress(c,id,s.copy(started = s.started-60000))).unsafeRunSync()
          val samples = perfect(s)
          assert(view.solutions.isEmpty && view.grades.isEmpty)
          val checkpoint = CheckpointRequest(id,view.revision,f.key,view.id,0,samples.head)
          val invalid = checkpoint.copy(sample = DrillSample(Vector.empty,None,"invalid"))
          assertEquals(intercept[RuleViolation](f.call[Json]("checkpointtraining",invalid.asJson)).code,
            ErrorCode.InvalidEvidence)
          val swapped = checkpoint.copy(sample = samples.head.copy(objectId = "unrelated"))
          assertEquals(intercept[RuleViolation](f.call[Json]("checkpointtraining",swapped.asJson)).code,
            ErrorCode.InvalidEvidence)
          val noId = checkpoint.asJson.mapObject(_.add("sample",samples.head.asJson.mapObject(_.remove("objectId"))))
          assertEquals(intercept[RuleViolation](f.call[Json]("checkpointtraining",noId)).code,ErrorCode.BadRequest)
          assertEquals(f.resume(v).session,Some(view))
          val saved = f.call[TrainingSessionView]("checkpointtraining",checkpoint.asJson)
          assertEquals(f.resume(v).session,Some(saved))
          assertEquals(saved.progress,1)
          assertEquals(saved.grades, Vector(1.0))
          assertEquals(saved.solutions.size,if activity.kind == ActivityKind.Study then 1 else 0)
          assertEquals(f.call[TrainingSessionView]("checkpointtraining",checkpoint.asJson),saved)
          val repeated = checkpoint.copy(requestId = f.key,expectedRevision = saved.revision)
          assertEquals(intercept[RuleViolation](f.call[Json]("checkpointtraining",repeated.asJson)).code,
            ErrorCode.InvalidEvidence)
          val missing = complete.copy(expectedRevision = saved.revision)
          assertEquals(intercept[RuleViolation](f.call[Json]("completetraining",missing.asJson)).code,
            ErrorCode.InvalidEvidence)
          val last = samples.tail.zipWithIndex.foldLeft(saved) { case (previous,(sample,i)) =>
            val next = CheckpointRequest(id,previous.revision,f.key,view.id,i+1,sample)
            val current = f.call[TrainingSessionView]("checkpointtraining",next.asJson)
            assertEquals(current.progress,i+2)
            assertEquals(current.grades,Vector.fill(i+2)(1.0))
            assertEquals(current.solutions.size,if activity.kind == ActivityKind.Study then i+2 else 0)
            assertEquals(f.call[TrainingSessionView]("checkpointtraining",next.asJson),current)
            assertEquals(f.resume(v).session,Some(current))
            current
          }
          missing.copy(expectedRevision = last.revision)
      val done = f.call[CompleteTrainingResponse]("completetraining",q.asJson)
      assertEquals(done.score,if mode == TrainingMode.Manual then 1.0 else .5)
      val next = f.resume(v)
      val report = next.latest.flatMap(_.workout).get
      assertEquals(report.splits.isDefined,mode == TrainingMode.Manual)
      report.splits.foreach { splits =>
        assertEquals(splits.size,5)
        assert(splits.forall(split => split.grade == 1.0 && split.elapsedMs.exists(_ > 0)))
      }
      // The latest report in pre-upgrade saves has no per-section fields.
      assertEquals(report.asJson.mapObject(_.remove("splits")).as[TrainingReport],Right(report.copy(splits = None)))
      assertEquals(next.turn,2)
      assertEquals(done.result.actions.map(_.runnerId).distinct.size,37)
      val me = next.runners.find(_.record.runnerId == v.trainee).get
      assertEquals(me.record.energy,math.min(100,100 + activity.energy))
      assertEquals(me.record.points,120+math.round(activity.points*(if mode == TrainingMode.Manual then 1.3 else 1)).toInt)
      val cap = f.rest(next).actions.find(_.runnerId == v.trainee).get
      assertEquals(cap.energy,100-me.record.energy)
  }

  test("manual enrollment needs the exact campus version before reserving a workout or consuming a key") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val req = BeginTrainingRequest(v.careerId,v.revision,f.key,ActivityKind.Sprint,"south-straight",
      TrainingMode.Manual,Vector.empty)
    val wrong = req.copy(expectedLayoutVersion = Some(CatalogFixture.layout.version + 1))
    for body <- List(req.asJson,req.asJson.mapObject(_.remove("expectedLayoutVersion")),wrong.asJson) do
      assertEquals(intercept[RuleViolation](f.call[Json]("begintraining",body)).code,ErrorCode.Incompatible)
      assertEquals(f.resume(v),v)
    val matching = req.copy(expectedLayoutVersion = Some(CatalogFixture.layout.version))
    val session = f.call[TrainingSessionView]("begintraining",matching.asJson)
    assertEquals(f.resume(v).turn,v.turn)
    assertEquals(session.revision,v.revision+1)
    assertEquals(session.layoutVersion,CatalogFixture.layout.version)
  }

  test("bounded physical traces, cumulative clock and ordering survive interruption") {
    val f = CareerFixture(fresh())
    val views = data.activities.map { activity =>
      val v = f.start()
      val request = BeginTrainingRequest(v.careerId, 0, f.key, activity.kind, activity.facility,
        TrainingMode.Manual,Vector.empty,Some(CatalogFixture.layout.version))
      val view = f.call[TrainingSessionView]("begintraining", request.asJson)
      val s = f.db.read(c => TrainingSessionTable.find(c,v.careerId,view.id,CatalogFixture.venues)).unsafeRunSync().get
      val samples = perfect(s)
      val now = s.started + samples.map(_.trace.last.elapsedMs).sum
      val partial = s.copy(samples = samples.take(3))
      assert(Drills(CatalogFixture.layout).valid(partial, samples.drop(3), now))
      assert(!Drills(CatalogFixture.layout).valid(partial, samples.drop(3), now - 201))
      assert(Drills(CatalogFixture.layout).valid(s, samples, now))
      assert(!Drills(CatalogFixture.layout).valid(s, samples, s.started))
      assert(!Drills(CatalogFixture.layout).valid(s, samples :+ samples.head, now))
      assert(!Drills(CatalogFixture.layout).valid(s, Vector(samples(1)), now))
      val first = samples.head
      assert(!Drills(CatalogFixture.layout).valid(s, Vector(first.copy(objectId = "another-mark")), now))
      assertEquals(view.layoutVersion,CatalogFixture.layout.version)
      def rejects(trace: Vector[DrillPoint]): Unit =
        assert(!Drills(CatalogFixture.layout).valid(s, Vector(first.copy(trace = trace)), now))
      rejects(Vector.empty)
      rejects(first.trace.updated(1,first.trace.head))
      rejects(first.trace.updated(3,first.trace(3).copy(x = 10000)))
      rejects(first.trace.updated(4,first.trace(4).copy(y = -10)))
      rejects(first.trace.updated(7,first.trace(7).copy(z = Double.NaN)))
      rejects(first.trace ++ first.trace ++ first.trace ++ first.trace)
      activity.kind.toString -> view.copy(targets = FieldCourses.challenge(activity.kind,TrainingSuite.FieldSeed,CatalogFixture.layout)._1).asJson
    }
    // The accelerated Godot contact tests use actual public course descriptions.
    Files.writeString(Path.of("target/field-drills.json"),Json.obj(views*).noSpaces)
  }

  test("all five archived activities reject malformed traces before scoring and keep old motion evidence") {
    val f = CareerFixture(fresh())
    val venues = CatalogFixture.venues
    for activity <- data.activities do
      val v = f.start()
      val start = BeginTrainingRequest(v.careerId,0,f.key,activity.kind,activity.facility,
        TrainingMode.Manual,Vector.empty,Some(venues.current))
      val id = f.call[TrainingSessionView]("begintraining",start.asJson).id
      val session = f.db.read(c => TrainingSessionTable.find(c,v.careerId,id,venues)).unsafeRunSync().get
      val first = perfect(session).head
      val trace = first.trace
      def withTrace(path: Vector[DrillPoint]) = session.copy(samples = Vector(first.copy(trace = path)))
      def load(s: TrainingSession) = StoredWorkout.decode(s.asJson.noSpaces,venues,s.layoutVersion)
      for broken <- List(Vector.empty, trace.take(2), trace.updated(1,trace.head),
          trace.updated(1,trace(1).copy(elapsedMs = -1)), Vector.fill(4)(trace).flatten) do
        val damaged = withTrace(broken)
        assertEquals(intercept[RuleViolation](load(damaged)).code,ErrorCode.Incompatible)
        assert(!Drills(CatalogFixture.layout).valid(damaged,Vector.empty,session.started+60000))
      assert(!Drills.validTrace(first.copy(trace = trace.updated(1,trace(1).copy(y = Double.PositiveInfinity)))))
      val archived = withTrace(trace.updated(1,trace(1).copy(y = 20)))
      assertEquals(load(archived),archived)
      val corrupted = withTrace(Vector.empty)
      assertEquals(intercept[RuleViolation](Drills(CatalogFixture.layout).grades(corrupted)).code,ErrorCode.Incompatible)
      f.db.transaction(c => TrainingSessionTable.progress(c,v.careerId,corrupted)).unsafeRunSync()
      assertEquals(intercept[RuleViolation](f.resume(v)).code,ErrorCode.Incompatible)
  }

  test("sprint evidence allows a 60 Hz crossing at campus pace without accumulating sample tolerance") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val a = data.activities.find(_.kind == ActivityKind.Sprint).get
    val r = BeginTrainingRequest(v.careerId,0,f.key,a.kind,a.facility,TrainingMode.Manual,Vector.empty,
      Some(CatalogFixture.layout.version))
    val id = f.call[TrainingSessionView]("begintraining",r.asJson).id
    val s = f.db.read(c => TrainingSessionTable.find(c,v.careerId,id,CatalogFixture.venues)).unsafeRunSync().get
    val drills = Drills(CatalogFixture.layout)
    def run(offset: Double, ms: Int): Vector[DrillSample] =
      perfect(s).map { sample =>
        sample.copy(trace = sample.trace.zipWithIndex.map { (p,i) =>
          p.copy(elapsedMs = math.round(i*ms/12.0).toInt, x = p.x+offset, z = -245.25, y = .052)
        })
      }
    val full = run(.333,1000)
    assert(drills.valid(s,full,s.started+5000))
    assert(drills.valid(s.copy(samples = full.take(2)),full.drop(2),s.started+5000))
    assert(!drills.valid(s,full,s.started+4500))
    assert(!drills.valid(s,run(.34,1000),s.started+5000))
    // 200 mm too far overall although every individual interval is within 45 mm.
    assert(!drills.valid(s,run(.0,990),s.started+5000))
    val first = full.head
    val skip = first.trace.updated(4,first.trace(4).copy(x = first.trace(4).x + .15))
    assert(!drills.valid(s,Vector(first.copy(trace = skip)),s.started+5000))
  }

  test("pace, flags, hurdle clearance, goal line and shelf identity change the grade") {
    val f = CareerFixture(fresh())
    for a <- data.activities do
      val v = f.start()
      val r = BeginTrainingRequest(v.careerId,0,f.key,a.kind,a.facility,TrainingMode.Manual,Vector.empty,Some(CatalogFixture.layout.version))
      val id = f.call[TrainingSessionView]("begintraining",r.asJson).id
      val s = f.db.read(c => TrainingSessionTable.find(c,v.careerId,id,CatalogFixture.venues)).unsafeRunSync().get
      val good = perfect(s)
      def compare(i: Int, bad: DrillSample): Unit =
        val all = good.updated(i,bad)
        assert(Drills(CatalogFixture.layout).valid(s,all,s.started+90000))
        val grades = Drills(CatalogFixture.layout).grades(s.copy(samples = all))
        assert(grades(i) < .85, s"${a.kind} should lose credit: $grades")
      val first = good.head
      a.kind match
        case ActivityKind.Sprint =>
          compare(0,first.copy(trace = first.trace.map(p => p.copy(z = -245.25))))
          compare(1,good(1).copy(trace = good(1).trace.map(_.copy(y = .05))))
        case ActivityKind.Swimming | ActivityKind.Cycling =>
          compare(0,first.copy(trace = first.trace.map(p => p.copy(elapsedMs = p.elapsedMs*2))))
          if a.kind == ActivityKind.Cycling then
            val last = good.last.trace
            val kerb = last.last.copy(y = -.133,elapsedMs = last.last.elapsedMs-17)
            val step = last.init ++ Vector(kerb,last.last.copy(y = .15))
            assert(Drills(CatalogFixture.layout).valid(s,good.init :+ good.last.copy(trace = step),s.started+90000))
            assert(!Drills(CatalogFixture.layout).valid(s,good.init :+ good.last.copy(trace = step.updated(12,kerb.copy(y = -.6))),s.started+90000))
          val skipped = first.copy(trace = first.trace.map(p => p.copy(x = p.x + 3)))
          assert(!Drills(CatalogFixture.layout).valid(s,Vector(skipped),s.started+90000))
        case ActivityKind.Football =>
          val miss = first.trace.zipWithIndex.map((p,i) => p.copy(z = -36.0 + 5.0*i/12))
          compare(0,first.copy(trace = miss))
          // Near the target but stopped in front of the line. A timeout records a miss.
          val short = first.trace.updated(12,first.trace.last.copy(x = s.targets.head.finish.x + .10,elapsedMs = 1850))
          compare(0,first.copy(trace = short))
          assert(!Drills(CatalogFixture.layout).valid(s,Vector(first.copy(trace = first.trace.take(6))),s.started+90000))
        case ActivityKind.Study =>
          val other = sample(s.targets.head,(s.answers.head+1)%3)
          compare(0,other)
          assert(!Drills(CatalogFixture.layout).valid(s,Vector(other.copy(book = first.book)),s.started+90000))
          assert(!Drills(CatalogFixture.layout).valid(s,Vector(first.copy(book = None)),s.started+90000))
  }

  test("a current workout with two prior grades resumes at the third section and settles once") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val r = BeginTrainingRequest(v.careerId,0,f.key,ActivityKind.Sprint,"south-straight",TrainingMode.Manual,Vector.empty,Some(CatalogFixture.layout.version))
    val view = f.call[TrainingSessionView]("begintraining",r.asJson)
    val s = f.db.read(c => TrainingSessionTable.find(c,v.careerId,view.id,CatalogFixture.venues)).unsafeRunSync().get
    val upgraded = s.copy(priorGrades = Vector(1.0,0.0))
    for invalid <- List(s.copy(version=2),s.copy(version=4),s.copy(priorGrades=Vector(1.1))) do
      assertEquals(intercept[RuleViolation](StoredWorkout.decode(invalid.asJson.noSpaces,CatalogFixture.venues,1)).code,
        ErrorCode.Incompatible)
    assertEquals(StoredWorkout.decode(upgraded.asJson.noSpaces,CatalogFixture.venues,1),upgraded)
    f.db.transaction(c => TrainingSessionTable.progress(c,v.careerId,upgraded.copy(started = s.started-60000))).unsafeRunSync()
    val resumed = f.resume(v).session.get
    assertEquals(resumed.progress,2)
    val q = CompleteTrainingRequest(v.careerId,resumed.revision,f.key,view.id,perfect(s).drop(2))
    assertEquals(f.call[CompleteTrainingResponse]("completetraining",q.asJson).score,.8)
    assertEquals(f.resume(v).turn,2)
  }

  test("shelves use the same rounded planar millimetres as the campus, with a strict 90 mm limit") {
    val layout = CatalogFixture.layout
    val rules = Drills(layout)
    val mark = layout.library.shelves.head
    val a = FieldPoint(mark.x,mark.z)
    for
      distance <- Vector(.085,.09,.095)
      direction <- Vector(1,-1)
      b <- Vector(a.copy(x = a.x + distance*direction),a.copy(z = a.z + distance*direction))
    do assertEquals(rules.sameShelf(a,b),distance < .09)
    assert(!rules.sameShelf(a,FieldPoint(a.x + .054,a.z - .072)))
    assert(rules.sameShelf(a,FieldPoint(a.x - .054,a.z + .071)))
  }

  test("the original layout owns a saved session even if the current gates moved") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val activity = data.activities.find(_.kind == ActivityKind.Cycling).get
    val start = BeginTrainingRequest(v.careerId,0,f.key,activity.kind,activity.facility,
      TrainingMode.Manual,Vector.empty,Some(CatalogFixture.layout.version))
    val view = f.call[TrainingSessionView]("begintraining",start.asJson)
    val session = f.db.read(c => TrainingSessionTable.find(c,v.careerId,view.id,CatalogFixture.venues))
      .unsafeRunSync().get
    val partial = session.copy(samples = perfect(session).take(2))
    val saved = partial.asJson.noSpaces
    val layout = CatalogFixture.layout
    val marks = layout.cycle.marks
    val updated = layout.copy(version = 2,cycle = layout.cycle.copy(marks =
      marks.updated(1,marks(1).copy(x = marks(1).x + 2))))
    val catalog = CatalogFixture.venues.copy(current = 2,layouts = Map(1 -> layout,2 -> updated))
    assertEquals(StoredWorkout.decode(saved,catalog,1),partial)
    assert(!FieldCourses.matches(partial,updated))
    val shifted = partial.asJson.hcursor.downField("targets").downArray.downField("start").downField("x")
      .withFocus(_ => 1234.asJson).top.get
    assertEquals(intercept[RuleViolation](StoredWorkout.decode(shifted.noSpaces,catalog,1)).code,ErrorCode.Incompatible)
    for damaged <- List(partial.asJson.mapObject(_.remove("layoutVersion")),
        partial.asJson.hcursor.downField("targets").downArray.withFocus(_.mapObject(_.remove("startId"))).top.get,
        partial.asJson.hcursor.downField("samples").downArray.withFocus(_.mapObject(_.remove("objectId"))).top.get) do
      assertEquals(intercept[RuleViolation](StoredWorkout.decode(damaged.noSpaces,catalog,1)).code,ErrorCode.Incompatible)
    val wrongMark = partial.copy(targets = partial.targets.updated(0,partial.targets.head.copy(finishId = "bad")))
    val wrongSample = partial.copy(samples = partial.samples.updated(0,partial.samples.head.copy(objectId = "bad")))
    for changed <- Vector(wrongMark,wrongSample) do
      assertEquals(intercept[RuleViolation](StoredWorkout.decode(changed.asJson.noSpaces,catalog,1)).code,
        ErrorCode.Incompatible)
    assertEquals(intercept[RuleViolation](StoredWorkout.decode(saved,catalog.copy(layouts = Map(2 -> updated)),1)).code,
      ErrorCode.Incompatible)
    assertEquals(intercept[RuleViolation](StoredWorkout.decode(saved,catalog,2)).code,ErrorCode.Incompatible)
    val stale = partial.copy(targets = partial.targets.updated(0,partial.targets.head.copy(finish = FieldPoint(9,2))))
    assertEquals(intercept[RuleViolation](StoredWorkout.decode(stale.asJson.noSpaces,catalog,1)).code,ErrorCode.Incompatible)
    assertEquals(f.resume(v).session,Some(view))
  }

  test("fatigue belongs to each participant and mistakes do not affect a partner's gains") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val r = v.runners.find(_.record.runnerId == v.trainee).get.record
    val p = v.runners.find(_.record.characterId == CharacterId(1002)).get.record
    f.db.transaction(c => RunnerTable.save(c,v.careerId,r.copy(energy = 0))).unsafeRunSync()
    val begin = BeginTrainingRequest(v.careerId,0,f.key,ActivityKind.Sprint,"south-straight",
      TrainingMode.Automatic,Vector(p.runnerId))
    val view = f.call[TrainingSessionView]("begintraining",begin.asJson)
    assertEquals(view.risk,94)
    val s = f.db.read(c => TrainingSessionTable.find(c,v.careerId,view.id,CatalogFixture.venues)).unsafeRunSync().get
    val seed = (1L to 200L).find(n =>
      Math.floorMod(scala.util.hashing.MurmurHash3.stringHash(s"$n/1/${v.trainee.value}/fatigue"),100) < 94).get
    f.db.transaction(c => TrainingSessionTable.progress(c,v.careerId,s.copy(seed = seed))).unsafeRunSync()
    val q = CompleteTrainingRequest(v.careerId,view.revision,f.key,view.id,Vector.empty)
    val done = f.call[CompleteTrainingResponse]("completetraining",q.asJson)
    val a = done.result.actions.find(_.runnerId == v.trainee).get
    val b = done.result.actions.find(_.runnerId == p.runnerId).get
    assert(!a.success && b.success)
    assertEquals(a.points,0)
    assertEquals(b.gains.speed,12)
    assertEquals(f.resume(v).runners.find(_.record.runnerId == p.runnerId).get.friendship,10)
    val d = data.activities.find(_.kind == ActivityKind.Sprint).get
    val steps = Vector(0.0,.5,1.0).map(score =>
      TrainingRewards.standard(d,r,data.profiles(r.profileId),.7 + .6 * score).standard.speed)
    assertEquals(steps,Vector(7,10,13))
    assertEquals(TrainingRewards.bonus(Vector.fill(3)(100)),1.5)
  }
