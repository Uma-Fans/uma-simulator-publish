package services.race

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import fs2.Stream
import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.nio.file.Files
import java.util.zip.GZIPInputStream
import scala.concurrent.duration.*
import scala.util.Using
import services.account.SessionFixture
import services.account.objects.UserId
import services.career.api.{ListCareersMessage,ResumeCareerMessage}
import services.career.objects.CareerStatus
import services.career.objects.apiTypes.CareerRequest
import services.race.objects.AttemptStatus
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.race.utils.LiveRace
import services.system.{DatabaseTest,SaveFixture,Schema}

class SavedTurnSuite extends DatabaseTest:
  test("manual takeover of an old live save holds its exact position before the first input") {
    val db = SaveFixture.restore(fresh())
    Schema.initialize(db).unsafeRunSync()
    val session = db.transaction(c => SessionFixture.issue(c,UserId("local"))).unsafeRunSync()
    val all = db.snapshot(c => ListCareersMessage(session.userId).plan(c)).unsafeRunSync()
    val id = all.careers.find(_.status == CareerStatus.Racing).get.careerId
    val view = db.snapshot(ResumeCareerMessage(session.userId,CareerRequest(id)).plan).unsafeRunSync()
    val a = view.race.get
    def frames = LiveRace(db,session,id,a.attemptId,a.pathVersion,false,2.millis,manualInput = true)
      .run(Stream.never[IO]).take(6).compile.toVector.unsafeRunSync()
    val first = frames
    assertEquals(first.head.tick,242)
    val athlete = first.head.field.find(_.runnerId == a.controlled).get
    assert(athlete.speed > 0 && athlete.finishTime.isEmpty)
    for snapshot <- first.tail ++ frames do
      val still = snapshot.field.find(_.runnerId == a.controlled).get
      assertEquals(still.metres,athlete.metres)
      assertEquals(still.lane,athlete.lane)
      assertEquals(still.speed,0.0)
    val saved = db.snapshot(c => RaceAttemptTable.find(c,id,a.attemptId)).unsafeRunSync().get
    assertEquals(saved.inputs.filter(_.startManual.contains(true)).map(_.tick),Vector(242))
  }

  test("finish an original pending race and match the entire original next turn and replay") {
    val db = SaveFixture.restore(fresh())
    Schema.initialize(db).unsafeRunSync()
    val session = db.transaction(c => SessionFixture.issue(c,UserId("local"))).unsafeRunSync()
    val all = db.snapshot(c => ListCareersMessage(session.userId).plan(c)).unsafeRunSync()
    val item = all.careers.find(_.status == CareerStatus.Racing).get
    val read = ResumeCareerMessage(session.userId,CareerRequest(item.careerId))
    val view = db.snapshot(c => read.plan(c)).unsafeRunSync()
    val a = view.race.get
    def stream(replay: Boolean) = LiveRace(db,session,item.careerId,a.attemptId,a.pathVersion,replay,300.micros)
      .run(Stream.never[IO])
    val snapshots = stream(false).compile.toVector.unsafeRunSync()
    assertEquals(snapshots.head.tick,242)
    assertEquals(snapshots.head.accepted,3)
    assertEquals(stream(true).compile.lastOrError.unsafeRunSync(),snapshots.last)
    val after = db.snapshot(c => read.plan(c)).unsafeRunSync()
    val path = SaveFixture.root.resolve("next-turn.json.gz")
    val reference = Using.resource(new GZIPInputStream(Files.newInputStream(path)))(in => String(in.readAllBytes(),UTF_8))
    assertEquals(after.asJson.noSpacesSortKeys,reference)
  }

  test("a superseded attempt still replays and a saved terminal tick settles exactly once") {
    val db = SaveFixture.restore(fresh(),"finish")
    Schema.initialize(db).unsafeRunSync()
    val session = db.transaction(c => SessionFixture.issue(c,UserId("local"))).unsafeRunSync()
    val keys = db.snapshot(c => RaceAttemptTable.inventory(c,None)).unsafeRunSync()
    val before = keys.map((id,event) => db.snapshot(c => RaceAttemptTable.find(c,id,event)).unsafeRunSync().get)
    val old = before.find(_.status == AttemptStatus.Superseded).get
    val terminal = before.find(a => a.status == AttemptStatus.Pending && a.tick > 0).get
    def run(a: services.race.objects.RaceAttempt, replay: Boolean) =
      LiveRace(db,session,a.careerId,a.setup.attemptId,a.setup.pathVersion,replay,300.micros)
        .run(Stream.never[IO]).compile.toVector.unsafeRunSync()
    val replayed = run(old,true)
    assert(replayed.last.finished)
    assertEquals(replayed.last.tick,old.tick)
    assertEquals(db.snapshot(c => RaceAttemptTable.find(c,old.careerId,old.setup.attemptId)).unsafeRunSync(),Some(old))
    val read = ResumeCareerMessage(session.userId,CareerRequest(terminal.careerId))
    val start = db.snapshot(read.plan).unsafeRunSync()
    val frames = run(terminal,false)
    assertEquals(frames.size,1)
    assert(frames.head.finished && frames.head.tick == terminal.tick)
    val end = db.snapshot(read.plan).unsafeRunSync()
    assertEquals(end.turn,start.turn+1)
    Schema.initialize(db).unsafeRunSync()
    assertEquals(db.snapshot(read.plan).unsafeRunSync(),end)
  }
