package services.race.utils

import cats.Eval
import scala.math.*
import scala.util.control.NonFatal
import services.catalog.objects.*
import services.race.objects.*

/** Immutable attempt snapshot plus deterministic transitions. The live controller supplies the clock. */
private[race] final class RaceEngine(val setup: RaceSetup, data: Catalog, path: CoursePath):
  require(path.courseId == setup.courseId && setup.pathVersion == path.version)
  require(setup.version == data.version && setup.entries.nonEmpty && setup.entries.length <= 9)
  require(setup.entries.map(_.runnerId).distinct.size == setup.entries.size)
  require(setup.controlled.forall(id => setup.entries.exists(_.runnerId == id)))
  val track = new CourseProgress(data.courses(setup.courseId), path)
  // Keep grid assignment independent of iteration order and the retry seed.
  private val gates = setup.entries.sortBy(_.runnerId.value)
    .sortBy(r => Draw.unit(setup.gateSeed, r.runnerId.value, 88))
  private val tactical = setup.physics.usesTacticalRules
  private val fresh = gates.zipWithIndex.map { (e, i) =>
    val lane = (path.width - (gates.size - 1) * 1.12) / 2 + i * 1.12
    val standing = tactical || setup.physics == PhysicsRevision.Progressive ||
      (setup.manualMovement.contains(true) && setup.controlled.contains(e.runnerId))
    val speed = if standing then 0.0 else 3.0
    Motion(e.runnerId, 0, lane, 0, speed, speed, 1, i + 1, true, false, -1, None,
      SkillHistory(Map.empty, Set.empty, 0, 0, 0, 0, 0, 0, 0), Vector.empty, -.01, None)
  }

  private val compiled = RaceEngine.programs(data)
  private val configs = gates.zipWithIndex.map { (entry, i) =>
    val id = entry.runnerId.value
    val selected = entry.skills.distinct.sortBy(_.value)
      .filter(s => SkillActivation.allowed(data.skills(s), entry, setup.seed, tactical))
      .flatMap(compiled).map(t => SkillCompiler.windows(t, track, id, setup.seed))
    // A permanent modifier can also start late, e.g. the final-phase cost of Turbo BLAST.
    val (pre, remaining) = selected.partition(t =>
      t.group.effects.exists(e => (1 to 5).contains(e.kind) || e.kind == 32 || e.kind == 10))
    val facts = new RaceFacts(setup, track, entry, fresh, i + 1, -1, 1, 0)
    val (history, triggers) = SkillActivation.activate(pre, facts)
    val active = SkillActivation.effects(facts, triggers).map(_._2)
    val passive = (1 to 5).map(k => k -> (SkillActivation.sum(active,k) + SkillActivation.sum(active,32))).toMap
    val stats = RaceInitialization.adjust(entry, track.layout, setup.condition, passive)
    val hp = EnduranceRules.initial(track.length, entry.style, stats.stamina)
    val multiplier = active.filter(_.kind == 10).map(_.value).product
    val delay = RaceInitialization.startDelay(Draw.unit(setup.seed, id, 7), multiplier)
    val rush = ceil(pow(6.5 / log10(.1 * stats.wit + 1), 2))
    val section = if Draw.unit(setup.seed, id, 8) * 100 < rush then
      1 + (Draw.unit(setup.seed, id, 9) * 8).toInt else -1
    val initial = fresh(i).copy(hp = hp, history = history, effects = active.filter(_.kind == 8))
    entry.runnerId -> Competitor(entry, stats, hp, delay, section, remaining, initial)
  }.toMap
  val initial = RaceState(0, -1, RunnerIntent(0, 0, 0), gates.map(e => configs(e.runnerId).initial),
    setup.manualMovement.contains(true))
  private val step = RaceStep(setup, track, configs)

  private[race] def advance(state: RaceState, input: Option[RaceInput]): RaceState =
    step.advance(state, input)

  // A live controller can take over a race saved under the old pace rules.
  // Record exactly which tick changed the controls so the old prefix still replays.
  private[race] def applyEvent(state: RaceState, event: Option[AppliedInput]): RaceState =
    val before = if event.exists(_.startManual.contains(true)) then state.copy(manualMovement = true) else state
    // A lost connection has no player-controlled coasting interval. Persist
    // this distinction so a replay doesn't turn a safety stop into a glide.
    val stop = setup.physics.usesInertialContact &&
      event.exists(e => e.hardStop.contains(true) && e.input.sequence > state.accepted)
    val ready = if !stop then before else before.copy(field = before.field.map { m =>
      if !setup.controlled.contains(m.runnerId) || m.finish.nonEmpty then m
      else m.copy(previous = m.metres, speed = 0, actual = 0, lateral = 0, coastTicks = 2, heading = 0, corner = 0, recoverySpeed = 0, pedalLoad = 0)
    })
    advance(ready, event.map(_.input))

  private[race] def snapshot(state: RaceState): RaceSnapshot =
    val runners = state.field.zipWithIndex.map { (m, index) =>
      val recent = m.history.used.filter((_, t) => t + 30 >= state.tick).keysIterator.map(k => SkillId(k / 10))
      RunnerSnapshot(m.runnerId, m.metres, m.lane, m.actual, m.hp, configs(m.runnerId).maxHp, index + 1,
        track.phase(m.metres), m.sprinting,
        m.history.frontTime > 0, (m.effects.map(_.skillId) ++ recent).distinct.sortBy(_.value), m.finish)
    }
    RaceSnapshot(setup.attemptId, state.tick, state.accepted, runners, FinishOrder.complete(state))

  private[race] def result(state: RaceState): RaceResult = FinishOrder.result(setup, state)

  private[race] def replay(inputs: Vector[AppliedInput], until: Int = RaceTrace.MaxTicks): RaceState =
    RaceTrace.check(until >= 0 && until <= RaceTrace.MaxTicks)
    val events = inputs.map(a => a.tick -> a).toMap
    var state = initial
    while state.tick < until && !FinishOrder.complete(state) do
      state = applyEvent(state, events.get(state.tick))
    state

private[race] object RaceEngine:
  private val cache = java.util.Collections.synchronizedMap(
    new java.util.LinkedHashMap[String, Eval[Map[SkillId, Vector[Trigger]]]](16,0.75f,true):
      override def removeEldestEntry(e: java.util.Map.Entry[String, Eval[Map[SkillId, Vector[Trigger]]]]): Boolean = size() > 4
  )
  private[race] def programs(data: Catalog): Map[SkillId, Vector[Trigger]] =
    val cell = cache.computeIfAbsent(data.version,_ => Eval.later(SkillCompiler.compile(data.skills)))
    try cell.value
    catch case NonFatal(error) =>
      cache.remove(data.version,cell)
      throw error
