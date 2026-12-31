package services.race.utils

import services.catalog.objects.*
import services.race.objects.*

private[race] object RaceInitialization:
  private val styleWit = Vector(1.1, 1, .85, .75, .6, .4, .2, .1)
  private[race] def base(stat: Int): Double = stat.min(1200) + (stat - 1200).max(0) / 2.0

  private[race] def surface(a: Aptitudes, ground: Surface): Grade =
    if ground == Surface.Turf then a.turf else a.dirt

  private[race] def distance(a: Aptitudes, d: Distance): Grade = d match
    case Distance.Sprint => a.sprint
    case Distance.Mile => a.mile
    case Distance.Medium => a.medium
    case Distance.Long => a.long

  private[race] def style(a: Aptitudes, s: Style): Grade = s match
    case Style.FrontRunner => a.frontRunner
    case Style.PaceChaser => a.paceChaser
    case Style.LateSurger => a.lateSurger
    case Style.EndCloser => a.endCloser

  private[race] def adjust(entry: RaceEntry, c: CourseLayout, condition: Condition,
      passive: Map[Int, Double]): Abilities =
    val raw = entry.stats
    val values = Vector(raw.speed, raw.stamina, raw.power, raw.guts, raw.wit).map(base)
    val bonuses = c.thresholds.map { i => math.ceil(values(i - 1) / 300).max(1).min(4) * .05 }
    val speedFactor = 1 + bonuses.sum / bonuses.size.max(1)
    val speedPenalty = if condition == Condition.Heavy then 50 else 0
    val powerPenalty = c.surface match
      case Surface.Turf => if condition == Condition.Firm then 0 else 50
      case Surface.Dirt => if condition == Condition.Good then 50 else 100
    def stat(i: Int, factor: Double = 1, penalty: Int = 0): Double =
      (values(i - 1) * factor + 400 - penalty + passive.getOrElse(i, 0.0)).max(1)
    Abilities(stat(1, speedFactor, speedPenalty), stat(2), stat(3, penalty = powerPenalty),
      stat(4), stat(5, styleWit(style(entry.aptitudes, entry.style).ordinal)),
      surface(entry.aptitudes, c.surface), distance(entry.aptitudes, c.distance))

  private[race] def startDelay(draw: Double, multiplier: Double): Double = .1 * draw * multiplier
