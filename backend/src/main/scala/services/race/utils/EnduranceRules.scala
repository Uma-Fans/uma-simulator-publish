package services.race.utils

import scala.math.*
import services.catalog.objects.*
import services.race.objects.*

private[race] object EnduranceRules:
  private val factors = Vector(.95, .89, 1.0, .995)
  private[race] def initial(length: Double, style: Style, stamina: Double): Double =
    length + .8 * factors(style.ordinal) * stamina

  private[race] def rate(speed: Double, base: Double, guts: Double, late: Boolean,
      surface: Surface, condition: Condition, rushed: Boolean = false, downhill: Boolean = false,
      progressive: Boolean = false, effort: Double = 0): Double =
    val fatigue = if late then 1 + 200 / sqrt(600 * guts) else 1.0
    val ground = condition match
      case Condition.Firm | Condition.Good => 1.0
      case Condition.Soft if surface == Surface.Dirt => 1.01
      case _ => 1.02
    // Below a running pace the quadratic turns back up. Join it to zero
    // linearly, so the first steps are cheap and standing still costs nothing.
    val reference = if progressive then speed.max(.70 * base) else speed
    val cost = 20 * pow(reference - base + 12, 2) / 144 * fatigue * ground *
      (if rushed then 1.6 else 1.0) * (if downhill then .4 else 1.0)
    // Late fatigue and the spurt speed already account for most of the cost.
    if progressive then cost * (speed / reference) * (1 + (if late then .04 else .20) * effort)
    else cost

  /** Allocate the remaining HP between cruising and a faster closing segment. */
  private[race] def spurt(track: CourseProgress, entry: RaceEntry, a: Abilities, hp: Double,
      m: Double, setup: RaceSetup, tick: Int): Spurt =
    val maxSpeed = PaceRules.maximum(track.base, entry.style, a)
    val cruise = PaceRules.target(track.base, entry.style, a, Phase.Late)
    val remaining = (track.length - m - 60).max(0)
    def cost(v: Double): Double = rate(v, track.base, a.guts, true, track.layout.surface, setup.condition) / v
    val normal = cost(cruise)
    if hp >= remaining * cost(maxSpeed) then Spurt(m, maxSpeed, 2)
    else if hp <= remaining * normal then Spurt(track.length, cruise, 0)
    else
      val candidates = (0 to ((maxSpeed - cruise) * 10).toInt).map { i =>
        val speed = maxSpeed - .1 * i
        val metres = min(remaining, (hp - normal * remaining) / max(.00001, cost(speed) - normal))
        val time = metres / speed + (remaining - metres) / cruise
        time -> Spurt(m + remaining - metres, speed, 1)
      }.sortBy(_._1)
      candidates.zipWithIndex.find { (_, i) =>
        Draw.unit(setup.seed, entry.runnerId.value, 11 + i, tick) < .15 + .0005 * a.wit
      }.map(_._1._2).getOrElse(candidates.last._2)

  /** V3 prices a metre at base speed consistently across distances. Apply
    * effort once, after contact and independently of temporary speed effects.
    */
  private[race] def tacticalRate(speed: Double, track: CourseProgress, guts: Double, late: Boolean,
      surface: Surface, condition: Condition, rushed: Boolean, downhill: Boolean,
      effort: Double, draft: Double): Double =
    val base = track.base
    val cruise = rate(speed, base, guts, late, surface, condition, rushed, downhill, progressive = true)
    val surcharge = if effort == 0 then 0.0 else if late then .08 else earlySurcharge(track.length)
    // rate() already includes the 1.6 rush multiplier. Before the closing
    // third, add effort to the rush premium instead of multiplying the two.
    val price = if rushed && !late then surcharge / 1.6 else surcharge
    cruise * (.92 * base / 20) * (1 + price * effort * effort) * (1 - .04 * draft)

  // Keep the short sprint price, rise continuously to .84 at the mile, then
  // taper towards .48. A single tactical move need not pay for a full hold.
  private def earlySurcharge(length: Double): Double =
    if length <= 1200 then .32
    else if length < 1600 then .32 + .52 * (length - 1200) / 400
    else .48 + .36 * pow(1600 / length, 3)

  /** Smoothly fade the discretionary boost for prolonged overspending.
    * Measure excess HP against distance covered, allowing 0.91 HP/m before
    * the last third and 2.05 HP/m thereafter. Releasing the button cannot
    * reset this debt. A recovery skill or a saving in the wake can reduce it.
    */
  private def debt(f: RaceFacts, hp: Double): Double =
    val before = min(f.runner.metres, f.track.limits(2))
    val late = f.runner.metres - before
    f.maxHp - hp - .91 * before - 2.05 * late

  private[race] def driveFraction(f: RaceFacts, hp: Double): Double =
    // Short races allow a smaller absolute advance on the closing budget.
    val budget = if f.setup.physics.usesFormation then .70 + .30 * CampusMotion.smooth(1000,1600,f.track.length) else 1.0
    val extra = debt(f,hp) / budget
    // Smoothstep from 180 to 280 excess HP. Use a fixed allowance so that
    // the same short move fits a novice's budget too. Keep all-out sprints
    // up to 1200 m through v5. V6 also prices sustained pushes on sprints.
    val load = ((extra - 180) / 100).max(0).min(1)
    val weight = if f.setup.physics.usesFormation then 1.0 else ((f.track.length - 1200) / 200).max(0).min(1)
    1 - weight * load * load * (3 - 2 * load)

  // A brief pass draws on the reserve. Releasing the pedal cannot clear
  // accumulated spending, nor does a free temporary skill count as effort.
  private[race] def campusPrice(f: RaceFacts, m: Motion): Double =
    if f.at.phase.ordinal >= 2 then .08
    else
      val weight = if f.setup.physics.usesFormation then 1.0 else ((f.track.length - 1200) / 200).max(0).min(1)
      val sustained = .70 * CampusMotion.smooth(4,9,m.pushSeconds)
      val factor = 1 + weight * min(.55,-.40 + .70 * CampusMotion.smooth(55,135,debt(f,m.hp)) + sustained)
      val base = earlySurcharge(f.track.length)
      // Floor the sprint price only below a mile. Distance events
      // retain the v5 taper so that a brief pass remains affordable.
      val price = if f.setup.physics.usesFormation && f.track.length < 1600 then max(.68,base) else base
      price * factor / (if m.rushUntil > f.tick then 1.6 else 1.0)

  /** Only the nearest moving runner in the wake contributes. A stopped,
    * reversing or side-stepping runner cannot generate or harvest a wake.
    */
  private[race] def draft(f: RaceFacts): Double =
    val m = f.runner
    if m.actual < 5 || m.metres <= m.previous then 0.0
    else
      f.field.reverseIterator.find { o =>
        val gap = o.metres - m.metres
        o.finish.isEmpty && gap >= 1.5 && gap < 5 && abs(o.lane - m.lane) < .8 &&
          o.actual >= 5 && o.metres > o.previous
      }.fold(0.0) { o =>
        val gap = o.metres - m.metres
        min(1.0, (5 - gap) / 2) * (1 - abs(o.lane - m.lane) / .8)
      }

  /** Estimate the longest affordable closing run. Sample the remaining
    * terrain in 25 m sections at the current lane. Do not count a future
    * random downhill roll, heal or slipstream as guaranteed savings.
    */
  private[race] def tacticalSpurt(f: RaceFacts, a: Abilities, hp: Double): Spurt =
    val track = f.track
    val base = track.base
    val m = f.runner
    val normal = PaceRules.target(base, f.entry.style, a, Phase.Late)
    val maximum = PaceRules.maximum(base, f.entry.style, a)
    // NPCs already wait for the affordable start below. A player may push
    // before it, so budget the extra peak speed at the time of commitment.
    val drive = if f.setup.controlled.contains(m.runnerId) then driveFraction(f, hp) else 1.0
    val campus = f.setup.physics.usesCampusMotion && f.setup.controlled.contains(f.runner.runnerId)
    val peak = if campus then normal + CampusMotion.boost(normal,maximum) * drive
      else if drive == 1 then maximum else normal + (maximum - normal) * drive
    var station = m.metres
    var normalCost = 0.0
    var sprintCost = 0.0
    while station < track.length do
      val span = min(25.0, track.length - station)
      val mid = station + span * .5
      val at = track.at(mid)
      val distance = span / track.progress(mid, m.lane, 1, 0)
      val terrain = -max(0, at.slope) * 200 / a.power
      def segment(e: Double): Double =
        val target = if campus then normal + .045 + (peak - normal) * e
          else PaceRules.tacticalTarget(normal, Some(peak), e)
        val v = max(1.0, target + terrain)
        distance / v * tacticalRate(v, track, a.guts, true, at.surface, f.setup.condition, false, false, e, 0)
      normalCost += segment(0)
      sprintCost += segment(1)
      station += span
    val fraction = ((hp - normalCost) / max(.0001, sprintCost - normalCost)).max(0).min(1)
    val start = track.length - fraction * (track.length - m.metres)
    Spurt(start, peak, if fraction >= 1 then 2 else if fraction > 0 then 1 else 0)
