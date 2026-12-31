package services.race.utils

import scala.math.abs
import services.race.objects.*

/** Observations from the same pre-step field for every runner. The field is finish/rank ordered. */
private[race] final class RaceFacts(val setup: RaceSetup, val track: CourseProgress,
    val entry: RaceEntry, val field: Vector[Motion], val order: Int, val tick: Int,
    val maxHp: Double, val delay: Double):
  val runner: Motion = field(order - 1)
  val at: RaceConditions = track.at(runner.metres)
  lazy val fromFirst: Double = field.head.metres - runner.metres
  lazy val ahead: Option[Motion] = field.lift(order - 2)
  lazy val behind: Option[Motion] = field.lift(order)
  private def gap(o: Motion): Double = o.metres - runner.metres
  private def lateral(o: Motion): Double = abs(o.lane - runner.lane)
  private def present(o: Motion): Boolean = o.runnerId != entry.runnerId && o.finish.isEmpty
  lazy val near: Int = field.count(o => present(o) && abs(gap(o)) < 3 && lateral(o) < 1.875)
  lazy val nearInFront: Int = field.count(o => present(o) && gap(o) > 0 && gap(o) <= 2.5)
  lazy val surrounded: Boolean =
    field.exists(o => present(o) && abs(gap(o)) < 1.5 && o.lane > runner.lane && lateral(o) < 1.875) &&
      field.exists(o => present(o) && gap(o) > 0 && gap(o) < 3 && lateral(o) < .9375) &&
      field.exists(o => present(o) && gap(o) < 0 && gap(o) > -3 && lateral(o) < .9375)
  lazy val front: Option[Motion] =
    field.reverseIterator.find(o => present(o) && gap(o) > 0 && gap(o) < 2 &&
      lateral(o) <= (.75 - .225 * gap(o)) * .625)
  lazy val side: Boolean = field.exists(o => present(o) && abs(gap(o)) < 1.05 && lateral(o) < 1.25)
  lazy val vision: Double =
    20 + runner.effects.iterator.filter(e => e.kind == 8 && e.expires > tick).map(_.value).sum
  lazy val overtake: Boolean =
    field.exists(o => present(o) && gap(o) > 0 && gap(o) <= vision &&
      lateral(o) <= (gap(o) / vision * 11.5 + 2) * .3125 && runner.actual > o.actual)

  private[race] def updateHistory: SkillHistory =
    val h = runner.history
    def count(b: Boolean, n: Int): Int = if b then n + 1 else 0
    def close(other: Option[Motion]): Boolean =
      runner.rank == order && other.exists(o => abs(gap(o)) < 2.5 && lateral(o) < .625)
    h.copy(
      passes = h.passes + (if at.phase.ordinal >= 2 then (runner.rank - order).max(0) else 0),
      frontTime = count(front.nonEmpty, h.frontTime),
      sideTime = count(side, h.sideTime),
      closeAhead = count(close(ahead), h.closeAhead),
      closeBehind = count(close(behind), h.closeBehind),
      chasing = count(overtake, h.chasing)
    )
