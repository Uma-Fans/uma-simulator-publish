package services.account

import cats.effect.unsafe.implicits.global
import io.circe.Json
import io.circe.syntax.*
import services.account.objects.{Session,SessionHandle}
import services.account.tables.SessionTable.SessionTable
import services.account.utils.Credentials
import services.career.CareerFixture
import services.career.objects.RequestId
import services.career.objects.apiTypes.CareerCommand
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

class SessionSuite extends services.system.DatabaseTest:
  test("a valid-looking expired token cannot read a career or start a staged action") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val token = Credentials.token()
    val expired = Session(f.user, System.currentTimeMillis() - 1,SessionHandle(Credentials.hash(token)))
    f.db.transaction(c => SessionTable.issue(c,expired)).unsafeRunSync()
    val body = CareerCommand(v.careerId, v.revision, f.key)
    for (name, request) <- Vector("listcareers" -> Json.obj(), "rest" -> body.asJson) do
      val denied = intercept[RuleViolation](f.router.handle(name, token, request).unsafeRunSync())
      assertEquals(denied.code, ErrorCode.Unauthorized)
    val bad = body.copy(requestId = RequestId("bad!"))
    val denied = intercept[RuleViolation](f.router.handle("rest", f.token, bad.asJson).unsafeRunSync())
    assertEquals(denied.code, ErrorCode.BadRequest)
    assertEquals(f.resume(v), v)
  }
