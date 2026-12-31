package services.race.utils

import services.race.objects.*
import scala.math.*

private[race] object CampusMotion:
  private[race] val slices = 10
  private[race] val step = 1.0 / (15 * slices)
  private[race] def wrap(angle: Double): Double =
    if angle > Pi then angle - 2 * Pi else if angle < -Pi then angle + 2 * Pi else angle

  private[race] def smooth(low: Double, high: Double, x: Double): Double =
    val t = ((x - low) / (high - low)).max(0).min(1)
    t * t * (3 - 2 * t)

  private[race] def pull(v: Double): Double = 9.6 - 3.1 * smooth(7,18,v)
  private[race] def coast(v: Double): Double = 5.5 + 1.75 * smooth(10.5,20,v)
  private[race] def braking(v: Double): Double = 15 + 11 * smooth(6,20,v)
  private[race] def turnRate(v: Double): Double = 16 - 12.35 * sqrt(smooth(8,20,v))
  private[race] def boost(normal: Double, maximum: Double): Double = max(3.3,maximum + .65 - normal)

/** Local integrator for one manual tick. Only result() escapes into RaceState.
  * Each proposed arc must go through the field sweep before the next slice.
  * Angles are signed towards the outer rail, relative to the path yaw.
  */
private[race] final class CampusMotion(f: RaceFacts, val initial: Motion, input: RunnerIntent,
    a: Abilities, normal: Double, acceleration: Double, expired: Double, lapse: Double, correction: Double = 0.0):
  import CampusMotion.*

  val index = f.order - 1
  private val track = f.track
  private val width = track.path.width
  private val radius = min(1.0, hypot(input.pace,input.steering))
  private val moving = radius >= 1e-6
  private val late = f.at.phase.ordinal >= 2
  private val effort = if moving && initial.hp > 0 then input.effort else 0.0
  private val efficiency = EnduranceRules.driveFraction(f,initial.hp)
  // Brief releases cannot turn a sustained sprint into cheap cruise.
  private val release = .10 - .075 * smooth(4,9,initial.pushSeconds)
  private val load = max(effort,initial.pedalLoad - release)
  private val drive = effort * efficiency
  private val extra = if late then boost(PaceRules.target(track.base,f.entry.style,a,f.at.phase),
    PaceRules.maximum(track.base,f.entry.style,a)) else 2.8
  // Drive can break formation. Easing must not be undone by the catch-up term.
  private val adjustment = if correction < 0 then correction * (1 - drive)
    else correction * smooth(.80,1,radius)
  private val cruiseTarget = normal + adjustment
  private val target = if initial.hp <= 0 then radius * PaceRules.minimum(track.base,a,progressive = true)
    else ((radius + (1 - radius) * effort) * cruiseTarget + drive * extra).max(0).min(30)
  private val modifier = SkillActivation.sum(initial.effects,21) + SkillActivation.sum(initial.effects,22)
  private val accelSkill = SkillActivation.sum(initial.effects,31)
  private val power = acceleration - accelSkill
  private val traction = (1 + .8 * (power - .30)).max(.85).min(1.15)
  private val turnBonus =
    val centre = SkillActivation.sum(initial.effects,35)
    val assist = centre > 0 && (centre * width - initial.lane) * input.steering > 0
    1 + min(.5, 3 * SkillActivation.sum(initial.effects,28) + (if assist then .15 else 0))
  private val price = EnduranceRules.campusPrice(f,initial)
  private val draft = EnduranceRules.draft(f)
  private val initialYaw = track.frame(initial.metres).yaw(initial.metres)
  private val aim = atan2(input.steering,input.pace)
  private val aligned = abs(input.steering) < 1e-9 && input.pace > 0
  private val launchDelay = 1.0 / 15 - lapse
  private var heading = initial.heading
  private var corner = initial.corner
  private var recovery = initial.recoverySpeed
  private var speed = if initial.speed > 0 then max(0,initial.speed + expired) else 0.0
  private var actual = initial.actual
  private var spent = initial.pushSeconds
  private var hp = initial.hp
  private var finish = Option.empty[Double]
  private var elapsed = 0.0
  private var duration = 0.0
  private var mean = 0.0
  private var previousSpeed = 0.0
  private var effective = 0.0
  private var yaw = initialYaw
  private var follow = false
  private var recoverable = false
  private[race] var scale = 1.0
  private[race] var forward = 0.0
  private[race] var side = 0.0

  private def accelerate(v: Double): Double =
    // The first launch follows the same per-tick drive curve as the field.
    val starting = initial.dash
    val fraction = min(1.0,(if starting then initial.speed else v) / (.96 * track.base))
    val launch = (7.2 + 2.2 * power) * (1 - fraction * fraction)
    val cruise = max(if starting then 0.0 else 4.0,launch + .48 + 1.75 * power)
    val gain = cruise + drive * (pull(v) * traction - cruise) + accelSkill
    val next = min(target,v + max(0,gain) * duration)
    if recovery <= v then next
    else max(next,min(recovery,v + recovery * duration / .65))

  private def integrate(goal: Double): Double =
    val error = wrap(goal - heading)
    val reversing = abs(error) > 2.15 && speed > 0
    recoverable = moving && !reversing && abs(error) <= .51 && initial.hp > 0 && efficiency > 0 && input.pace > 0
    if !recoverable then recovery = 0
    else recovery = min(recovery,min(normal,target))
    previousSpeed = speed
    if !moving || reversing then
      corner = 0
      val brake = braking(speed)
      duration = min(duration,speed / brake)
      speed = max(0,speed - brake * duration)
      if speed < 1e-8 then speed = 0
      effective = 0
      heading
    else
      val v = if speed < target then accelerate(speed)
        else max(target,speed - min(coast(speed),1 + 4.5 * (speed - target)) * duration)
      if v >= recovery then recovery = 0
      val wanted = smooth(.51,2.35,abs(error)) * smooth(6,13,v)
      corner += (wanted - corner).max(-8.2 * duration).min(8.2 * duration)
      speed = max(0,v - 25 * corner * duration)
      val limit = turnRate(v) * turnBonus * duration
      val delta = if previousSpeed == 0 then error else error.max(-limit).min(limit)
      val mid = if previousSpeed == 0 then goal else heading + delta * .5
      heading = wrap(heading + delta)
      effective = modifier
      mid

  private[race] def propose(s: Double, y: Double, slice: Int): Unit =
    forward = 0
    side = 0
    elapsed = max(slice * step,launchDelay)
    duration = max(0,(slice + 1) * step - elapsed)
    if finish.nonEmpty || duration <= 0 then return
    val frame = track.frame(s)
    yaw = frame.yaw(s)
    scale = track.scale(s,y)
    val gate = f.tick < 8 && s < 1.4
    val goal = if aligned then 0.0 else wrap(aim + wrap(initialYaw - yaw))
    val against = (goal < 0 && y <= .43000001) || (goal > 0 && y >= width - .43000001)
    val slide = against && abs(goal) < Pi / 2 - 1e-6
    // A rail contact removes the inward velocity. Do not let the chord of
    // the next bend introduce a fictitious outward step while still leaning in.
    if slide && abs(heading) < .03 then heading = 0
    val mid = integrate(if slide || (gate && input.pace > 0) then 0.0 else goal)
    mean = .5 * (previousSpeed + speed)
    val distance = max(0,mean + effective) * duration
    follow = (aligned || slide) && abs(mid) < 1e-9
    if distance == 0 || (gate && input.pace <= 0 && moving) then
      if gate && moving then speed = 0
      return
    if follow then forward = distance / scale
    else
      // Invert the same horizontal Jacobian used by CourseLine.sample.
      // The common determinant cancels when normalising in physical metres.
      // Keep recorded steering projections identical across x86-64 and ARM JVMs.
      val u = StrictMath.cos(mid)
      val station = min(track.length,max(0,s + .5 * distance * u / scale))
      val local = track.frame(station)
      val angle = mid - wrap(local.yaw(station) - yaw)
      val q = StrictMath.cos(angle)
      val w = local.tangent(station,y - width * .5) * StrictMath.sin(angle) - local.normal(station) * q
      val factor = distance / hypot(scale * q,w).max(1e-12)
      forward = q * factor
      side = w * factor
    if abs(forward) < 1e-12 then forward = 0
    if abs(side) < 1e-12 then side = 0

  /** Charge only the resolved arc, including the partial last stride of a
    * brake or finish. The speed skill itself is excluded from the HP rate.
    */
  private[race] def accept(s: Double, y: Double, dx: Double, dy: Double, contact: Boolean): Unit =
    if finish.nonEmpty || duration <= 0 then return
    val requested = hypot(scale * forward,side)
    val covered = hypot(scale * dx,dy)
    val ratio = if requested <= 1e-12 then 0.0 else (covered / requested).min(1)
    val portion = if s + dx >= track.length && dx > 0 then
      val part = ((track.length - s) / dx).max(0).min(1)
      finish = Some(f.tick / 15.0 + elapsed + duration * part)
      part
    else 1.0
    val charged = mean * ratio
    if charged > 0 && hp > 0 then
      val paid = max(load,((charged - max(normal,cruiseTarget)) / extra).max(0).min(1))
      if !late then spent += paid * paid * duration * portion
      val baseRate = EnduranceRules.tacticalRate(charged,track,a.guts,late,f.at.surface,f.setup.condition,
        initial.rushUntil > f.tick,initial.downhill,0,if dx > 0 then draft else 0)
      hp = max(0,hp - baseRate * (1 + price * paid * paid) * duration * portion)
    if contact && recoverable && recovery == 0 && previousSpeed > 3 &&
        covered / duration <= .70 * max(0,previousSpeed + effective) then
      recovery = min(previousSpeed,min(normal,target))
    if contact then
      // A constrained final slice is travelling at the resolved speed,
      // not the unconstrained end speed divided by the mean speed.
      actual = min(max(0,speed + effective),covered / duration)
      speed = min(speed,max(0,actual - effective))
    else
      actual = max(0,speed + effective) * ratio
      speed *= ratio
    val frame = track.frame(s + dx)
    val clippedRail = side != dy && !contact && (y + dy <= .43000001 || y + dy >= width - .43000001)
    if clippedRail && abs(dx) > 1e-10 then heading = if dx > 0 then 0.0 else Pi
    else if follow && !contact then heading = 0
    else if (contact || ratio < .999999) && covered > 1e-10 then
      heading = atan2(frame.normal(s + dx) * dx + dy,frame.tangent(s + dx,y + dy - width * .5) * dx)
    else heading = wrap(heading - wrap(frame.yaw(s + dx) - yaw))

  private[race] def result(s: Double, y: Double): Motion =
    initial.copy(previous = initial.metres, metres = s.min(track.length).max(0), lane = y.max(.43).min(width - .43),
      speed = speed, actual = actual, lateral = (y - initial.lane) * 15, dash = initial.dash && (!moving || speed < target) && s < 80, hp = hp,
      sprinting = initial.sprinting && hp > 0 && drive >= .5 && s > initial.metres,
      heading = heading, corner = corner, recoverySpeed = recovery, pedalLoad = load,
      pushSeconds = spent, finish = finish)
