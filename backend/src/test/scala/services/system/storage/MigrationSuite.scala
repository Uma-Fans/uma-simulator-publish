package services.system

import cats.effect.{Deferred, IO}
import cats.effect.unsafe.implicits.global
import cats.syntax.all.*
import java.sql.Connection
import scala.concurrent.duration.*
import services.account.objects.{Account,UserId}
import services.account.tables.AccountTable.AccountTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.tables.SchemaHistoryTable.SchemaHistoryTable

class MigrationSuite extends DatabaseTest:
  test("two initializers serialize and a restart preserves every recorded checksum") {
    val db = fresh()
    (Schema.initialize(db),Schema.initialize(db)).parTupled.unsafeRunSync()
    val before = db.read(SchemaHistoryTable.applied).unsafeRunSync()
    assertEquals(before,Vector(7 -> "39ad73bfaddfe4b0320f84b89671e925f1837243b5f225fe41b2c4c40705581e"))
    Schema.initialize(db).unsafeRunSync()
    assertEquals(db.read(SchemaHistoryTable.applied).unsafeRunSync(),before)
    assert(Schema.ready(db).unsafeRunSync())
  }

  test("a missing receipt cutoff cannot be reset on startup or read as a valid release") {
    val db = fresh()
    Schema.initialize(db).unsafeRunSync()
    db.transaction(c => DatabaseFault.execute(c,"DELETE FROM receipt_cutoff")).unsafeRunSync()
    assert(!Schema.ready(db).handleError(_ => false).unsafeRunSync())
    assert(Schema.initialize(db).attempt.unsafeRunSync().isLeft)
    assert(!Schema.ready(db).handleError(_ => false).unsafeRunSync())
  }

  test("unknown layouts, edited history and newer releases are rejected without repairing them") {
    val db = fresh()
    def sql(s: String) = db.transaction(c => DatabaseFault.execute(c,s)).unsafeRunSync()
    sql("CREATE VIEW unknown_view AS SELECT 1 AS n")
    intercept[Schema.Incompatible](Schema.initialize(db).unsafeRunSync())
    assert(db.read(SchemaHistoryTable.applied).attempt.unsafeRunSync().isLeft)
    sql("DROP VIEW unknown_view")
    sql("CREATE TABLE partial_release (id INTEGER PRIMARY KEY)")
    assert(Schema.initialize(db).attempt.unsafeRunSync().isLeft)
    assert(db.read(SchemaHistoryTable.applied).attempt.unsafeRunSync().isLeft)
    sql("DROP TABLE partial_release")
    Schema.initialize(db).unsafeRunSync()
    sql("INSERT INTO schema_history VALUES(999,'future')")
    assert(!Schema.ready(db).unsafeRunSync())
    assert(Schema.initialize(db).attempt.unsafeRunSync().isLeft)
    sql("DELETE FROM schema_history WHERE version=999")
    sql("DROP INDEX one_pending_race")
    assert(Schema.initialize(db).attempt.unsafeRunSync().isLeft)
    sql("UPDATE schema_history SET checksum='changed' WHERE version=7")
    assert(!Schema.ready(db).unsafeRunSync())
    assert(Schema.initialize(db).attempt.unsafeRunSync().isLeft)
  }

  test("reporting objects and a physical column gap do not invalidate an owned layout") {
    val db = fresh()
    Schema.initialize(db).unsafeRunSync()
    def sql(s: String) = db.transaction(c => DatabaseFault.execute(c,s)).unsafeRunSync()
    sql("CREATE TABLE reports (label TEXT PRIMARY KEY)")
    sql("CREATE INDEX reporting ON careers(revision)")
    if !db.local then
      sql("ALTER TABLE race_attempts DROP COLUMN result_json")
      sql("ALTER TABLE race_attempts ADD COLUMN result_json TEXT")
    Schema.initialize(db).unsafeRunSync()
    sql("CREATE UNIQUE INDEX surprising ON careers(revision)")
    assert(Schema.initialize(db).attempt.unsafeRunSync().isLeft)
    sql("DROP INDEX surprising")
    sql("DROP INDEX receipt_expiry")
    sql("CREATE INDEX receipt_expiry ON command_receipts(issue_day,owner_id,request_id) WHERE issue_day IS NULL")
    assert(Schema.initialize(db).attempt.unsafeRunSync().isLeft)
  }

  test("dropping an owned constraint blocks startup") {
    val db = fresh()
    Schema.initialize(db).unsafeRunSync()
    def sql(s: String) = db.transaction(c => DatabaseFault.execute(c,s)).unsafeRunSync()
    if db.local then
      sql("DROP TABLE receipt_cutoff")
      sql("CREATE TABLE receipt_cutoff (singleton INTEGER PRIMARY KEY, first_open_day INTEGER NOT NULL)")
      sql("INSERT INTO receipt_cutoff VALUES(1,0)")
    else
      sql("ALTER TABLE receipt_cutoff DROP CONSTRAINT receipt_cutoff_first_open_day_check")
    assert(Schema.initialize(db).attempt.unsafeRunSync().isLeft)
  }

  test("a damaged schema 6 career cannot advance and the original history is retained") {
    val db = SaveFixture.restore(fresh())
    def change(delta: Int) = db.transaction(c => DatabaseFault.execute(c,
      s"UPDATE careers SET revision = revision + $delta")).unsafeRunSync()
    val original = db.read(SchemaHistoryTable.applied).unsafeRunSync()
    assertEquals(original,Schema.inherited(db.local))
    change(1)
    intercept[Schema.Incompatible](Schema.initialize(db).unsafeRunSync())
    assertEquals(db.read(SchemaHistoryTable.applied).unsafeRunSync(),original)
    change(-1)
    Schema.initialize(db).unsafeRunSync()
    val after = db.read(SchemaHistoryTable.applied).unsafeRunSync()
    assertEquals(after.init,original)
    assertEquals(after.last._1,7)
    assert(Schema.ready(db).unsafeRunSync())
  }

  test("no baseline marker on unsupported records, missing inputs or modified history") {
    for sql <- List(
      "UPDATE race_attempts SET state_format=1 WHERE status='Finished'",
      "UPDATE race_attempts SET result_format=2",
      "DELETE FROM race_input_chunks",
      "UPDATE race_input_chunks SET format=2",
      "UPDATE command_receipts SET format=2",
      "UPDATE catalog_archive SET format=2",
      "UPDATE skill_books SET state_format=2",
      "UPDATE runners SET state_format=2",
      "UPDATE careers SET state_format=2",
      "UPDATE training_sessions SET state='{}'",
      "DELETE FROM training_sessions",
      "DELETE FROM schema_history WHERE version=3"
    ) do
      val copy = SaveFixture.restore(fresh(1))
      copy.transaction(c => DatabaseFault.execute(c,sql)).unsafeRunSync()
      val prior = copy.read(SchemaHistoryTable.applied).unsafeRunSync()
      intercept[Schema.Incompatible](Schema.initialize(copy).unsafeRunSync())
      assertEquals(copy.read(SchemaHistoryTable.applied).unsafeRunSync(),prior,sql)
      assert(!Schema.ready(copy).unsafeRunSync(),sql)
  }

  test("a newer input format in a promoted save is caught by the audit without blocking global startup") {
    val db = SaveFixture.restore(fresh())
    Schema.initialize(db).unsafeRunSync()
    val history = db.read(SchemaHistoryTable.applied).unsafeRunSync()
    db.transaction(c => DatabaseFault.execute(c,"UPDATE race_input_chunks SET format=9")).unsafeRunSync()
    Schema.initialize(db).unsafeRunSync()
    intercept[Schema.Incompatible](Schema.audit(db).unsafeRunSync())
    assertEquals(db.read(SchemaHistoryTable.applied).unsafeRunSync(),history)
  }

  test("snapshot is read-only, cancellation rolls back and a reused connection can write") {
    val db = fresh(1)
    Schema.initialize(db).unsafeRunSync()
    val user = Account(UserId("writer"),"writer","unused","unused")
    val program = for
      failed <- db.snapshot(c => AccountTable.insert(c,user)).attempt
      _ <- IO(assert(failed.isLeft))
      ready <- Deferred[IO,Unit]
      fiber <- db.transaction(c => AccountTable.insert(c,user) *> ready.complete(()) *> IO.never[Unit]).start
      _ <- ready.get.timeout(3.seconds)
      _ <- fiber.cancel
      found <- db.read(c => AccountTable.findByName(c,user.name))
      _ <- IO(assertEquals(found,None))
      ok <- db.transaction { c =>
        IO {
          assert(!c.isReadOnly)
          if !db.local then assertEquals(c.getTransactionIsolation,Connection.TRANSACTION_READ_COMMITTED)
        } *> AccountTable.insert(c,user)
      }
    yield assert(ok)
    program.unsafeRunSync()
    assert(db.metrics("rollbacks") >= 2)
  }

  test("exhausted hosted pool returns Busy, releases permits and recovers after a dropped connection") {
    val db = fresh(1)
    Schema.initialize(db).unsafeRunSync()
    if !db.local then
      val program = for
        ready <- Deferred[IO,Unit]
        fiber <- db.snapshot(_ => ready.complete(()) *> IO.never[Unit]).start
        _ <- ready.get
        calls <- List.fill(6)(Schema.ready(db).attempt).parSequence
        _ <- fiber.cancel
        _ <- IO(assert(calls.forall(_.left.toOption.exists {
          case RuleViolation(ErrorCode.Busy,_) => true
          case _ => false
        })))
        _ <- db.snapshot(c => IO.blocking(c.close())).attempt
        ok <- Schema.ready(db)
      yield assert(ok)
      program.timeout(7.seconds).unsafeRunSync()
      assert(db.metrics("timeouts") >= 6)
      assertEquals(db.metrics("active"),0L)
  }

  test("an unusable connection or a failed rollback cannot replace the original failure") {
    val db = fresh(1)
    Schema.initialize(db).unsafeRunSync()
    val primary = new IllegalStateException("application step failed")
    val normal = db.transaction(_ => IO.raiseError[Unit](primary)).attempt.unsafeRunSync()
    assertEquals(normal,Left(primary))
    assertEquals(db.metrics("rollbacks"),1L)
    assertEquals(db.metrics("skippedRollbacks"),0L)
    val problem = db.transaction { c =>
      val break = if db.local then DatabaseFault.execute(c,"ROLLBACK") else IO.blocking(c.close())
      break *> IO.raiseError[Unit](primary)
    }.attempt.unsafeRunSync()
    assertEquals(problem,Left(primary))
    if db.local then assert(db.metrics("cleanupFailures") > 0)
    assertEquals(db.metrics("rollbacks"),if db.local then 2L else 1L)
    assertEquals(db.metrics("skippedRollbacks"),if db.local then 0L else 1L)
    val lost = db.transaction(c => IO.blocking(c.close())).attempt.unsafeRunSync()
    assert(lost.isLeft)
    assertEquals(db.metrics("uncertainCommits"),1L)
    assertEquals(db.metrics("rollbacks"),if db.local then 2L else 1L)
    assertEquals(db.metrics("skippedRollbacks"),if db.local then 1L else 2L)
    assert(Schema.ready(db).unsafeRunSync())
  }
