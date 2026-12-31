package services.career

import cats.effect.unsafe.implicits.global
import io.circe.syntax.*
import services.career.api.{ListCareersMessage,LoadCareerMessage}
import services.career.api.turn.ResolveTurnMessage
import services.career.objects.apiTypes.CareerCommand
import services.catalog.objects.ActivityKind
import services.npc.objects.apiTypes.{InvitationDecision,InvitationRequest}
import services.race.objects.{AttemptId,Finish,RaceResult}
import services.system.{DatabaseFault,DatabaseTest}
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.training.api.BeginTrainingMessage
import services.training.objects.TrainingMode
import services.training.objects.apiTypes.BeginTrainingRequest

class QuerySuite extends DatabaseTest:
  test("invalid race assignments fail before any settlement reads or writes") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val snapshot = f.db.read(c => LoadCareerMessage(f.user,v.careerId).plan(c)).unsafeRunSync()
    val course = snapshot.data.courses.keys.head
    val runner = Finish(snapshot.career.plans.head.runnerId,120,Vector.empty)
    val trainee = runner.copy(runnerId = v.trainee)
    for order <- List(Vector.empty,Vector(runner,runner),Vector(runner,trainee)) do
      val event = RaceResult(AttemptId("unexpected"),course,order,1800)
      val statements = DatabaseFault.statements(f.db) { connection =>
        ResolveTurnMessage(snapshot,Vector(event)).plan(connection).attempt.map {
          case Left(RuleViolation(ErrorCode.Incompatible,_)) => ()
          case result => fail(s"Expected incompatible race assignments, got $result")
        }
      }
      assertEquals(statements,Vector.empty)
  }

  test("listing 100 saves uses the same single query and training reads once for zero to three invites") {
    val f = CareerFixture(fresh())
    val v = f.start()
    def listing(n: Int) = DatabaseFault.statements(f.db) { c =>
      ListCareersMessage(f.user).plan(c).map(xs => assertEquals(xs.careers.size,n))
    }
    val one = listing(1)
    assertEquals(one.size,1)
    assert(!one.head.contains("state "))
    val group = v.runners.filterNot(_.record.runnerId == v.trainee).iterator.map(_.record.runnerId)
      .filter { id =>
        val q = InvitationRequest(v.careerId,id,ActivityKind.Sprint,"south-straight")
        f.call[InvitationDecision]("previewinvitation",q.asJson).accepted
      }.take(3).toVector
    assertEquals(group.size,3)
    for n <- 0 to 3 do
      val q = BeginTrainingRequest(v.careerId,0,f.key,ActivityKind.Sprint,"south-straight",TrainingMode.Automatic,group.take(n))
      val sql = DatabaseFault.statements(f.db)(c => BeginTrainingMessage(f.user,q).plan(c).void)
      assertEquals(sql.count(_.contains("FROM runners WHERE career_id = ? ORDER BY")),1)
      assertEquals(sql.count(_.contains("FROM friendships")),1)
      assertEquals(sql.count(_.contains("FROM skill_books")),1)
      assertEquals(sql.count(_.contains("FROM training_sessions")),0)
    for _ <- 2 to 100 do f.start()
    assertEquals(listing(100),one)
  }

  test("a participant write failure rolls back the whole turn and its receipt") {
    val f = CareerFixture(fresh())
    val before = f.start()
    val q = CareerCommand(before.careerId,0,f.key)
    val command = f.router.handle("rest",f.token,q.asJson)
    DatabaseFault.during(f.db,"runners","UPDATE OF state","NEW.runner_id > 1") {
      assert(command.attempt.unsafeRunSync().isLeft)
    }
    assertEquals(f.resume(before),before)
    val paid = command.unsafeRunSync()
    assertEquals(command.unsafeRunSync(),paid)
    assertEquals(f.resume(before).turn,2)
  }
