package services.race

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import cats.syntax.all.*
import io.circe.syntax.*
import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*
import services.system.ContractCheck
import services.system.objects.Wire
import java.nio.file.{Files, Path}

class RaceSuite extends munit.FunSuite:
  import FieldFixture.{data, geometry, engine as race, trace}

  test("deterministic replay, controls, rails, simultaneous finish and independent field iteration") {
    val engine = race()
    val inputs = trace
    val state = engine.replay(inputs)
    val reversed = new RaceEngine(engine.setup.copy(entries = engine.setup.entries.reverse), data, geometry(10606))
    assertEquals(state, reversed.replay(inputs))
    assertNotEquals(state, engine.replay(Vector.empty))
    assert(state.field.forall(m => m.lane >= 0 && m.lane <= 12 && m.finish.nonEmpty))
    assertEquals(engine.result(state).order.map(_.runnerId).distinct.size, 9)
    val tied = state.field.take(2).zipWithIndex.map((m,i) => m.copy(finish = Some(12.011 - .001 * i)))
    assertEquals(FinishOrder.ordered(tied).head.runnerId, tied.last.runnerId)
    val used = state.field.map(_.history.used.size).sum
    assert(used > 0)
    assert(engine.track.progress(450, 8, 1, 0) < engine.track.progress(450, 1, 1, 0))
    val prior = engine.advance(engine.initial, Some(RaceInput(1,1,0,0)))
    assertEquals(engine.advance(prior,Some(RaceInput(0,-1,1,0))), engine.advance(prior,None))
  }

  test("nine runners finish on the straight, bend, mixed ground and multi-lap routes") {
    val out = Path.of("target/fixture")
    Files.createDirectories(out)
    for id <- Vector(10301,10310,10602,10606,10811,10507) do
      val engine = race(id)
      val end = engine.replay(Vector.empty)
      assert(engine.snapshot(end).finished, s"Stalled on $id")
      val result = engine.result(end)
      assert(result.order.sliding(2).forall(v => v.head.seconds <= v.last.seconds))
      Files.writeString(out.resolve(s"$id.json"), geometry(id).asJson.noSpaces)
      if id == 10602 then
        for (name,state) <- List("field" -> engine.initial, "mid" -> engine.replay(Vector.empty,200), "end" -> end) do
          val snapshot = engine.snapshot(state).asJson
          ContractCheck.validate(Wire.of[RaceSnapshot],snapshot,name)
          Files.writeString(out.resolve(s"$name.json"),snapshot.noSpaces)
  }

  test("all selected expressions compile and each conjunction can succeed or fail") {
    val groups = SkillCompiler.compile(data.skills).values.flatten.toVector
    assertEquals(groups.size, 137)
    assertEquals(groups.flatMap(_.group.effects.map(_.kind)).distinct.size,15)
    val branches = groups.flatMap(t => t.before ++ t.when)
    assertEquals(branches.flatten.map(_.name).distinct.size,59)
    assertEquals(Predicate.values.length,59)
    def trial(c: SkillCondition, success: Boolean): Boolean =
      val offset = c.relation match
        case Relation.Equal => if success then 0 else 1
        case Relation.Different => if success then 1 else 0
        case Relation.AtLeast | Relation.Above => if success then 1 else -1
        case Relation.AtMost | Relation.Below => if success then -1 else 1
      c.matches(c.threshold + offset,c.threshold)
    branches.foreach { branch =>
      assert(branch.nonEmpty && branch.forall(c => trial(c,true)))
      assert(!branch.forall(c => trial(c, false)))
    }
    intercept[IllegalArgumentException] {
      val skill = data.skills(SkillId(200432))
      SkillCompiler.compile(Map(skill.id -> skill.copy(groups = Vector(skill.groups.head.copy(condition = "missing==1")))))
    }
  }

  test("Calstone needs both activations, rank percentages round, Focus multiplies the same delay") {
    val e = race()
    val code = SkillCompiler.compile(data.skills)
    def facts(order: Int, used: List[Int]): RaceFacts =
      val x = e.initial.field(order - 1)
      val y = x.copy(metres = 660, history = x.history.copy(used = used.map(k => k * 10 -> 10).toMap))
      new RaceFacts(e.setup, e.track, e.setup.entries.find(_.runnerId == x.runnerId).get,
        e.initial.field.updated(order - 1, y), order, 500, 3200, .043)
    val skill = code(SkillId(101201))
    def effect(used: List[Int]) = SkillActivation.activate(skill, facts(1,used))._2.head.group.effects.head.amount
    assertEquals(effect(List(203061,203071)),6500)
    assertEquals(effect(List(203061)),3500)
    assertEquals(effect(Nil),3500)
    val rank = SkillCondition(Predicate.order_rate, Relation.Above, 50)
    assert(!rank.accepts(facts(5,Nil),false))
    assert(rank.accepts(facts(6,Nil),false))
    val focus = SkillActivation.effects(facts(1,Nil),code(SkillId(200432))).head._2
    assertEqualsDouble(RaceInitialization.startDelay(.9,focus.value),.081,1e-9)
  }

  test("concurrent failed skill compilations allow corrected rules under the same version") {
    val fixed = data.copy(version = "retry-rules")
    val (id,skill) = fixed.skills.head
    val bad = fixed.copy(skills = fixed.skills.updated(id,skill.copy(groups = Vector.empty)))
    val failures = List.fill(8)(IO(RaceEngine.programs(bad)).attempt).parSequence.unsafeRunSync()
    assert(failures.forall(_.isLeft))
    assertEquals(RaceEngine.programs(fixed),RaceEngine.programs(data))
  }
