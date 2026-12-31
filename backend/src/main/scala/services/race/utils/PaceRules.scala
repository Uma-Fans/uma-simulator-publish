package services.race.utils

import scala.math.*
import services.catalog.objects.*
import services.race.objects.*

private[race] object PaceRules:
  private val styleSpeed = Vector(Vector(1.0, .98, .962), Vector(.978, .991, .975),
    Vector(.938, .998, .994), Vector(.931, 1.0, 1.0))
  private val styleAccel = Vector(Vector(1.0, 1.0, .996), Vector(.985, 1.0, .996),
    Vector(.975, 1.0, 1.0), Vector(.945, 1.0, .997))
  private val distanceSpeed = Vector(1.05, 1.0, .9, .8, .6, .4, .2, .1)
  private val distanceAccel = Vector(1.0, 1.0, 1.0, 1.0, 1.0, .6, .5, .4)
  private val surfaceAccel = Vector(1.05, 1.0, .9, .8, .7, .5, .3, .1)

  private def late(a: Abilities): Double = sqrt(500 * a.speed) * distanceSpeed(a.distance.ordinal) * .002

  private[race] def target(base: Double, style: Style, a: Abilities, phase: Phase): Double =
    base * styleSpeed(style.ordinal)(phase.ordinal.min(2)) + (if phase.ordinal >= 2 then late(a) else 0)

  private[race] def maximum(base: Double, style: Style, a: Abilities): Double =
    (target(base, style, a, Phase.Late) + .01 * base) * 1.05 + late(a) + pow(450 * a.guts, .597) * .0001

  private[race] def minimum(base: Double, a: Abilities, progressive: Boolean = false): Double =
    (if progressive then .77 else .85) * base + sqrt(200 * a.guts) * .001

  /** W matches the normal NPC pace. A partial spurt must never slow a runner
    * who is already pushing, and a full one should not stack two full boosts.
    */
  private[race] def manualTarget(normal: Double, sprint: Option[Spurt], effort: Double): Double =
    val regular = normal + 1.6 * effort
    sprint.fold(regular)(s => max(regular, s.speed + .65 * effort)) + .05 * .90

  private[race] def acceleration(a: Abilities, style: Style, phase: Phase, slope: Double): Double =
    (if slope > 0 then .0004 else .0006) * sqrt(500 * a.power) *
      styleAccel(style.ordinal)(phase.ordinal.min(2)) * surfaceAccel(a.surface.ordinal) *
      distanceAccel(a.distance.ordinal)

  /** Shared standing start and in-race response, in metres and seconds. The first
    * strides have the most drive. As speed builds, power and effort govern the
    * smaller changes around cruising speed. This also works after a stop.
    */
  private[race] def progressiveSpeed(old: Double, goal: Double, base: Double,
      acceleration: Double, effort: Double, dt: Double): Double =
    if old >= goal then max(goal, old - 2.4 * dt)
    else
      val fraction = min(1.0, old / (.96 * base))
      val launch = (7.2 + 2.2 * acceleration) * (1 - fraction * fraction)
      val drive = launch + .48 + 1.75 * acceleration + .8 * effort
      min(goal, old + drive.max(0) * dt)

  private[race] def speed(old: Double, goal: Double, accel: Double, phase: Phase, out: Boolean, dt: Double): Double =
    val brake = if out || phase == Phase.Early then 1.2 else if phase == Phase.Middle then .8 else 1.0
    if old < goal then min(goal, old + accel * dt) else max(goal, old - brake * dt)

  private[race] def controlledSpeed(old: Double, goal: Double, accel: Double, intent: RunnerIntent,
      dt: Double): Double =
    val drive = 1.2 + intent.pace.max(0) * .6 + intent.effort * 1.4
    val brake = 1.8 + (-intent.pace).max(0) * 3.8
    if old < goal then min(goal, old + (accel + drive) * dt) else max(goal, old - brake * dt)

  private[race] def variation(a: Abilities, base: Double, draw: Double): Double =
    base * (a.wit / 5500 * log10(a.wit * .1) - .65 + .65 * draw) / 100

  private[race] def minimumBoost(closing: Boolean): Double = if closing then 1.95 else 1.6

  /** Interpolate continuously from cruising to full effort for both controllers. */
  private[race] def tacticalTarget(normal: Double, peak: Option[Double], effort: Double): Double =
    val floor = normal + minimumBoost(peak.isDefined)
    val full = peak.fold(floor)(v => max(floor, v + .65))
    normal + .045 + (full - normal) * effort
