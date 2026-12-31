package services.race.utils

import services.career.objects.RunnerId
import services.race.objects.*
import scala.math.*

private[race] object LaneRules:
  private val margin = .43
  private val spacing = .65

  private[race] def shift(f: RaceFacts, intent: RunnerIntent, power: Double, effects: Vector[ActiveEffect],
      dt: Double, travel: Double): Double =
    val m = f.runner
    val mobility = SkillActivation.sum(effects, 28)
    val center = SkillActivation.sum(effects, 35)
    val assist = if intent.steering == 0 && center > 0 then signum(center * f.track.path.width - m.lane) else 0
    val axis = if assist != 0 then assist else intent.steering
    // Allow quicker reactions than automatic positioning while preserving the Power coefficient.
    val limit = (1.10 + 1.65 * (.3 + .001 * power) + mobility * 11.25).min(5.6)
    val target = limit * axis * (if axis < 0 then 1.08 else 1)
    val velocity = (target - m.lateral).max(-dt * 13).min(dt * 13) + m.lateral
    val change = (velocity * dt).max(-travel * .55).min(travel * .55)
    (m.lane + change).max(margin).min(f.track.path.width - margin)

  /** Steering is a signed outside-normal intent. In manual mode an
    * automatic centre-line effect helps a requested turn, never wrests
    * control from the player. The same acceleration limit applies on rails.
    */
  private[race] def tacticalVelocity(m: Motion, axis: Double, manual: Boolean, power: Double,
      effects: Vector[ActiveEffect], width: Double, dt: Double): Double =
    val mobility = SkillActivation.sum(effects, 28)
    val centre = SkillActivation.sum(effects, 35)
    val offset = if centre > 0 then centre * width - m.lane else 0.0
    val steer = if !manual && axis == 0 && abs(offset) >= .04 then offset.max(-1).min(1) else axis
    val assist = if steer * offset > 0 then min(1, abs(offset)) else 0.0
    val bonus = mobility * 11.25 + assist * .35
    val limit = if manual then (2.9 + .0012 * power + bonus).max(3.2).min(4.2)
      else (1.10 + 1.65 * (.3 + .001 * power) + bonus).min(4.2)
    val target = limit * steer.max(-1).min(1)
    val braking = m.lateral * (target - m.lateral) < 0
    val accel = if manual then (if braking then 32.0 else 20.0)
      else if braking then 26.0 else 13.0
    val change = accel * (1 + bonus * .4) * dt
    m.lateral + (target - m.lateral).max(-change).min(change)

  /** Stable priority by prior race order. Never let a lateral move cross another body.
    * Previous positions protect a runner on the trailing side of a simultaneous lane change.
    */
  private[race] def resolve(old: Vector[Motion], proposed: Vector[Motion], tick: Int,
      length: Double, player: Option[RunnerId] = None, tactical: Boolean = false,
      inertial: Boolean = false, track: Option[CourseProgress] = None,
      campus: Option[CampusMotion] = None): Vector[Motion] =
    if inertial then return new InertialContact(old, proposed, track, campus).resolve(tick, length)
    if tactical || player.nonEmpty then return resolveSlices(old, proposed, tick, length, player, tactical)
    val taken = scala.collection.mutable.ArrayBuffer.empty[Motion]
    for (m, next) <- old.zip(proposed) do
      if m.finish.nonEmpty then taken += m
      else
        var lane = next.lane
        def separate(o: Motion): Unit =
          if o.runnerId != m.runnerId && o.finish.isEmpty && abs(o.metres - m.metres) < 1.15 then
            if o.lane > m.lane then lane = min(lane, max(m.lane, o.lane - spacing))
            if o.lane < m.lane then lane = max(lane, min(m.lane, o.lane + spacing))
        old.foreach(separate)
        for o <- taken if o.finish.isEmpty && abs(o.metres - next.metres) < 1.2 && abs(o.lane - lane) < spacing do
          if m.lane <= o.lane && o.lane - spacing >= margin then lane = min(lane, o.lane - spacing)
          else if m.lane > o.lane && o.lane + spacing <= 12 - margin then lane = max(lane, o.lane + spacing)
        var metres = next.metres
        for o <- taken if o.finish.isEmpty && abs(o.lane - lane) < spacing - 1e-7 do
          metres = min(metres, max(m.metres, o.metres - .62))
        val crossing = Option.when(metres >= length) {
          (tick + (length - m.metres) / (metres - m.metres).max(1e-8)) / 15.0
        }
        taken += next.copy(lane = lane, lateral = (lane - m.lane) * 15, metres = metres.min(length),
          actual = if metres < next.metres then (metres - m.metres) * 15 else next.actual, finish = crossing)
    taken.toVector

  // Resolve in small slices so a sprint across lanes or a head-on approach
  // cannot skip over another runner. Block only the component in contact.
  private def resolveSlices(old: Vector[Motion], proposed: Vector[Motion], tick: Int,
      length: Double, player: Option[RunnerId], tactical: Boolean): Vector[Motion] =
    val metres = old.map(_.metres).toArray
    val lanes = old.map(_.lane).toArray
    val slices = 10
    val order = if tactical then old.indices else old.indices.sortBy(i => if player.contains(old(i).runnerId) then 0 else 1)
    def free(i: Int, x: Double, y: Double): Boolean =
      var j = 0
      while j < old.size do
        if j != i && old(j).finish.isEmpty && abs(x - metres(j)) < .62 && abs(y - lanes(j)) < spacing then
          return false
        j += 1
      true
    for _ <- 0 until slices; i <- order if old(i).finish.isEmpty do
      val lane = lanes(i) + (proposed(i).lane - old(i).lane) / slices
      if free(i, metres(i), lane) then lanes(i) = lane
      val step = metres(i) + (proposed(i).metres - old(i).metres) / slices
      if free(i, step, lanes(i)) then metres(i) = step
    old.indices.toVector.map { i =>
      val m = old(i)
      val next = proposed(i)
      if m.finish.nonEmpty then m
      else
        val x = metres(i).max(0)
        val crossing = Option.when(x >= length) {
          (tick + (length - m.metres) / (x - m.metres).max(1e-8)) / 15.0
        }
        val intended = hypot(next.metres - m.metres, next.lane - m.lane)
        val covered = hypot(x - m.metres, lanes(i) - m.lane)
        val fraction = if intended < 1e-9 then 0.0 else (covered / intended).min(1)
        val actual = next.actual * fraction
        next.copy(lane = lanes(i), lateral = (lanes(i) - m.lane) * 15, metres = x.min(length),
          speed = if tactical then next.speed * fraction
          else if player.contains(m.runnerId) then actual else next.speed,
          actual = actual, finish = crossing)
    }
