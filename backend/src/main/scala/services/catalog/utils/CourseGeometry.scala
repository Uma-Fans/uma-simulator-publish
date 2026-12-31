package services.catalog.utils

import scala.math.*
import services.catalog.objects.*

/** Station coordinates are monotonically increasing race metres, even on the next lap.
  * Missing radii are fitted to a stadium. Logical corner/grade events stay at source metres.
  * Godot forward at yaw zero is -Z. Positive curvature turns to the right.
  */
private[catalog] object CourseGeometry:
  private val cache = CatalogCache[(String,CourseId),CoursePath](160)

  private[catalog] def pathVersion(version: String, courseId: CourseId): String =
    s"$version-oval2-${courseId.value}"

  private val width = 12.0

  private[catalog] def path(catalog: Catalog, c: CourseLayout): CoursePath =
    cache.load((catalog.version,c.courseId))(generate(catalog.version,c))

  private def surface(c: CourseLayout, m: Double): Surface =
    c.changes.filter(_.start <= m).lastOption.fold(c.surface)(_.surface)

  private def samples(c: CourseLayout, period: Int): Vector[Int] =
    val breaks = c.corners.flatMap(k => Vector(k.start, k.end)) ++
      c.slopes.flatMap(s => Vector(s.start, s.end)) ++ c.changes.map(_.start) ++
      (c.laps ++ c.straights).flatMap(t => Vector(t.start, t.end))
    val out = breaks ++ Vector(0, c.length) ++ (0 until c.length by 5)
    // Include later landmarks in the first mesh circuit, so all laps line up.
    val repeated = if period > 0 then
      out.flatMap(s => (s % period to c.length by period))
    else out
    repeated.distinct.sorted

  private def rise(c: CourseLayout, m: Double): Double =
    c.slopes.map(s => (min(m, s.end.toDouble) - s.start).max(0.0) * s.slope / 1000000.0).sum

  private def generate(version: String, c: CourseLayout): CoursePath =
    val sign = if c.direction == Direction.Right then 1.0 else -1.0
    val stamp = pathVersion(version,c.courseId)
    if c.corners.length < 4 then
      CoursePath(c.courseId, stamp, width, 0, open(c, sign))
    else
      val Vector(one, two, three, four) = (c.corners.takeRight(4): @unchecked)
      val interval = c.laps match
        case Vector(_, second, _*) if c.laps.length > 2 => second.end - second.start
        case laps => laps.head.end
      val a = one.start
      val b = two.end
      val d = three.start
      val e = four.end
      // Long entrance chutes can spend a little more than one nominal circuit on the way to the line.
      val period = max(interval, e - a + (c.length - e) + 1)
      val first = b - a
      val back = d - b
      val second = e - d
      val home = period - (e - a)
      require(min(min(first, second), min(back, home)) > 0, s"Degenerate track ${c.courseId}")
      val radius = (first + second) / (2.0 * Pi)
      val straight = (home + back) / 2.0
      val drift = rise(c, period) / period
      val track = samples(c, period).map { m =>
        val u = Math.floorMod(m - a, period)
        val (x, z, yaw, bend) =
          if u < first then
            val theta = Pi * u / first
            (radius * (1 - cos(theta)), -radius * sin(theta), theta, 1.0 / radius)
          else if u < first + back then
            (2 * radius, straight * (u - first) / back, Pi, 0.0)
          else if u < first + back + second then
            val theta = Pi * (u - first - back) / second
            (radius * (1 + cos(theta)), straight + radius * sin(theta), Pi + theta, 1.0 / radius)
          else (0.0, straight * (period - u) / home, 0.0, 0.0)
        val height = rise(c, m % period) - (m % period) * drift
        CoursePoint(m, sign * x, height, z, sign * yaw, sign * bend, surface(c, m))
      }
      CoursePath(c.courseId, stamp, width, period, track)

  /** Straight sprints, two-bend and partial oval routes do not need a closing segment. */
  private def open(c: CourseLayout, sign: Double): Vector[CoursePoint] =
    def curvature(m: Double): Double =
      c.corners.find(k => m >= k.start && m < k.end).fold(0.0)(k => sign * Pi / (2 * (k.end - k.start)))
    val origin = CoursePoint(0, 0, 0, 0, 0, curvature(0), surface(c, 0))
    samples(c, 0).tail.scanLeft(origin) { (p, m) =>
      val d = m - p.metres
      val angle = p.curvature * d
      val yaw = p.yaw + angle
      val chord = if angle == 0 then d else 2 * sin(angle / 2) / p.curvature
      CoursePoint(m, p.x + chord * sin(p.yaw + angle / 2), rise(c, m),
        p.z - chord * cos(p.yaw + angle / 2), yaw, curvature(m), surface(c, m))
    }
