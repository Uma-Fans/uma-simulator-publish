package services.race.utils

import services.race.objects.Motion
import scala.math.*

/** One deterministic swept stride for v4 and later. The previous race order reserves each slice
  * first. Sweep relative to those reservations and protect the starting
  * positions of runners still waiting to move. No state survives the tick.
  */
private[race] final class InertialContact(old: Vector[Motion], next: Vector[Motion], track: Option[CourseProgress],
    campus: Option[CampusMotion] = None):
  private val player = campus.fold(-1)(_.index)
  private val slices = CampusMotion.slices
  private val front = .62
  private val side = .65
  private val radius = .15
  private val epsilon = 1e-10
  private val width = track.fold(12.0)(_.path.width)
  private val count = old.size
  private val active = Array.tabulate(count)(i => old(i).finish.isEmpty)
  private val x = Array.tabulate(count)(i => old(i).metres)
  private val y = Array.tabulate(count)(i => old(i).lane)
  private val along = Array.tabulate(count)(i => (next(i).metres - x(i)) / slices)
  private val across = Array.tabulate(count)(i => (next(i).lane - y(i)) / slices)
  private val dx = new Array[Double](count)
  private val dy = new Array[Double](count)
  private val contacted = new Array[Boolean](count)

  // Earliest inward crossing of the current segment and its outward normal.
  private var time = 1.0
  private var nx = 0.0
  private var ny = 0.0
  private var loss = 0.0

  private def consider(t: Double, a: Double, b: Double, vx: Double, vy: Double): Unit =
    val inward = -(vx * a + vy * b) * (1 - t)
    if t < time && inward > epsilon then
      time = t
      nx = a
      ny = b
      loss = inward

  /** Enter the bounding box through a flat face, or solve the ray/circle
    * intersection at that corner. Endpoint checks miss shallow chords.
    */
  private def sweep(px: Double, py: Double, vx: Double, vy: Double): Unit =
    if abs(px) >= front + abs(vx) || abs(py) >= side + abs(vy) then return
    val tx = if vx == 0 then 0 else -(px + Math.copySign(front, vx)) / vx
    val ty = if vy == 0 then 0 else -(py + Math.copySign(side, vy)) / vy
    val t = max(0, max(tx, ty))
    if t >= time then return
    val u = px + vx * t
    val v = py + vy * t
    if abs(u) > front + epsilon || abs(v) > side + epsilon then return
    if abs(v) <= side - radius then consider(t, signum(u), 0, vx, vy)
    else if abs(u) <= front - radius then consider(t, 0, signum(v), vx, vy)
    else
      val a = px - Math.copySign(front - radius, u)
      val b = py - Math.copySign(side - radius, v)
      val dot = a * vx + b * vy
      val gap = a * a + b * b - radius * radius
      val disc = dot * dot - (vx * vx + vy * vy) * gap
      if dot < 0 && disc > 0 then
        val hit = max(0, gap / (sqrt(disc) - dot))
        consider(hit, (a + vx * hit) / radius, (b + vy * hit) / radius, vx, vy)

  // Physical metres per metre of progress. On a bend the same displacement
  // along the outer rail consumes a larger share of the runner's stride.
  private def scale(i: Int): Double =
    if i == player then campus.get.scale
    else track.fold(1.0)(c => 1 / c.progress(old(i).metres, old(i).lane, 1, 0))

  /** Project the remaining relative displacement onto the supporting plane
    * at impact. Constrain the tangent to the rails and the original speed
    * budget. A lateral-only input cannot turn a shoulder into forward drive.
    */
  private def slide(i: Int): Unit =
    val s = scale(i)
    val k = loss / (nx * nx / (s * s) + ny * ny)
    val tx = dx(i) + nx * k / (s * s)
    val ty = dy(i) + ny * k
    val limit = if i == player then hypot(along(i) * s, across(i)) else 4.2 / (15 * slices)
    val low = max(-limit, .43 - y(i))
    val high = min(limit, width - .43 - y(i))
    var a = tx.max(min(0, along(i))).min(max(0, along(i)))
    var b = ty.max(low).min(high)
    // If a rail or axis constraint cut the normal correction short, the
    // other component has to yield too. Re-sweep before accepting the step.
    val missing = loss - (a - dx(i)) * nx - (b - dy(i)) * ny
    if missing > epsilon then
      if b != ty && abs(nx) > epsilon then a = (a + missing / nx).max(min(0, along(i))).min(max(0, along(i)))
      else if abs(ny) > epsilon then b = (b + missing / ny).max(low).min(high)
    val budget = hypot(along(i) * s, across(i))
    val speed = hypot(a * s, b)
    val factor = if speed > budget then budget / speed else 1.0
    dx(i) = a * factor
    dy(i) = b * factor

  private def move(i: Int): Unit =
    dx(i) = along(i)
    dy(i) = across(i)
    if i == player then
      dx(i) = max(dx(i), -x(i))
      dy(i) = max(.43 - y(i), min(dy(i),width - .43 - y(i)))
      along(i) = dx(i)
      across(i) = dy(i)
    var attempt = 0
    while attempt < 5 do
      time = 1.0
      var j = 0
      while j < count do
        if i != j && active(j) then
          val vx = if j < i then dx(i) - dx(j) else dx(i)
          val vy = if j < i then dy(i) - dy(j) else dy(i)
          sweep(x(i) - x(j), y(i) - y(j), vx, vy)
        j += 1
      if time == 1.0 then return
      contacted(i) = true
      slide(i)
      attempt += 1
    // A wedge with incompatible normals. The starting point is reserved.
    dx(i) = 0
    dy(i) = 0

  private[race] def resolve(tick: Int, length: Double): Vector[Motion] =
    var slice = 0
    while slice < slices do
      if player >= 0 then
        val step = campus.get
        step.propose(x(player), y(player), slice)
        along(player) = step.forward
        across(player) = step.side
        contacted(player) = false
      var i = 0
      while i < count do
        if active(i) then move(i)
        i += 1
      if player >= 0 then
        campus.get.accept(x(player), y(player), dx(player), dy(player), contacted(player))
      i = 0
      while i < count do
        x(i) += dx(i)
        y(i) += dy(i)
        i += 1
      slice += 1
    Vector.tabulate(count) { i =>
      val m = old(i)
      val p = next(i)
      if i == player then campus.get.result(x(i),y(i))
      else if !active(i) then m
      else
        val metres = if contacted(i) then max(0, x(i)) else p.metres
        val lane = if contacted(i) then y(i).max(.43).min(width - .43) else p.lane
        val finish = Option.when(metres >= length) {
          (tick + (length - m.metres) / (metres - m.metres).max(1e-8)) / 15.0
        }
        if !contacted(i) && finish.isEmpty then p
        else
          val ratio = if !contacted(i) then 1.0 else
            val s = scale(i)
            val intended = hypot(along(i) * s, across(i))
            if intended < epsilon then 0.0 else min(1, hypot(dx(i) * s, dy(i)) / intended)
          p.copy(metres = metres.min(length), lane = lane, lateral = (lane - m.lane) * 15,
            speed = p.speed * ratio, actual = p.actual * ratio, finish = finish)
    }
