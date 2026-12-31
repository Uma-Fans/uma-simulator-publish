package services.race.utils

import scala.math.*
import services.catalog.objects.Style
import services.race.objects.*

/** NPCs choose their pace and lane. The player supplies a movement vector in track axes. */
private[race] object RaceTactics:
  private[race] def choose(f: RaceFacts): RunnerIntent =
    val m = f.runner
    val leaders = f.field.filter(o => o.metres > m.metres && o.finish.isEmpty && o.metres - m.metres < f.vision)
    val nearest = leaders.reverseIterator.find(o => abs(o.lane - m.lane) < .86)
    def clear(to: Double): Boolean =
      to >= .42 && to < f.track.path.width - .42 && !f.field.exists(o => o.runnerId != m.runnerId &&
        o.finish.isEmpty && abs(o.lane - to) < .78 && o.metres - m.metres < 6 && m.metres - o.metres < 1.5)
    val pressure = m.rushUntil > f.tick
    val closing = m.spurt.exists(sp => m.metres >= sp.at && sp.level > 0)
    val passing = nearest.exists(o => o.metres - m.metres < 3.5 &&
      (o.actual < m.actual + .5 || f.front.isDefined || closing))
    val steering =
      if passing then
        if clear(m.lane - 1.25) then -1.0
        else if clear(m.lane + 1.25) then 1.0
        else 0.0
      else if m.lane > 1.1 && clear(m.lane - .8) && !f.side && f.at.corner != 0 then -.45
      else 0.0
    val expected = 1 + f.entry.style.ordinal * (f.field.size - 1) / 4
    val pace =
      if pressure || closing then .35
      else if f.at.phase.ordinal <= 1 && f.order < expected then -.2
      else if f.fromFirst > 7 + 3 * expected then .32
      else .05
    RunnerIntent(pace, steering, if closing then .45 else 0.0)

  private val window = 12
  private val pitch = 1.12
  private val edge = .55
  private val tolerance = .03
  private val idle = RunnerIntent(0, 0, 0)

  /** V3. All competitors see the same pre-step field. The finish/rank order
    * (ties by runner ID) resolves competing reservations, without moving any
    * bodies. The player is never assigned an automatic lane.
    */
  private[race] def tactical(facts: Vector[RaceFacts]): Vector[RunnerIntent] =
    val targets = facts.map(_.runner.lane).toArray
    facts.map { f =>
      val m = f.runner
      if m.finish.nonEmpty || f.setup.controlled.contains(m.runnerId) then idle
      else
        val target = destination(f, targets)
        targets(f.order - 1) = target
        val distance = target - m.lane
        // Ease off early enough to stop on the slot even at the 4.2 m/s cap.
        val steering = if abs(distance) <= tolerance then 0.0 else (distance * 2.4).max(-.85).min(.85)
        val expected = 1 + f.entry.style.ordinal * (f.field.size - 1) / 4
        val pace =
          if f.setup.physics.usesFormation && f.at.phase.ordinal <= 1 then .05
          else if steering == 0 && f.setup.physics.usesCampusMotion && m.history.frontTime >= 4 * window &&
              f.front.nonEmpty then -1.4 // open a passing gap after a sustained, boxed-in follow
          else if steering == 0 && f.front.nonEmpty then -.55 // yield a stride and try the next opening
          else if m.rushUntil > f.tick then .35
          else if f.at.phase.ordinal <= 1 && f.order < expected then -.20
          else if f.fromFirst > 7 + 3 * expected then .25
          else .05
        RunnerIntent(pace, steering, 0)
    }

  /** Slots line up with the nine starting stalls. A moving runner is committed
    * to the next slot in its resolved direction until the next decision. The
    * slot and actual lateral velocity suffice to recover that target even on
    * replay. Contact can cancel the move, but cannot trigger a rapid reversal.
    */
  private def destination(f: RaceFacts, targets: Array[Double]): Double =
    val m = f.runner
    val y = m.lane
    if f.tick < 8 || f.track.length - m.metres < 4 then return y
    val width = f.track.path.width
    val middle = width * .5
    val slot = (y - middle) / pitch
    def lane(i: Double): Double = (middle + i * pitch).max(edge).min(width - edge)
    if (f.tick - 8) % window != 0 then
      if m.lateral == 0 || abs(y - lane(round(slot).toDouble)) <= tolerance then return y
      return lane(if m.lateral < 0 then floor(slot) else ceil(slot))

    val speed = max(m.actual, f.track.base * .8)
    val bend = bendSeconds(f, speed)
    // Preferred clearance from the rail and willingness to leave a pocket.
    // Closers start looking for an outside exit before the final straight.
    val late = f.at.phase.ordinal >= 2
    val (rail, exit) = f.entry.style match
      case Style.FrontRunner => (.55, .0)
      case Style.PaceChaser => (1.15, .02)
      case Style.LateSurger => (1.70, .08)
      case Style.EndCloser => (2.25, .12)
    val home = m.metres >= f.track.lastStraight && late
    val gather = if home then 0.0 else if late then .012 else .045
    // Predict when to pass using measured speed. The speed floor used for
    // curve look-ahead would otherwise turn every slow launch into a pass.
    val closing = late || m.sprinting
    def passGap(o: Motion): Double =
      val gain = m.actual - o.actual
      val opening = if closing then 2 + 4 * (gain + .5).max(0).min(1) else 2.0
      // Before the release, a small speed advantage may just be the pack
      // controller closing a gap. Avoid breaking out for a momentary gain.
      val chase = if f.setup.physics.usesFormation && !closing then max(0,gain - .35) else max(0,gain)
      max(opening, 1.5 + chase * 4)
    // An earlier runner who is already leaving this lane need not be dodged.
    var j = f.order - 2
    var passing = false
    while j >= 0 && !passing do
      val o = f.field(j)
      val gap = o.metres - m.metres
      passing = o.finish.isEmpty && gap > 0 && gap <= f.vision &&
        abs(targets(j) - y) < .85 && gap < passGap(o)
      j -= 1
    val outside = passing && (closing || y < 1.1)
    val queued = f.setup.physics.usesInertialContact && m.history.frontTime >= window
    def score(to: Double): Double =
      val delta = to - y
      var penalty = abs(delta) * .018 + delta * bend + max(0, to - rail) * gather
      if outside && delta > 0 then penalty -= exit
      if delta * m.lateral < 0 then penalty += .12
      var i = 0
      while i < f.field.size do
        val o = f.field(i)
        if i != f.order - 1 && o.finish.isEmpty then
          val gap = o.metres - m.metres
          val lateral = abs(targets(i) - to)
          if delta != 0 && unsafe(m, to, o, targets(i), queued) then return Double.PositiveInfinity
          if gap > 0 && gap <= f.vision && lateral < .85 then
            val need = passGap(o)
            val blocked = gap < need
            if blocked then penalty += .32 + (need - gap) / speed
            // After launch, charge for merging even when both lanes are
            // boxed in. A small lead change can otherwise reverse the
            // decision every 12 ticks. Never reward a blocked wake.
            if delta != 0 && gap < need + 2 && (!blocked || f.at.phase != Phase.Early) then
              penalty += .16
            else if !blocked && gap <= 5 && !closing then penalty -= .035
        i += 1
      penalty
    val inside = lane(ceil(slot - tolerance / pitch) - 1)
    val outer = lane(floor(slot + tolerance / pitch) + 1)
    var best = y
    var cost = score(y)
    if inside < y - tolerance then
      val next = score(inside)
      if next < cost then
        best = inside
        cost = next
    if passing && outer > y + tolerance && score(outer) < cost then best = outer
    best

  /** Seconds saved per metre of inward travel in the next four seconds.
    * Geometry can turn before a logical corner, especially on later laps.
    */
  private def bendSeconds(f: RaceFacts, speed: Double): Double =
    val points = f.track.path.points
    val start = f.runner.metres
    val end = min(f.track.length, start + speed * 4)
    var i = 0
    var hi = points.size - 1
    while hi - i > 1 do
      val mid = (i + hi) / 2
      if points(mid).metres <= start then i = mid else hi = mid
    var angle = 0.0
    while i + 1 < points.size && points(i).metres < end do
      val p = points(i)
      angle += abs(p.curvature) * (min(end, points(i + 1).metres) - max(start, p.metres))
      i += 1
    angle / speed

  /** Sweep both paths, including prior reservations. A runner already boxed in
    * can always move away from the obstruction. Physical contact is still
    * resolved by LaneRules every tick.
    */
  private def unsafe(m: Motion, to: Double, o: Motion, other: Double, queued: Boolean): Boolean =
    val start = o.lane - m.lane
    val end = other - to
    // Two runners settled on the same slot can differ by millimetres.
    // After a full decision window, leaving a steady leader's wake is
    // separation even if that tiny offset changes sign. Other reservations
    // and the physical sweep still protect the destination and the path.
    if queued && abs(start) <= tolerance && abs(end) >= .78 && abs(o.lane - other) <= tolerance &&
        o.metres > m.metres && o.metres - m.metres < 2 then return false
    if start * end >= 0 && (abs(end) >= .78 || abs(end) >= abs(start)) then return false
    // A typical shift takes 0.6 s. Intersect the interval of lateral
    // overlap with the longitudinal sweep, holding the slot out to 1 s.
    val a = .6 * (-.78 - start) / (end - start)
    val b = .6 * (.78 - start) / (end - start)
    val enter = max(0, min(a,b))
    val leave = if abs(end) < .78 then 1.0 else min(.6, max(a,b))
    val gap = o.metres - m.metres
    val relative = ((o.metres - o.previous) - (m.metres - m.previous)) * 15
    val near = gap + enter * relative
    val far = gap + leave * relative
    enter <= leave && min(near,far) < .9 && max(near,far) > -.9
