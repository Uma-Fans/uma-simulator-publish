package services.system

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import io.circe.Json
import java.nio.file.Files
import services.account.objects.{Account, UserId}
import services.account.objects.apiTypes.SignInRequest
import services.account.tables.AccountTable.AccountTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.routes.APIMessageRouter
import services.system.tables.Database
import io.circe.syntax.*

object DatabaseFixture:
  def localFile(): Database =
    val path = Files.createTempFile("tracen-test", ".db")
    path.toFile.deleteOnExit()
    Database.sqlite(path)

  def router(db: Database): APIMessageRouter = services.system.routes.PublicApi.router(db,Option.when(db.local)("test-only-launch-key")).unsafeRunSync()

  def login(router: APIMessageRouter, local: Boolean, name: String): String =
    val secret = if local then "test-only-launch-key" else "hosted-test-only"
    val result = router.handle("signin", "", SignInRequest(name,secret,true).asJson).unsafeRunSync()
    result.hcursor.get[String]("token").fold(throw _, identity)

class DatabaseSuite extends services.system.DatabaseTest:
  test("schema starts twice, rollback is atomic and identity is resolved independently of the body") {
    val db = fresh()
    Schema.initialize(db).unsafeRunSync()
    val router = DatabaseFixture.router(db)
    Schema.initialize(db).unsafeRunSync()
    val change = Account(UserId("rollback"), "discard", "unused", "unused")
    val rollback = db.transaction(c => AccountTable.insert(c, change) *> IO.raiseError[Unit](new Exception("stop")))
    assert(rollback.attempt.unsafeRunSync().isLeft)
    assertEquals(db.read(c => AccountTable.findByName(c, change.name)).unsafeRunSync(), None)
    val token = DatabaseFixture.login(router, db.local, "database_test")
    assertEquals(token.length, 64)
    val wrong = SignInRequest("database_test", "wrong-password", false).asJson
    val failure = intercept[RuleViolation](router.handle("signin", "", wrong).unsafeRunSync())
    assertEquals(failure.code, ErrorCode.Unauthorized)
    val injected = Json.obj("userId" -> "victim".asJson)
    assertEquals(intercept[RuleViolation](router.handle("listprofiles", token, injected).unsafeRunSync()).code,
      ErrorCode.BadRequest)
    assertEquals(intercept[RuleViolation](router.handle("resolvesession", token, Json.obj()).unsafeRunSync()).code,
      ErrorCode.NotFound)
  }
