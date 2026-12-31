package services.race.utils

import services.catalog.objects.*
import services.race.objects.*
import services.career.objects.RunnerId
import scala.math.*

/** One tick owns no database, system clock, or mutable RNG. Every read observes the same field. */
private[race] final class RaceStep(val setup: RaceSetup, val track: CourseProgress,
    val configs: Map[RunnerId, Competitor]):
  private val dt = 1.0 / 15
  private val base = track.base
  private val tactical = setup.physics.usesTacticalRules
  private val inertial = setup.physics.usesInertialContact
  private val formation = Option.when(setup.physics.usesFormation)(new PositionKeep(setup,track))
  private val progressive = setup.physics == PhysicsRevision.Progressive

  private[race] def advance(state: RaceState, input: Option[RaceInput]): RaceState =
    val accepted = input.filter(_.sequence > state.accepted)
    val control = accepted.fold(state.control)(i => RunnerIntent(i.pace, i.steering, i.effort))
    val field = state.field
    val tick = state.tick
    val facts = field.zipWithIndex.map { (m, i) =>
      val cfg = configs(m.runnerId)
      new RaceFacts(setup, track, cfg.entry, field, i + 1, tick, cfg.maxHp, cfg.delay)
    }
    val fired = facts.map { f =>
      if f.runner.finish.isDefined then (f.runner.history, Vector.empty[Trigger])
      else SkillActivation.activate(configs(f.entry.runnerId).program, f)
    }
    val effects = facts.indices.toVector.flatMap(i => SkillActivation.effects(facts(i), fired(i)._2))
      .groupMap(_._1)(_._2)
    val tactics = if tactical then RaceTactics.tactical(facts) else Vector.empty
    val keep = formation.map(_.observe(facts))
    val plans = facts.zipWithIndex.map { (f, i) =>
      if f.runner.finish.isDefined then f.runner
      else
        val id = f.runner.runnerId
        val intent = if setup.controlled.contains(id) then control
          else if tactical then tactics(i) else RaceTactics.choose(f)
        val h = fired(i)._1
        val updated = f.updateHistory.copy(used = h.used, pending = h.pending, middle = h.middle)
        move(f, configs(id), intent, effects.getOrElse(id, Vector.empty), updated, state.manualMovement, keep.fold(0.0)(_(i)))
    }
    val player = setup.controlled.filter(_ => state.manualMovement)
    val campus = if setup.physics.usesCampusMotion && player.nonEmpty then
      plans.collectFirst { case motion: CampusMotion => motion }
    else None
    val proposed = plans.map {
      case motion: CampusMotion => motion.initial
      case m: Motion => m
    }
    val resolved = LaneRules.resolve(field, proposed, tick, track.length,
      player, tactical, inertial, Some(track), campus)
    // The two fields are still aligned by index here. Charge the actual
    // resolved stride before sorting by the new finishing order.
    val settled = if !tactical then resolved else resolved.indices.toVector.map { i =>
      if campus.exists(_.index == i) then resolved(i)
      else settle(facts(i), proposed(i), resolved(i), control)
    }
    RaceState(tick + 1, accepted.fold(state.accepted)(_.sequence), control, FinishOrder.ordered(settled), state.manualMovement)

  private def settle(f: RaceFacts, proposal: Motion, m: Motion, control: RunnerIntent): Motion =
    if f.runner.finish.isDefined then return m
    if m.hp <= 0 then return m.copy(sprinting = false)
    val cfg = configs(m.runnerId)
    val start = max(f.tick * dt, cfg.delay)
    val end = m.finish.getOrElse((f.tick + 1) * dt)
    val braking = inertial && m.coastTicks > 0
    val duration = if braking then min(end - start, m.movingTime) else end - start
    // A runner may have travelled before stopping against a body or under
    // braking. Charge that fraction even when the final velocity is zero.
    val contact = inertial && (proposal.speed != m.speed || proposal.actual != m.actual ||
      (m.finish.isEmpty && (proposal.metres != m.metres || proposal.lane != m.lane)))
    val chargeSpeed = if duration <= 0 then 0.0 else if braking || contact then
      val along = (m.metres - f.runner.metres) / track.progress(f.runner.metres, f.runner.lane, 1, 0)
      val mean = hypot(along, m.lane - f.runner.lane) / duration
      if braking || proposal.actual == 0 then mean else mean * proposal.speed / proposal.actual
    else m.speed
    if chargeSpeed <= 0 then return m.copy(sprinting = false)
    val effort = if braking then 0.0 else if setup.controlled.contains(m.runnerId) then control.effort
      else if m.sprinting then 1.0 else 0.0
    val draft = if m.metres > m.previous then EnduranceRules.draft(f) else 0.0
    val rate = EnduranceRules.tacticalRate(chargeSpeed, track, cfg.abilities.guts, f.at.phase.ordinal >= 2,
      f.at.surface, setup.condition, m.rushUntil > f.tick, m.downhill, effort, draft)
    val hp = max(0.0, m.hp - duration * rate)
    m.copy(hp = hp, sprinting = hp > 0 && m.sprinting)

  private def move(f: RaceFacts, cfg: Competitor, intent: RunnerIntent, hits: Vector[ActiveEffect],
      history: SkillHistory, manualMovement: Boolean, correction: Double): Motion | CampusMotion =
    val m = f.runner
    val id = m.runnerId.value
    val at = f.at
    val t = f.tick
    val sec = f.tick / 15
    val lapse = min(dt, max(0, (t + 1) * dt - cfg.delay))
    val expiredBoost = SkillActivation.sum(m.effects.filter(_.expires == t), 22)
    val effects = m.effects.filter(_.expires > t) ++ hits.filterNot(_.kind == 9)
    val heal = SkillActivation.sum(hits, 9) * cfg.maxHp
    val available = (m.hp + heal).min(cfg.maxHp).max(0)
    val a = cfg.abilities.copy(surface = RaceInitialization.surface(f.entry.aptitudes, at.surface))
    val late = at.phase.ordinal >= 2
    val spurt = if tactical then
      if !late then None
      else if m.spurt.isEmpty || heal != 0 || (t % 10 == 0 && !m.sprinting) then
        Some(EnduranceRules.tacticalSpurt(f, a, available))
      else m.spurt
    else if late && (m.spurt.isEmpty || heal > 0) then
      Some(EnduranceRules.spurt(track, f.entry, a, available, m.metres, setup, t))
    else m.spurt
    val player = manualMovement && setup.controlled.contains(m.runnerId)
    val moving = intent.pace != 0 || intent.steering != 0
    val sprint = if tactical then None else spurt.filter(s => s.level > 0 && m.metres >= s.at &&
      (if player then moving && intent.effort > 0
       else intent.pace > .25 || intent.effort > 0 || !setup.controlled.contains(m.runnerId)))
    val rushUntil = if at.section == cfg.rushSection && m.rushUntil < 0 then
      t + 45 * (1 + (Draw.unit(setup.seed, id, 17) * 4).toInt) else m.rushUntil
    val downhill = at.slope < 0 && (if t % 15 != 0 then m.downhill
      else Draw.unit(setup.seed, id, 22, sec) < (if m.downhill then .8 else a.wit * .0004))
    val terrain = if at.slope > 0 then -at.slope * 200 / a.power
      else if downhill then .3 + abs(at.slope) / 10 else 0.0
    val grouping = formation.isDefined && !late && f.field.size > 1
    val baseline = if grouping then track.base * PositionKeep.cruise else PaceRules.target(base, f.entry.style, a, at.phase)
    val normal = baseline +
      PaceRules.variation(a, base, Draw.unit(setup.seed, id, 15, at.section))
    val cruise = sprint.fold(normal)(_.speed)
    val acceleration = PaceRules.acceleration(a, f.entry.style, at.phase, at.slope) + SkillActivation.sum(effects, 31)
    val effort = if available > 0 then intent.effort else 0.0
    val tired = PaceRules.minimum(base, a, progressive)
    val bonus = SkillActivation.sum(effects, 27, history.passes)
    if tactical then
      // The human may spend the reserve early. NPCs wait for the budgeted
      // start and commit once launched, so a rolling estimate cannot flicker.
      val auto = spurt.exists(s => s.level > 0 && (m.sprinting || m.metres >= s.at))
      val drive = if player then effort else if auto && available > 0 then 1.0 else 0.0
      val closing = late && available > 0 && (if player then intent.pace > 0 else auto)
      val pace = if player then 0.0 else if grouping then correction else .90 * (intent.pace - .05)
      val peak = if closing then spurt.map(_.speed) else None
      val goal = PaceRules.tacticalTarget(normal, peak, drive) + pace + terrain + bonus
      val target = if available <= 0 then PaceRules.minimum(base, a, progressive = true) else goal.max(0).min(30)
      val updated = m.copy(hp = available, rank = f.order, downhill = downhill, spurt = spurt,
        sprinting = closing && drive >= .5, effects = effects, history = history, rushUntil = rushUntil)
      if player && setup.physics.usesCampusMotion then
        return new CampusMotion(f, updated, intent, a, normal + .045 + terrain + bonus,
          acceleration, expiredBoost, lapse, correction)
      return ManualMotion.tactical(f, updated, intent.copy(effort = drive), player, lapse, target,
        acceleration, a.power, expiredBoost, inertial)
    def cost(speed: Double): Double =
      EnduranceRules.rate(speed, base, a.guts, late, at.surface, setup.condition, rushUntil > t, downhill,
        progressive, effort)
    if player then
      val boost = SkillActivation.sum(effects, 21) + SkillActivation.sum(effects, 22)
      val goal = if progressive then PaceRules.manualTarget(normal, sprint, effort) + terrain + bonus + boost
        else cruise + terrain + bonus + 2.6 * intent.effort + boost
      val target = if available <= 0 then tired else goal.max(0).min(30)
      val updated = m.copy(hp = available, rank = f.order, downhill = downhill, spurt = spurt,
        sprinting = sprint.nonEmpty && available > 0, effects = effects, history = history, rushUntil = rushUntil)
      val result = ManualMotion.move(f, updated, intent, lapse, target, acceleration)
      val rate = if result.actual == 0 then 0.0 else cost(result.actual)
      return result.copy(hp = (available - lapse * rate).max(0))
    // Preserve the original and intermediate pace curves for existing replays.
    val manual = setup.directControl.contains(true) && setup.controlled.contains(m.runnerId)
    val voluntary =
      if manual then intent.pace * (if intent.pace < 0 then base * .35 else 1.25) + intent.effort * 1.35
      else intent.pace * .90 + intent.effort * .72
    val laneBonus = if abs(m.lateral) > 0 && SkillActivation.sum(effects, 28) > 0 then sqrt(.0002 * a.power) else 0
    val goal = cruise + voluntary + terrain + laneBonus + bonus
    // Clear the launch phase even when braking from the grid.
    val minimum = if manual && !m.dash && available > 0 then base * .65 else tired
    val target = if available <= 0 then minimum else goal.max(minimum).min(30)
    val speed =
      if progressive then
        PaceRules.progressiveSpeed(afterContact(m, expiredBoost), target, base, acceleration, effort, lapse)
      else
        val accel = acceleration + (if m.dash then 24 else 0)
        val v = if manual && !m.dash && available > 0 then
          PaceRules.controlledSpeed(m.speed + expiredBoost, target, accel, intent, lapse)
        else PaceRules.speed(m.speed + expiredBoost, target, accel, at.phase, available <= 0, lapse)
        if m.dash then v.min(.85 * base) else if manual then v else v.max(minimum)
    val raw = withSpeedEffects(speed, effects)
    val actual = f.front.fold(raw)(o => raw.min((.988 + .006 * (o.metres - m.metres)) * o.actual))
    val travel = (if progressive then (m.actual + actual) * .5 else actual) * lapse
    val lateralTravel = if manualMovement && f.front.nonEmpty then raw * lapse else travel
    val lane = if (setup.directControl.contains(true) || (manualMovement && t < 8)) && m.metres < 1.4 then m.lane
      else LaneRules.shift(f, intent, a.power, effects, lapse, lateralTravel)
    val metres = m.metres + track.progress(m.metres, m.lane, travel, lane - m.lane)
    val rate = cost(speed)
    m.copy(metres = metres, previous = m.metres, lane = lane, actual = actual, speed = speed,
      dash = m.dash && speed < .85 * base, hp = (available - lapse * rate).max(0), rank = f.order,
      downhill = downhill, spurt = spurt, sprinting = sprint.nonEmpty && available > 0,
      effects = effects, history = history, rushUntil = rushUntil)

  private def withSpeedEffects(speed: Double, effects: Vector[ActiveEffect]): Double =
    val adjusted = speed + SkillActivation.sum(effects, 21) + SkillActivation.sum(effects, 22)
    if progressive then adjusted.max(0) else adjusted

  /** Recover only the fraction of the previous stride that contact allowed.
    * Compare like speeds so a temporary debuff cannot compound every tick.
    */
  private def afterContact(m: Motion, expiredBoost: Double): Double =
    if m.effects.isEmpty then min(m.speed, m.actual)
    else
      val free = withSpeedEffects(m.speed, m.effects)
      if free <= 0 then 0.0 else (m.speed + expiredBoost) * min(1.0, m.actual / free)
