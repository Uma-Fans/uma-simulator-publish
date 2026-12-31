package services.race.utils

import services.catalog.objects.*
import scala.math.*

/** Names match the pinned condition dictionary. Parsing a new, unsupported name fails on startup. */
private[race] enum Predicate:
  case accumulatetime, activate_count_middle, all_corner_random, always, bashin_diff_behind,
    bashin_diff_infront, behind_near_lane_time_set1, blocked_front_continuetime,
    blocked_side_continuetime, change_order_onetime, change_order_up_end_after, corner, corner_random,
    course_distance, distance_diff_rate, distance_diff_top, distance_diff_top_float, distance_rate,
    distance_type, furlong, ground_condition, ground_type, hp_per, infront_near_lane_time,
    is_activate_other_skill_detail, is_badstart, is_basis_distance, is_behind_in, is_finalcorner,
    is_finalcorner_laterhalf, is_finalcorner_random, is_last_straight, is_last_straight_onetime,
    is_lastspurt, is_move_lane, is_overtake, is_surrounded, is_used_skill_id, lastspurt,
    near_count, near_infront_count, order, order_rate, overtake_target_time, phase,
    phase_firsthalf_random, phase_firstquarter_random, phase_laterhalf_random, phase_random,
    remain_distance, rotation, running_style, running_style_count_same_rate,
    running_style_count_senko_otherself, season, slope, straight_random,
    temptation_opponent_count_behind, weather

private[race] enum Relation(val symbol: String):
  case Equal extends Relation("==")
  case Different extends Relation("!=")
  case Above extends Relation(">")
  case Below extends Relation("<")
  case AtLeast extends Relation(">=")
  case AtMost extends Relation("<=")

private[race] final case class SkillCondition(
    name: Predicate,
    relation: Relation,
    threshold: Int,
    windows: Vector[Double] = Vector.empty
):
  private[race] def matches(actual: Double, expected: Double): Boolean = relation match
    case Relation.Equal => actual == expected
    case Relation.Different => actual != expected
    case Relation.Above => actual > expected
    case Relation.Below => actual < expected
    case Relation.AtLeast => actual >= expected
    case Relation.AtMost => actual <= expected

  private[race] def accepts(f: RaceFacts, detail: Boolean): Boolean =
    val m = f.runner
    val size = f.field.size
    val history = m.history
    val range = f.track.length
    def flag(test: Boolean): Double = if test then 1 else 0
    val limit = name match
      case Predicate.order_rate => round(size * threshold / 100.0).toInt
      case Predicate.is_used_skill_id => 1
      case _ if name.toString.endsWith("_random") => 1
      case _ => threshold
    val value: Double = name match
      case Predicate.always => 1
      case Predicate.order | Predicate.order_rate => f.order
      case Predicate.running_style => f.entry.style.ordinal + 1
      case Predicate.running_style_count_same_rate => 100.0 * f.setup.entries.count(_.style == f.entry.style) / size
      case Predicate.running_style_count_senko_otherself =>
        f.setup.entries.count(e => e.runnerId != m.runnerId && e.style == Style.PaceChaser)
      case Predicate.rotation => f.track.layout.direction match
        case Direction.Left => 2
        case Direction.Right => 1
        case Direction.Straight => 4
      case Predicate.ground_type => f.track.layout.surface.ordinal + 1
      case Predicate.ground_condition => f.setup.condition.ordinal + 1
      case Predicate.season => f.setup.season
      case Predicate.weather => f.setup.weather
      case Predicate.is_basis_distance => flag(range % 400 == 0)
      case Predicate.course_distance => range
      case Predicate.distance_type => f.track.layout.distance.ordinal + 1
      case Predicate.distance_rate => 100 * m.metres / range
      case Predicate.remain_distance => range - floor(m.metres)
      case Predicate.furlong => floor(m.metres / 200.0)
      case Predicate.phase => f.at.phase.ordinal
      case Predicate.corner => f.at.corner
      case Predicate.slope => if f.at.slope > 0 then 1 else if f.at.slope < 0 then 2 else 0
      case Predicate.is_finalcorner => flag(f.track.finalBend.exists(_.start <= m.metres))
      case Predicate.is_finalcorner_laterhalf => flag(f.track.finalBend.exists(b =>
        m.metres >= (b.start + b.end) * .5 && m.metres < b.end))
      case Predicate.is_last_straight => flag(m.metres >= f.track.lastStraight)
      case Predicate.is_last_straight_onetime => flag(m.metres >= f.track.lastStraight && m.previous < f.track.lastStraight)
      case Predicate.is_lastspurt => flag(m.sprinting)
      case Predicate.lastspurt => m.spurt.fold(0)(_.level)
      case Predicate.accumulatetime => f.tick / 15.0
      case Predicate.hp_per => m.hp * 100 / f.maxHp
      case Predicate.change_order_onetime => f.order - m.rank
      case Predicate.change_order_up_end_after => history.passes
      case Predicate.near_count => f.near
      case Predicate.near_infront_count => f.nearInFront
      case Predicate.distance_diff_top => f.fromFirst
      case Predicate.distance_diff_top_float => f.fromFirst * 10
      case Predicate.distance_diff_rate => f.fromFirst * 100 / max(.001, f.field.head.metres - f.field.last.metres)
      case Predicate.bashin_diff_behind => f.behind.fold(Double.PositiveInfinity)(b => (m.metres - b.metres) / 2.5)
      case Predicate.bashin_diff_infront => f.ahead.fold(Double.PositiveInfinity)(a => (a.metres - m.metres) / 2.5)
      case Predicate.is_behind_in => flag(f.behind.exists(_.lane < m.lane))
      case Predicate.is_surrounded => flag(f.surrounded)
      case Predicate.is_move_lane => if m.lateral < -.001 then 1 else if m.lateral > .001 then 2 else 0
      case Predicate.is_overtake => flag(f.overtake)
      case Predicate.is_badstart => flag(f.delay > .08)
      case Predicate.behind_near_lane_time_set1 => history.closeBehind / 15.0
      case Predicate.infront_near_lane_time => history.closeAhead / 15.0
      case Predicate.blocked_front_continuetime => history.frontTime / 15.0
      case Predicate.blocked_side_continuetime => history.sideTime / 15.0
      case Predicate.overtake_target_time => history.chasing / 15.0
      case Predicate.temptation_opponent_count_behind => f.field.count(o => o.metres < m.metres && o.rushUntil > f.tick)
      case Predicate.activate_count_middle => history.middle
      case Predicate.is_activate_other_skill_detail => flag(detail)
      case Predicate.is_used_skill_id => flag(history.used.keysIterator.exists(_ / 10 == threshold))
      case Predicate.all_corner_random | Predicate.corner_random | Predicate.is_finalcorner_random | Predicate.straight_random | Predicate.phase_random |
          Predicate.phase_firsthalf_random | Predicate.phase_firstquarter_random | Predicate.phase_laterhalf_random =>
        flag(windows.exists(s => m.metres >= s && m.metres < s + 10))
    matches(value, limit)
