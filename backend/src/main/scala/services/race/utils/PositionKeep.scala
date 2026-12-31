package services.race.utils

import scala.math.*
import services.catalog.objects.Style
import services.race.objects.*

private[race] object PositionKeep:
  private[race] val cruise = .97

/** A moving pack reference, not four independent speed multipliers. Distances
  * are measured along the course. Only target speed changes, never rank,
  * progress or lateral velocity. All members read the same pre-step field.
  */
private[race] final class PositionKeep(setup: RaceSetup, track: CourseProgress):
  private val groups = Style.values.map(s => setup.entries.count(_.style == s))
  private val gaps =
    // Compress adjacent groups on short races. A slower early race bunches
    // the field before the turn, a faster one stretches it out.
    val rhythm = .77 + .35 * Draw.unit(setup.seed,0,56)
    val closing = Array(0.0,.00275,.0059,.00655)
    val offsets = new Array[Double](groups.length)
    var previous = -1
    for i <- groups.indices if groups(i) > 0 do
      if previous >= 0 then
        val room = 1.25 + .42 * (groups(previous) + groups(i) - 2) +
          (if previous == 0 then .35 else 0)
        val spread = rhythm * track.length * (closing(i) - closing(previous))
        offsets(i) = offsets(previous) + max(room,spread)
      previous = i
    offsets

  private[race] def observe(field: Vector[RaceFacts]): Array[Double] =
    val distances = new Array[Double](field.size)
    if field.size == 1 || field.last.at.phase.ordinal >= 2 then return distances
    // Open the gaps through the launch rather than braking from the stalls.
    val metres = field(field.size / 2).runner.metres
    val launch = CampusMotion.smooth(0,75,metres)
    val opened = launch * (.95 + .05 * CampusMotion.smooth(75,track.length * .55,metres))
    val order = new Array[Int](groups.length)
    var total = 0.0
    var count = 0
    var i = 0
    while i < field.size do
      val f = field(i)
      val m = f.runner
      val style = f.entry.style.ordinal
      // NPCs naturally fan out within a running style. A human has no
      // automated passing lane and aims near the centre of the group.
      val stagger = if setup.controlled.contains(m.runnerId) then -.15 * (groups(style) - 1)
        else (order(style) - (groups(style) - 1) * .5) * .84
      order(style) += 1
      val equivalent = m.metres + opened * gaps(style) + launch * stagger
      distances(i) = equivalent
      // A human stopping, reversing or pushing cannot tow the entire pack.
      if !setup.controlled.contains(m.runnerId) then
        total += equivalent
        count += 1
      i += 1
    val reference = total / count
    i = 0
    while i < field.size do
      val f = field(i)
      val m = f.runner
      val error = reference - distances(i)
      val settle = signum(error) * max(0,abs(error) - .18) * .80
      // A runner drifting behind on a bend may spend real effort matching
      // the pack. The extra arc still counts in both movement and HP.
      val bend = min(1.6,track.base * (track.scale(m.metres,m.lane) - 1)) *
        CampusMotion.smooth(-.2,.65,error)
      val yieldPace = if m.history.frontTime >= 36 then -2.0 else if m.history.frontTime > 0 then -.55 else 0.0
      distances(i) = if f.at.phase.ordinal >= 2 then 0.0
        else (settle + bend + yieldPace + (if m.rushUntil > f.tick then .45 else 0)).max(-2.4).min(2.4)
      i += 1
    distances
