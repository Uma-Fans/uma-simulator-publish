package services.system

import cats.effect.unsafe.implicits.global
import io.circe.Json
import io.circe.syntax.*
import services.account.objects.UserId
import services.career.CareerFixture
import services.career.api.{ListCareersMessage,ResumeCareerMessage}
import services.career.objects.CareerStatus
import services.career.objects.apiTypes.{CareerCommand,CareerRequest}
import services.career.tables.CareerTable.CareerTable
import services.career.tables.CommandReceiptTable.CommandReceiptTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.tables.Database
import services.system.tables.SchemaHistoryTable.SchemaHistoryTable

class AuditSuite extends DatabaseTest:
  private def change(db: Database, sql: String) =
    db.transaction(c => DatabaseFault.execute(c,sql)).unsafeRunSync()

  private def incompatible(action: => Any): Unit =
    val error = intercept[RuleViolation](action)
    assertEquals(error.code,ErrorCode.Incompatible)
    assert(error.detail.contains("backup"),error.detail)

  test("audit checks schema 6 without promotion and schema 7 without expiring a session") {
    val db = SaveFixture.restore(fresh())
    def history = db.snapshot(SchemaHistoryTable.applied).unsafeRunSync()
    val before = history
    assertEquals(Schema.audit(db).unsafeRunSync(),(4L,3L))
    assertEquals(history,before)
    val f = CareerFixture(db)
    assertEquals(history.init,before)
    assertEquals(Schema.audit(db).unsafeRunSync(),(4L,3L))
    f.router.handle("listcareers",f.token,Json.obj()).unsafeRunSync()
    assertEquals(history.init,before)
  }

  test("missing rival book isolates one career, including a direct rest command on a fresh connection") {
    val f = CareerFixture(fresh())
    val broken = f.start()
    val healthy = f.start()
    val npc = broken.runners.find(_.record.runnerId != broken.trainee).get.record.runnerId
    change(f.db,s"DELETE FROM skill_books WHERE career_id='${broken.careerId.value}' AND runner_id=${npc.value}")
    Schema.initialize(f.db).unsafeRunSync()
    assert(Schema.ready(f.db).unsafeRunSync())
    val token = if f.db.local then DatabaseFixture.login(f.router,true,"local") else f.token
    def call(name: String, body: Json) = f.router.handle(name,token,body).unsafeRunSync()
    val command = CareerCommand(broken.careerId,broken.revision,f.key)
    incompatible(call("rest",command.asJson))
    incompatible(call("resumecareer",CareerRequest(broken.careerId).asJson))
    assertEquals(f.db.snapshot(c => CommandReceiptTable.find(c,f.user,command.requestId)).unsafeRunSync(),None)
    assertEquals(f.db.snapshot(c => CareerTable.findOwned(c,f.user,broken.careerId)).unsafeRunSync().get.revision,0)
    assertEquals(call("resumecareer",CareerRequest(healthy.careerId).asJson),healthy.asJson)
    call("rest",CareerCommand(healthy.careerId,healthy.revision,f.key).asJson)
    intercept[Schema.Incompatible](Schema.audit(f.db).unsafeRunSync())
    incompatible(call("rest",command.asJson))
  }

  test("an unreadable status reports a list error for its owner only, without hiding the save") {
    val db = fresh()
    val bad = CareerFixture(db,hostedAccount = true)
    val slot = bad.start()
    val good = CareerFixture(db,hostedAccount = true)
    val other = good.start()
    change(db,s"UPDATE careers SET career_status='unknown' WHERE id='${slot.careerId.value}'")
    Schema.initialize(db).unsafeRunSync()
    def list(owner: UserId) = db.snapshot(c => ListCareersMessage(owner).plan(c)).unsafeRunSync().careers
    incompatible(list(bad.user))
    assertEquals(list(good.user).map(_.careerId),Vector(other.careerId))
    intercept[Schema.Incompatible](Schema.audit(db).unsafeRunSync())
    change(db,s"UPDATE careers SET career_status='Exploring' WHERE id='${slot.careerId.value}'")
    assertEquals(list(bad.user).map(_.careerId),Vector(slot.careerId))
  }

  test("profile, participant and stage mismatches block commands even without resume") {
    val f = CareerFixture(fresh())
    for sql <- List(
        "UPDATE careers SET trainee_profile = 100201 WHERE id = ",
        "UPDATE runners SET state = '{}' WHERE career_id = ",
        "UPDATE skill_books SET state_format = 2 WHERE career_id = ",
        "UPDATE careers SET state = replace(state,'Exploring','Training'), career_status = 'Training' WHERE id = "
      ) do
      val v = f.start()
      change(f.db,sql + s"'${v.careerId.value}'")
      incompatible(f.rest(v))
      incompatible(f.resume(v))
  }

  test("missing active sessions and races stay isolated after promotion") {
    val db = SaveFixture.restore(fresh())
    Schema.initialize(db).unsafeRunSync()
    val owner = UserId("local")
    val slots = db.snapshot(c => ListCareersMessage(owner).plan(c)).unsafeRunSync().careers
    def resume(status: CareerStatus) =
      val id = slots.find(_.status == status).get.careerId
      db.snapshot(c => ResumeCareerMessage(owner,CareerRequest(id)).plan(c)).unsafeRunSync()
    change(db,"DELETE FROM training_sessions")
    change(db,"DELETE FROM race_attempts WHERE status='Pending'")
    Schema.initialize(db).unsafeRunSync()
    incompatible(resume(CareerStatus.Training))
    incompatible(resume(CareerStatus.Racing))
    assertEquals(resume(CareerStatus.Exploring).runners.size,37)
    intercept[Schema.Incompatible](Schema.audit(db).unsafeRunSync())
  }

  test("global prerequisites still fail closed and the audit never creates an empty store") {
    val db = fresh()
    intercept[Schema.Incompatible](Schema.audit(db).unsafeRunSync())
    assert(db.snapshot(SchemaHistoryTable.fresh).unsafeRunSync())
    Schema.initialize(db).unsafeRunSync()
    for sql <- List("UPDATE catalog_archive SET format=9","UPDATE catalog_archive SET format=1, source='{}'",
        "DELETE FROM catalog_archive") do
      change(db,sql)
      intercept[Schema.Incompatible](Schema.initialize(db).unsafeRunSync())
      intercept[Schema.Incompatible](Schema.audit(db).unsafeRunSync())
  }

  test("schema 7 uses identical prepared SQL with no careers and with receipts, workouts and race history") {
    def statements(db: Database) =
      Schema.initialize(db).unsafeRunSync()
      DatabaseFault.statements(db)(c => Schema.initializeInTransaction(c,db.local))
    val empty = statements(fresh())
    val populated = statements(SaveFixture.restore(fresh()))
    assertEquals(populated,empty)
    val inventory = "(?i)FROM (careers|runners|skill_books|training_sessions|race_attempts|race_input_chunks|command_receipts)".r
    assert(!populated.exists(q => inventory.findFirstIn(q).isDefined))
  }

  test("audit crosses both 128-key page boundaries and checks the final record") {
    val f = CareerFixture(fresh())
    val ids = Vector.fill(129) {
      val view = f.start()
      f.enter(view,view.goals.head.courseId)
      view.careerId.value
    }
    assertEquals(Schema.audit(f.db).unsafeRunSync(),(129L,129L))
    change(f.db,s"UPDATE race_attempts SET last_sequence=9 WHERE career_id='${ids.max}'")
    Schema.initialize(f.db).unsafeRunSync()
    intercept[Schema.Incompatible](Schema.audit(f.db).unsafeRunSync())
  }
