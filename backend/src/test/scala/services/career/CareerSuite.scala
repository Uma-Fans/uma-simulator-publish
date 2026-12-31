package services.career

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import cats.syntax.all.*
import io.circe.Json
import io.circe.syntax.*
import services.catalog.CatalogFixture
import services.catalog.objects.*
import services.career.objects.*
import services.career.objects.apiTypes.*
import services.career.tables.RunnerTable.RunnerTable
import services.npc.objects.apiTypes.*
import services.skills.objects.apiTypes.*
import services.skills.tables.SkillBookTable.SkillBookTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.training.api.CompleteTrainingMessage
import services.training.objects.*
import services.training.objects.apiTypes.*
import services.training.tables.FriendshipTable.FriendshipTable

class CareerSuite extends services.system.DatabaseTest:
  private val data = CatalogFixture.current
  private def trainee(v: CareerView) = v.runners.find(_.record.runnerId == v.trainee).get

  test("all 39 choices create independent 37-runner saves with stable NPC profiles and plans") {
    val f = CareerFixture(fresh())
    val all = data.profiles.values.toVector.map { p =>
      val v = f.start(p.profileId.value)
      assertEquals(v.runners.size,37)
      assertEquals(v.runners.map(_.record.characterId).distinct.size,37)
      assertEquals(v.runners.count(_.plan.isDefined),36)
      assertEquals(trainee(v).record.profileId,p.profileId)
      assertEquals(trainee(v).record.aptitudes,p.aptitudes)
      assertEquals(trainee(v).record.stats,p.stats)
      assertEquals(v.goals.last.stage,Stage.Final)
      assertEquals(v.goals.last.top,1)
      assertEquals(v.goals.length,5)
      assertEquals(f.resume(v),v)
      v
    }
    assertEquals(all.map(_.careerId).distinct.size,39)
    f.rest(all.head)
    assertEquals(f.resume(all.last),all.last)
    assertEquals(f.call[CareerList]("listcareers",Json.obj()).careers.size,39)
    if !f.db.local then
      val other = services.system.DatabaseFixture.login(f.router,false,"different_owner")
      val read = CareerRequest(all.head.careerId).asJson
      val err = intercept[RuleViolation](f.router.handle("resumecareer",other,read).unsafeRunSync())
      assertEquals(err.code,ErrorCode.NotFound)
  }

  test("joint sprint, atomic rollback and receipt replay, personal hints, purchase and race snapshot") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val me = trainee(v)
    val partner = v.runners.find(_.record.characterId == CharacterId(1002)).get
    val pid = partner.record.runnerId
    val id = v.careerId
    val focus = SkillId(200432)
    assert(!v.offers.exists(_.skillId == focus))
    val bond = Friendship(v.trainee,pid,10)
    f.db.transaction { c =>
      RunnerTable.save(c,id,me.record.copy(points = 136)) *>
        SkillBookTable.save(c,id,pid,partner.skills.copy(learned = partner.skills.learned :+ focus)) *>
        FriendshipTable.save(c,id,bond)
    }.unsafeRunSync()
    val invite = InvitationRequest(id,pid,ActivityKind.Sprint,"south-straight")
    assert(f.call[InvitationDecision]("previewinvitation",invite.asJson).accepted)
    val before = f.resume(v)
    assertEquals(before.turn,1)
    val begin = BeginTrainingRequest(id,0,f.key,invite.activity,invite.facility,TrainingMode.Automatic,Vector(pid))
    val session = f.call[TrainingSessionView]("begintraining",begin.asJson)
    val open = f.resume(v)
    assertEquals(open.session,Some(session))
    assertEquals(open.runners,before.runners)
    val complete = CompleteTrainingRequest(id,session.revision,f.key,session.id,Vector.empty)
    val abort = f.db.transaction { c =>
      CompleteTrainingMessage(f.user,complete,Vector.empty).plan(c) *>
        IO.raiseError[Unit](new Exception("interrupted before commit"))
    }
    assert(abort.attempt.unsafeRunSync().isLeft)
    assertEquals(f.resume(v),open)
    val paid = f.call[CompleteTrainingResponse]("completetraining",complete.asJson)
    assertEquals(f.call[CompleteTrainingResponse]("completetraining",complete.asJson),paid)
    assertEquals(paid.result.actions.map(_.runnerId).distinct.size,37)
    assertEquals(paid.score,.5)
    val next = f.resume(v)
    val updated = trainee(next)
    val friend = next.runners.find(_.record.runnerId == pid).get
    assertEquals(next.turn,2)
    assertEquals(friend.friendship,20)
    assertEquals(updated.record.stats.speed,93)
    assertEquals(friend.record.stats.speed,113)
    assertEquals(updated.record.points,140)
    assertEquals(updated.skills.hints.get(focus),Some(1))
    assertEquals(next.offers.find(_.skillId == focus).map(_.cost),Some(140))
    val buy = LearnSkillRequest(id,next.revision,f.key,focus)
    val receipt = f.call[LearnSkillResponse]("learnskill",buy.asJson)
    assertEquals(f.call[LearnSkillResponse]("learnskill",buy.asJson),receipt)
    val learned = f.resume(v)
    assertEquals(learned.turn,2)
    assertEquals(trainee(learned).record.points,0)
    assertEquals(learned.runners.find(_.record.runnerId == pid),Some(friend))
    assertEquals(trainee(learned).skills.learned.count(_ == focus),1)
    val race = f.enter(learned,CourseId(10606))
    val entry = race.field.find(_.runnerId == v.trainee).get
    assertEquals(entry.stats.speed,93)
    assertEquals(entry.skills.count(_ == focus),1)
    assertEquals(f.resume(v).race,Some(race))
  }

  test("double submission at a discount is serialized, different payload with same key is rejected") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val me = trainee(v)
    val focus = SkillId(200432)
    f.db.transaction { c =>
      RunnerTable.save(c,v.careerId,me.record.copy(points = 150)) *>
        SkillBookTable.save(c,v.careerId,v.trainee,me.skills.copy(hints = Map(focus -> 2)))
    }.unsafeRunSync()
    val q = LearnSkillRequest(v.careerId,v.revision,f.key,focus)
    val actions = Vector(q,q.copy(requestId = f.key))
    val replies = actions.parTraverse(r => f.router.handle("learnskill",f.token,r.asJson).attempt).unsafeRunSync()
    assertEquals(replies.count(_.isRight),1)
    val won = actions(replies.indexWhere(_.isRight))
    val changed = won.copy(skillId = SkillId(1234))
    assertEquals(intercept[RuleViolation](f.call[Json]("learnskill",changed.asJson)).code,ErrorCode.Conflict)
    assertEquals(trainee(f.resume(v)).record.points,24)
    assertEquals(trainee(f.resume(v)).skills.learned.count(_ == focus),1)
    val extra = q.asJson.deepMerge(Json.obj("price" -> 1.asJson))
    assertEquals(intercept[RuleViolation](f.call[Json]("learnskill",extra)).code,ErrorCode.BadRequest)
  }
