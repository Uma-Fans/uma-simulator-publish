package services.race.utils

import scala.math.*
import services.career.objects.RunnerId
import services.catalog.objects.*
import services.race.objects.*

private[race] object SkillActivation:
  private[race] def allowed(s: SkillDefinition, entry: RaceEntry, seed: Long, tactical: Boolean = false): Boolean =
    s.activation == 0 || Draw.unit(seed, entry.runnerId.value, 200, s.id.value) <
      max(if tactical then .45 else .20, 1 - 90 / RaceInitialization.base(entry.stats.wit))

  private[race] def activate(program: Vector[Trigger], f: RaceFacts): (SkillHistory, Vector[Trigger]) =
    var history = f.runner.history
    val fired = Vector.newBuilder[Trigger]
    for t <- program do
      val family = t.key / 10
      val prior = history.used.iterator.filter(_._1 / 10 == family).toVector
      val cooldown = ticks(t.group.cooldown, f.track.length)
      val ready = history.used.get(t.key).fold(true)(last => cooldown > 0 && f.tick - last >= cooldown)
      val enabled = if t.continuation then prior.exists(_._2 < f.tick)
        else prior.forall(_._1 == t.key)
      if ready && enabled then
        val view = if history == f.runner.history then f else
          new RaceFacts(f.setup, f.track, f.entry, f.field.updated(f.order - 1, f.runner.copy(history = history)),
            f.order, f.tick, f.maxHp, f.delay)
        def meets(groups: Vector[Vector[SkillCondition]]): Boolean =
          groups.exists(_.forall(_.accepts(view, t.continuation && prior.nonEmpty)))
        if t.before.nonEmpty && !history.pending(t.key) && meets(t.before) then
          history = history.copy(pending = history.pending + t.key)
        if (t.before.isEmpty || history.pending(t.key)) && meets(t.when) then
          history = history.copy(used = history.used.updated(t.key, f.tick),
            middle = history.middle + (if f.at.phase == Phase.Middle then 1 else 0))
          fired += t
    (history, fired.result())

  private def ticks(base: Int, length: Double): Int =
    ceil(base / 10000.0 * length / 1000 * 15).toInt

  private[race] def targets(f: RaceFacts, e: SkillEffect): Vector[RunnerId] =
    val others = f.field.filter(o => o.runnerId != f.runner.runnerId && o.finish.isEmpty)
    e.target match
      case 0 => Vector(f.entry.runnerId)
      case 9 => others.filter(_.metres > f.runner.metres).takeRight(e.detail).map(_.runnerId)
      case 10 => others.filter(_.metres < f.runner.metres).take(e.detail).map(_.runnerId)
      case 18 => others.filter(o => f.setup.entries.exists(r =>
        r.runnerId == o.runnerId && r.style.ordinal + 1 == e.detail)).map(_.runnerId)
      case 20 => others.filter(o => o.metres < f.runner.metres && o.rushUntil > f.tick).map(_.runnerId)
      case other => throw IllegalArgumentException(s"Unsupported skill target $other")

  private[race] def effects(f: RaceFacts, triggers: Vector[Trigger]): Vector[(RunnerId, ActiveEffect)] =
    for
      t <- triggers
      e <- t.group.effects
      target <- targets(f, e)
    yield
      val expiry = if t.group.baseTime < 0 then Int.MaxValue
        else f.tick + ticks(t.group.baseTime, f.track.length).max(1)
      target -> ActiveEffect(SkillId(t.key / 10), e.kind, e.amount / 10000.0, expiry,
        e.additional, f.runner.history.passes)

  private[race] def sum(effects: Vector[ActiveEffect], kind: Int, passes: Int = 0): Double =
    effects.iterator.filter(_.kind == kind).map { e =>
      if e.additional == 1 then e.value * (passes - e.basePasses).max(0).min(3) else e.value
    }.sum
