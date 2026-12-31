package services.race

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.sql.SQLException
import scala.util.Using
import services.career.CareerFixture
import services.career.objects.CareerStatus
import services.catalog.objects.CourseId
import services.race.objects.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.race.utils.{RaceTrace,RaceWriter}
import services.system.{DatabaseFault,DatabaseTest,SaveFixture,Schema}
import services.system.api.RuleViolation
import services.system.tables.Database

class ChunkSuite extends DatabaseTest:
  private def bytes(db: Database) = db.read { c =>
    IO.blocking {
      Using.resource(c.createStatement()) { s =>
        Using.resource(s.executeQuery("SELECT inputs FROM race_input_chunks")) { rows =>
          var total = 0
          while rows.next() do total += rows.getString(1).getBytes(UTF_8).length
          total
        }
      }
    }
  }.unsafeRunSync()

  test("an interrupted checkpoint is atomic and a lost reply never appends twice") {
    val db = SaveFixture.restore(fresh())
    Schema.initialize(db).unsafeRunSync()
    val owner = services.account.objects.UserId("local")
    val all = db.read(c => services.career.api.ListCareersMessage(owner).plan(c)).unsafeRunSync()
    val career = all.careers.find(_.status == CareerStatus.Racing).get.careerId
    val id = db.read(c => services.career.api.state.AccessCareerMessage(owner,career).plan(c)).unsafeRunSync().attempt.get
    def read = db.snapshot(c => RaceAttemptTable.find(c,career,id)).map(_.get)
    val old = read.unsafeRunSync()
    assert(db.transaction(c => RaceAttemptTable.claim(c,career,id,"writer")).unsafeRunSync())
    val initial = bytes(db)
    assert(initial > 0)
    assertEquals(bytes(db),initial)
    val next = old.copy(tick = old.tick + 5)
    val append = db.transaction(c => RaceAttemptTable.checkpoint(c,old,next.tick,old.inputs,"writer"))
    DatabaseFault.during(db,"race_input_chunks","INSERT","NEW.from_tick > 0") {
      assert(append.attempt.unsafeRunSync().isLeft)
    }
    assertEquals(read.unsafeRunSync(),old)
    assertEquals(bytes(db),initial)
    val lost = append *> IO.raiseError[Unit](new SQLException("reply lost"))
    RaceWriter.commit(lost,read,old,next).unsafeRunSync()
    assert(!append.unsafeRunSync())
    assertEquals(read.unsafeRunSync(),next)
    assertEquals(bytes(db),initial + 2)
    val header: RaceAttemptHeader = db.read(c => RaceAttemptTable.header(c,career,id)).unsafeRunSync().get
    assertEquals(header.tick.value,next.tick)
    assertEquals(header.lastSequence,next.inputs.lastOption.fold(-1)(_.input.sequence))
  }

  test("only new controls are serialized, including the final tick, with explicit empty intervals") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val id = f.enter(v,CourseId(10301)).attemptId
    val db = f.db
    def read = db.read(c => RaceAttemptTable.find(c,v.careerId,id)).unsafeRunSync().get
    val initial = read
    assert(db.transaction(c => RaceAttemptTable.claim(c,v.careerId,id,"writer")).unsafeRunSync())
    val all = Vector.tabulate(800)(i => AppliedInput(i,RaceInput(i,.5,0,.2)))
    var expected = 0
    var inlineBytes = 0
    var prior = initial
    for end <- 8 to 800 by 8 do
      val current = initial.copy(tick = end,inputs = all.take(end))
      val saved = db.transaction(c => RaceAttemptTable.checkpoint(c,prior,end,current.inputs,"writer")).unsafeRunSync()
      assert(saved)
      expected += all.slice(end - 8,end).asJson.noSpaces.getBytes(UTF_8).length
      inlineBytes += current.asJson.noSpaces.getBytes(UTF_8).length
      prior = current
    assertEquals(bytes(db),expected)
    assertEquals(read,prior)
    assert(expected < inlineBytes / 30)
    println(s"800 identical controls in 100 checkpoints, JSON bytes $inlineBytes inline, $expected appended")
    def corrupt(log: Vector[AppliedInput]) =
      val attempt = db.transaction(c => RaceAttemptTable.checkpoint(c,prior,801,log,"writer"))
      intercept[RuleViolation](attempt.unsafeRunSync())
    corrupt(all.tail)
    corrupt(all :+ all.last.copy(tick = 800))
    corrupt(all :+ AppliedInput(801,RaceInput(800,0,0,0)))
    assertEquals(read,prior)
    def sql(text: String) = db.transaction(c => DatabaseFault.execute(c,text)).unsafeRunSync()
    sql("UPDATE race_input_chunks SET until_tick = 9 WHERE from_tick = 0")
    intercept[RuleViolation](read)
    sql("UPDATE race_input_chunks SET until_tick = 8 WHERE from_tick = 0")
    sql("DELETE FROM race_input_chunks WHERE from_tick = 8")
    intercept[RuleViolation](read)
    assertEquals(db.read(c => RaceAttemptTable.header(c,v.careerId,id)).unsafeRunSync().get.tick.value,800)
  }

  test("slow legal pace and outer rail on the longest course stay inside the live and replay limit") {
    val layout = FieldFixture.data.courses.values.maxBy(_.length)
    assertEquals(layout.length,3600)
    for seed <- 1L to 4L do
      val race = FieldFixture.engine(layout.courseId.value,seed = seed)
      val inputs = Vector(AppliedInput(0,RaceInput(0,-1,1,0)))
      val slow = race.replay(inputs)
      assert(slow.tick < RaceTrace.MaxTicks && slow.field.forall(_.finish.isDefined))
      assertEquals(race.replay(inputs,slow.tick),slow)
      intercept[RuleViolation](race.replay(inputs,RaceTrace.MaxTicks + 1))
  }
