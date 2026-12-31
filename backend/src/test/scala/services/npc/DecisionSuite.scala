package services.npc

import cats.effect.unsafe.implicits.global
import io.circe.Json
import io.circe.syntax.*
import services.career.CareerFixture
import services.career.objects.{ActionKind,RunnerId,RunnerRecord}
import services.career.tables.CareerTable.CareerTable
import services.catalog.CatalogFixture
import services.catalog.objects.{ActivityKind,CourseId,ProfileId}
import services.npc.objects.{NpcPlan,PlannedAction}
import services.npc.utils.Decisions
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

class DecisionSuite extends services.system.DatabaseTest:
  test("only canonical rest, training and race plans decode from the flat protocol 3 record") {
    val id = RunnerId(4)
    val actions = List(PlannedAction.Rest,PlannedAction.Train(ActivityKind.Sprint),PlannedAction.Race(CourseId(10301)))
    for action <- actions do
      val plan = NpcPlan(id,action)
      val json = plan.asJson
      assertEquals(json.asObject.get.keys.toList,List("runnerId","action","activity","courseId","reason"))
      assertEquals(json.as[NpcPlan],Right(plan))
      for activity <- List(Json.Null,ActivityKind.Sprint.asJson)
          course <- List(Json.Null,10301.asJson)
      do
        val input = json.mapObject(_.add("activity",activity).add("courseId",course))
        assertEquals(input.as[NpcPlan].isRight,input == json)
      assert(json.mapObject(_.add("reason","Ineligible".asJson)).as[NpcPlan].isLeft)
  }

  test("resume rejects missing or duplicate NPCs, trainee plans and unknown courses") {
    val f = CareerFixture(fresh())
    val view = f.start()
    val c = f.db.read(CareerTable.findOwned(_,f.user,view.careerId)).unsafeRunSync().get
    val plans = c.plans
    val unknown = NpcPlan(plans.head.runnerId,PlannedAction.Race(CourseId(Int.MaxValue)))
    val trainee = NpcPlan(c.trainee,PlannedAction.Rest)
    for invalid <- List(plans.tail, plans.updated(0,plans(1)), plans.updated(0,trainee), plans.updated(0,unknown)) do
      assert(f.db.transaction(CareerTable.saveIfCurrent(_,c.copy(plans = invalid),c.revision)).unsafeRunSync())
      assertEquals(intercept[RuleViolation](f.resume(view)).code,ErrorCode.Incompatible)
  }

  test("changing one recovery preference changes only that NPC's plan, even for reordered runners") {
    val catalog = CatalogFixture.current
    val roster = Vector(100101,100201,100301).zipWithIndex.map { (profile,i) =>
      val p = catalog.profiles(ProfileId(profile))
      RunnerRecord(RunnerId(i+1),p.characterId,p.profileId,p.stats,p.aptitudes,44,120,Vector.empty)
    }
    val npc = roster(1)
    val schedule = catalog.schedules(npc.characterId)
    def choose(recovery: Int, runners: Vector[RunnerRecord]) =
      val tuned = schedule.copy(preferences = schedule.preferences.copy(recovery = recovery))
      val rules = catalog.copy(schedules = catalog.schedules.updated(npc.characterId,tuned))
      Decisions.plans(rules,runners,roster.head.runnerId,1,1234L)
    val before = choose(44,roster)
    val after = choose(45,roster.reverse)
    assertEquals(before.find(_.runnerId == npc.runnerId).get.action,ActionKind.Train)
    assertEquals(after.find(_.runnerId == npc.runnerId).get.action,ActionKind.Rest)
    assertEquals(before.filterNot(_.runnerId == npc.runnerId),after.filterNot(_.runnerId == npc.runnerId))
    assertEquals(before,choose(44,roster.reverse))
  }
