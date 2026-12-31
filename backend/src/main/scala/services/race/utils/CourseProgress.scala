package services.race.utils

import services.catalog.objects.*
import services.race.objects.*

private[race] final class CourseProgress(val layout: CourseLayout, val path: CoursePath):
  val length: Double = layout.length.toDouble
  val base: Double = 20 - (length - 2000) / 1000
  val lastStraight: Int = layout.straights.last.start
  val finalBend: Option[Corner] = layout.corners.lastOption
  val limits: Vector[Double] = Vector(0, length / 6, length * 2 / 3, length * 5 / 6, length)
  // Index by whole metre. All source event boundaries are integral metres.
  private val curvature: Array[Double] =
    val values = Array.fill(layout.length + 1)(0.0)
    path.points.zip(path.points.tail).foreach { (p, q) =>
      java.util.Arrays.fill(values, p.metres.toInt, q.metres.toInt, math.abs(p.curvature))
    }
    values

  // Match CourseLine.sample: linearly interpolate centres and take the
  // short arc between signed yaws. Fitted ovals need not have yaw' == k.
  private val outside = if layout.direction == Direction.Right then -1.0 else 1.0
  private lazy val frames =
    val byMetre = new Array[CourseFrame](layout.length + 1)
    path.points.zip(path.points.tail).foreach { (a,b) =>
      val span = b.metres - a.metres
      val turn = CampusMotion.wrap(b.yaw - a.yaw) * outside / span
      val chord = math.atan2(b.x - a.x, a.z - b.z) * outside
      val stretch = math.hypot(b.x - a.x,b.z - a.z) / span
      val frame = new CourseFrame(a.metres, a.yaw * outside, turn, chord, stretch)
      for i <- a.metres.toInt until b.metres.toInt do byMetre(i) = frame
    }
    byMetre(layout.length) = byMetre(layout.length - 1)
    byMetre

  private[race] def frame(m: Double): CourseFrame = frames(m.toInt.max(0).min(layout.length))
  private[race] def scale(m: Double, y: Double): Double = 1 + curvature(m.toInt.max(0).min(layout.length)) * y

  private[race] def phase(m: Double): Phase =
    if m < limits(1) then Phase.Early
    else if m < limits(2) then Phase.Middle
    else if m < limits(3) then Phase.Late
    else Phase.Final

  private[race] def at(m: Double): RaceConditions =
    val surface = layout.changes.findLast(_.start <= m).fold(layout.surface)(_.surface)
    val corner = layout.corners.find(k => k.start <= m && m < k.end).fold(0)(_.number)
    val slope = layout.slopes.find(s => s.start <= m && m < s.end).fold(0.0)(_.slope / 10000.0)
    RaceConditions(surface, phase(m), corner, slope, (m * 24 / length).toInt.min(23))

  /** Lane is measured from the inner rail. Lateral and outside travel cost forward progress. */
  private[race] def progress(m: Double, lane: Double, travel: Double, lateral: Double): Double =
    math.sqrt(math.max(0, travel * travel - lateral * lateral)) /
      (1 + curvature(m.toInt.max(0).min(layout.length)) * lane)

/** Horizontal Jacobian of X(s,y) = centre(s) + outside(s) * offset.
  * Both angles and normal components point towards the outside rail.
  */
private[race] final class CourseFrame(start: Double, angle: Double, turn: Double, chord: Double, stretch: Double):
  private[race] def yaw(s: Double): Double = angle + turn * (s - start)
  private[race] def tangent(s: Double, offset: Double): Double = stretch * math.cos(chord - yaw(s)) - turn * offset
  private[race] def normal(s: Double): Double = stretch * math.sin(chord - yaw(s))
