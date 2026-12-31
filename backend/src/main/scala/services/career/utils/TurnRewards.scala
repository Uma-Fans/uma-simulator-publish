package services.career.utils

import services.career.objects.*
import services.catalog.objects.*
import services.race.objects.{Finish, RaceResult}

private[career] object TurnRewards:
  private val zero = Stats(0,0,0,0,0)

  private[career] def rest(r: RunnerRecord): (RunnerRecord,ActionResult) =
    val energy = (r.energy + 50).min(100)
    r.copy(energy = energy) -> ActionResult(r.runnerId,ActionKind.Rest,None,true,zero,0,
      energy-r.energy,Vector.empty,None)

  private[career] def finish(r: RunnerRecord, result: RaceResult, goal: Option[CareerGoal])
      : (RunnerRecord,ActionResult) =
    val place = result.order.indexWhere(_.runnerId == r.runnerId) + 1
    require(place > 0 && goal.forall(_.courseId == result.courseId), "Runner missed the booked event")
    val success = Finish.crossed(result.order(place - 1)) && place <= goal.fold(1)(_.top)
    val points = 10 + (10 - place).max(0) * 2
    val energy = (r.energy - 15).max(0)
    val goals = r.goals ++ goal.map(g => GoalProgress(g,place,result.attemptId))
    val runner = r.copy(energy = energy, points = r.points + points, goals = goals)
    runner -> ActionResult(r.runnerId,ActionKind.Race,None,success,zero,
      points,energy-r.energy,Vector.empty,Some(place))

  private[career] def nextStatus(trainee: RunnerRecord, turn: Int, race: Option[RaceResult]): CareerStatus =
    trainee.goals.find(_.goal.turn == turn) match
      case Some(g) if g.position > g.goal.top || !race.exists(r =>
          r.attemptId == g.attemptId && r.order.lift(g.position - 1).exists(f =>
            f.runnerId == trainee.runnerId && Finish.crossed(f))) => CareerStatus.Ended
      case Some(g) if g.goal.stage == Stage.Final => CareerStatus.Champion
      case _ => CareerStatus.Exploring
