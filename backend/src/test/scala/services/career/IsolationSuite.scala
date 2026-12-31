package services.career

import cats.effect.unsafe.implicits.global
import cats.syntax.all.*
import io.circe.Json
import io.circe.syntax.*
import services.career.objects.TurnResult
import services.career.objects.apiTypes.CareerCommand
import services.career.tables.CareerTable.CareerTable
import services.career.tables.RunnerTable.RunnerTable
import services.skills.tables.SkillBookTable.SkillBookTable
import services.system.DatabaseFixture
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

class IsolationSuite extends services.system.DatabaseTest:
  test("even identical save, runner and request IDs stay separate across deployments") {
    val local = CareerFixture(DatabaseFixture.localFile())
    val other = CareerFixture(fresh())
    val v = local.start()
    val home = local.db.read(c => CareerTable.findOwned(c, local.user, v.careerId)).unsafeRunSync().get
    // Deliberately collide the IDs. Only the other server starts with zero trainee energy.
    other.db.transaction { c =>
      CareerTable.create(c, home.copy(owner = other.user),v.runners.find(_.record.runnerId == v.trainee).get.record.profileId) *>
        v.runners.traverse_ { r =>
          val person = if r.record.runnerId == v.trainee then r.record.copy(energy = 0) else r.record
          RunnerTable.insertAll(c,home.id,Vector(person)) *> SkillBookTable.save(c, home.id, person.runnerId, r.skills)
        }
    }.unsafeRunSync()
    for (a, b) <- Vector(local -> other, other -> local) do
      val denied = intercept[RuleViolation](a.router.handle("listcareers", b.token, Json.obj()).unsafeRunSync())
      assertEquals(denied.code, ErrorCode.Unauthorized)
    val command = CareerCommand(home.id, v.revision, local.key).asJson
    other.call[TurnResult]("rest", command)
    assertEquals(local.resume(v), v)
    local.call[TurnResult]("rest", command)
    val saved = Vector(local, other).map(_.resume(v))
    assertEquals(saved.map(_.turn), Vector(2, 2))
    assertEquals(saved.map(_.runners.find(_.record.runnerId == v.trainee).get.record.energy), Vector(100, 50))
  }
