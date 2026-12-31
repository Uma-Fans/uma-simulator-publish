package services.race.utils

import services.race.objects.*
import scala.math.*

/** Axes are already projected onto the track tangent and outside normal by the client.
  * Use one velocity budget for both axes. Neither effects nor exhaustion can create motion.
  */
private[race] object ManualMotion:
  private val diagonal = sqrt(2.0)
  private val paceDeadZone = .05

  private[race] def move(f: RaceFacts, m: Motion, intent: RunnerIntent, dt: Double,
      target: Double, accel: Double): Motion =
    val magnitude = hypot(intent.pace, intent.steering)
    if magnitude < 1e-6 || dt == 0 then
      return m.copy(previous = m.metres, actual = 0, speed = 0, lateral = 0, dash = false)
    val goal = target * magnitude.min(1)
    val inGate = f.tick < 8 && m.metres < 1.4
    if f.setup.physics != PhysicsRevision.Progressive then
      // Keep the recorded stride and operation order of unversioned manual races.
      val drive = (22 + accel + 8 * intent.effort).max(0)
      val speed = if m.speed < goal then min(goal, m.speed + drive * dt) else max(goal, m.speed - 16 * dt)
      return stride(f, m, dt, speed * intent.pace / magnitude,
        if inGate then 0 else speed * intent.steering / magnitude, speed, speed)
    val heading = intent.pace / magnitude
    val side = intent.steering / magnitude
    val carried = momentum(m, heading, side)
    val effort = if m.hp > 0 then intent.effort else 0.0
    val speed = PaceRules.progressiveSpeed(carried, goal, f.track.base, accel, effort, dt)
    val average = (carried + speed) * .5
    // Ramp sideways travel so a tap moves part of a lane. Use the last
    // resolved displacement, including contact with a body or rail.
    val prior = if carried == 0 then 0.0 else m.lateral
    val change = 21.0 * dt
    val lateral = if inGate then 0.0 else
      (average * side).max(prior - change).min(prior + change).max(-average).min(average)
    // A constrained diagonal can keep moving forward in the stalls. An
    // almost perpendicular input must not be converted to a forward sprint.
    val along = sqrt((average * average - lateral * lateral).max(0))
    val forward = if abs(heading) < 1e-6 then 0.0 else
      signum(heading) * min(along, average * abs(heading) * diagonal)
    stride(f, m, dt, forward, lateral, speed, average)

  /** A change between W+A and W+D still runs forward. The lateral ramp
    * handles that correction. Sharper turns can only carry aligned momentum.
    */
  private def momentum(m: Motion, heading: Double, side: Double): Double =
    val along = (m.metres - m.previous) * 15
    val norm = hypot(along, m.lateral)
    if norm < 1e-6 then 0.0
    else
      val aligned = (along * heading + m.lateral * side) / norm
      val forward = if along * heading > 0 then min(abs(heading), abs(along) / norm) else 0.0
      m.speed * min(1, diagonal * max(aligned, forward))

  private def stride(f: RaceFacts, m: Motion, dt: Double, forward: Double, lateral: Double,
      speed: Double, average: Double): Motion =
    val distance = f.track.progress(m.metres, m.lane, abs(forward) * dt, 0)
    val metres = (m.metres + signum(forward) * distance).max(0)
    val lane = (m.lane + lateral * dt).max(.43).min(f.track.path.width - .43)
    val covered = hypot(if metres == m.metres then 0 else forward, (lane - m.lane) / dt)
    val actual = if speed == average then covered else speed * min(1, covered / average)
    m.copy(previous = m.metres, metres = metres, lane = lane, speed = speed, actual = actual, dash = false)

  /** V3 uses a single speed budget for both controllers. The base drive
    * survives between strides, the current-speed modifiers do not. Clipping
    * at an obstacle must reduce both speeds before the next stride.
    */
  private[race] def tactical(f: RaceFacts, m: Motion, intent: RunnerIntent, manual: Boolean,
      dt: Double, target: Double, accel: Double, power: Double, expiredBoost: Double,
      inertial: Boolean = false): Motion =
    val reversing = (m.metres - m.previous) * intent.pace < 0 && m.speed > abs(m.lateral) + 1e-7
    if inertial && manual && dt > 0 && (abs(intent.pace) < paceDeadZone || reversing) then
      return brake(f, m, intent, dt, power)
    val magnitude = if manual then hypot(intent.pace, intent.steering) else 1.0
    if magnitude < 1e-6 || dt == 0 then
      return m.copy(previous = m.metres, actual = 0, speed = 0, lateral = 0, dash = false, sprinting = false)
    val heading = if manual then intent.pace / magnitude else 1.0
    val side = intent.steering / magnitude
    val inGate = f.tick < 8 && m.metres < 1.4
    val axis = if manual then side * diagonal else side
    val lateral = if inGate then 0.0 else
      LaneRules.tacticalVelocity(m, axis, manual, power, m.effects, f.track.path.width, dt)
    // V4 turns toward a reduced target once, without projecting the
    // carried speed again every tick. Side steps cannot bank a launch.
    val carry = if !manual then m.speed
      else if !inertial then momentum(m, heading, side)
      else if m.metres == m.previous then 0.0
      else if m.coastTicks > 0 then longitudinal(m)
      else m.speed
    val start = if carry > 0 then max(0.0, carry + expiredBoost) else 0.0
    // Only fade the manual push. Preserve cruising speed, skill effects and
    // a small (.05 m/s) response even when the extra drive is spent.
    val drive = if manual && intent.effort > 0 then EnduranceRules.driveFraction(f, m.hp) else 1.0
    val premium = PaceRules.minimumBoost(m.spurt.nonEmpty && heading > 0) - .05
    val goal = min(1, magnitude) * max(0, target - premium * (1 - drive) * intent.effort)
    val projection = if inertial && manual then min(1.0, abs(heading) * diagonal) else 1.0
    val speed = PaceRules.progressiveSpeed(start, goal * projection, f.track.base, accel, intent.effort * drive, dt)
    val boost = SkillActivation.sum(m.effects, 21) + SkillActivation.sum(m.effects, 22)
    val actual = (speed + boost).max(0)
    val average = ((start + speed) * .5 + boost).max(0)
    if average <= 0 || actual <= 0 then
      return m.copy(previous = m.metres, actual = 0, speed = 0, lateral = 0, dash = false, sprinting = false)
    // Reserve a forward component for a diagonal restart away from the
    // stalls. Otherwise side acceleration can consume the entire first
    // stride and the no-sideways-banking rule would reset it forever.
    val sideLimit = if inertial && manual then average * max(1 / diagonal, abs(side)) else average
    val requested = lateral.max(-sideLimit).min(sideLimit)
    val across = if inertial then reachable(f, m, requested, dt) else requested
    val along = sqrt(max(0.0, average * average - across * across))
    val forward = signum(heading) * (if inertial then along else min(along, average * abs(heading) * diagonal))
    val moved = stride(f, m, dt, forward, across, actual, average)
    val fraction = moved.actual / actual
    moved.copy(speed = speed * fraction.min(1), lateral = if inertial then across else moved.lateral,
      coastTicks = 0, movingTime = 0)

  private def reachable(f: RaceFacts, m: Motion, lateral: Double, dt: Double): Double =
    lateral.max((.43 - m.lane) / dt).min((f.track.path.width - .43 - m.lane) / dt)

  private def longitudinal(m: Motion): Double =
    val carry = min(m.speed, m.actual)
    if carry <= abs(m.lateral) + 1e-7 then 0.0
    else sqrt(max(0, carry * carry - m.lateral * m.lateral))

  /** Integrate the longitudinal stop exactly, including the last short step.
    * Only actual, unboosted momentum carries. A fresh lateral request changes
    * the side speed, never the brake clock or the longitudinal velocity.
    */
  private def brake(f: RaceFacts, m: Motion, intent: RunnerIntent, dt: Double, power: Double): Motion =
    val reverse = abs(intent.pace) >= paceDeadZone
    val decel = if reverse then 54.0 else if m.coastTicks < 2 then 8.0 else 42.0
    val direction = signum(m.metres - m.previous)
    val before = if direction == 0 then 0.0 else longitudinal(m)
    val h = min(dt, before / decel)
    val travel = h * (before - .5 * decel * h)
    val end = max(0, before - decel * dt)
    val side = if abs(intent.steering) < 1e-6 || (f.tick < 8 && m.metres < 1.4) then 0.0
      else LaneRules.tacticalVelocity(m, intent.steering, true, power, m.effects, f.track.path.width, dt)
    val lateral = reachable(f, m, side, dt)
    val metres = max(0, m.metres + direction * f.track.progress(m.metres, m.lane, travel, 0))
    val speed = hypot(if metres == 0 then 0.0 else end, lateral)
    m.copy(previous = m.metres, metres = metres, lane = m.lane + lateral * dt,
      actual = speed, speed = speed, lateral = lateral, dash = false, sprinting = false,
      coastTicks = if reverse then 2 else min(2, m.coastTicks + 1),
      movingTime = if lateral == 0 then h else dt)
