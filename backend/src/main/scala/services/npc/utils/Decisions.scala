package services.npc.utils

import services.career.objects.*
import services.catalog.objects.*
import services.npc.objects.*
import scala.util.hashing.MurmurHash3

/** Preferences are catalog values. Progress and energy belong exclusively to the runner. */
private[npc] object Decisions:
  private[npc] def choice(r: RunnerRecord, schedule: Schedule, data: Catalog, turn: Int, seed: Long): PlannedAction =
    val next = schedule.goals.find(_.turn >= turn)
    val pref = schedule.preferences
    val raceTomorrow = next.exists(_.turn == turn + 1)
    next match
      case Some(g) if g.turn == turn =>
        PlannedAction.Race(g.courseId)
      case _ if r.energy < pref.recovery || (raceTomorrow && r.energy < 60) =>
        PlannedAction.Rest
      case _ =>
        val distance = next.map(g => data.courses(g.courseId).distance)
        val needsStamina = distance.exists(d => d == Distance.Long || d == Distance.Medium)
        val stats = r.stats
        val scores = Vector(
          ActivityKind.Sprint -> (145 - stats.speed / 2 + (if needsStamina then 0 else 27)),
          ActivityKind.Football -> (136 - stats.power / 2),
          ActivityKind.Swimming -> (128 - stats.stamina / 2 + (if needsStamina then 40 else 0)),
          ActivityKind.Cycling -> (119 - stats.guts / 2),
          ActivityKind.Study -> (128 - stats.wit / 2 + (if r.energy < 50 then 22 else 0))
        )
        val best = scores.maxBy { (kind, base) =>
          val mix = MurmurHash3.stringHash(s"$seed/$turn/${r.runnerId.value}/$kind")
          base + (if pref.focus == kind then 25 else 0) + Math.floorMod(mix, 65)
        }._1
        PlannedAction.Train(best)

  private[npc] def invitation(plan: NpcPlan, schedule: Schedule, turn: Int, activity: ActivityKind,
      friendship: Int): DecisionReason =
    if plan.action == ActionKind.Race then DecisionReason.RaceEntry
    else if plan.action == ActionKind.Rest then DecisionReason.Recovering
    else if plan.activity.contains(activity) then DecisionReason.SharedGoal
    else if schedule.goals.exists(_.turn == turn + 1) then DecisionReason.RaceTomorrow
    else if schedule.preferences.focus == activity || schedule.preferences.social + friendship >= 60 then
      DecisionReason.Available
    else DecisionReason.OtherInterest

  private[npc] def plans(data: Catalog, runners: Vector[RunnerRecord], trainee: RunnerId,
      turn: Int, seed: Long): Vector[NpcPlan] =
    val base = runners.sortBy(_.runnerId.value)
      .map(r => NpcPlan(r.runnerId,choice(r, data.schedules(r.characterId), data, turn, seed)))
    val events = base.flatMap(_.courseId).distinct.sortBy(_.value)
    // Reserve at least one opponent for any solitary required entrant.
    val assigned = events.foldLeft(base) { (plans, course) =>
      if plans.count(_.courseId.contains(course)) > 1 then plans
      else
        val free = plans.filter(p => p.runnerId != trainee && p.action != ActionKind.Race)
        val chosen = free.maxBy(p => runners.find(_.runnerId == p.runnerId).get.energy)
        plans.map(p => if p == chosen then NpcPlan(p.runnerId,PlannedAction.Race(course)) else p)
    }
    assigned.filterNot(_.runnerId == trainee)
