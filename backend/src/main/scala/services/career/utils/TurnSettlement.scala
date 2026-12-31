package services.career.utils

import services.career.objects.*
import services.career.objects.apiTypes.CareerSnapshot
import services.race.objects.RaceResult
import services.skills.objects.SkillBook
import services.skills.objects.apiTypes.PurchaseResult
import services.system.api.RuleViolation
import services.training.objects.TrainingSession
import services.training.objects.apiTypes.WorkoutChanges

/** All decisions use the same pre-turn roster. Nothing here reads or writes a table. */
private[career] object TurnSettlement:
  private[career] def checkedResults(snapshot: CareerSnapshot, events: Vector[RaceResult],
      race: Option[RaceResult], session: Option[TrainingSession]): Either[RuleViolation,Map[RunnerId,RaceResult]] =
    val c = snapshot.career
    val races = events ++ race
    val entries = races.flatMap(e => e.order.map(_.runnerId -> e))
    val results = entries.toMap
    val assignments = c.plans.forall(p =>
      p.courseId.forall(id => results.get(p.runnerId).exists(_.courseId == id)))
    val goals = snapshot.roster.forall { r =>
      snapshot.data.schedules(r.characterId).goals.find(_.turn == c.turn).forall(g =>
        results.get(r.runnerId).exists(_.courseId == g.courseId))
    }
    Either.cond(c.session == session.map(_.id) && c.attempt == race.map(_.attemptId) &&
      races.forall(r => r.order.nonEmpty && snapshot.data.courses.contains(r.courseId)) &&
      results.size == entries.size && results.keySet.subsetOf(snapshot.books.keySet) &&
      race == results.get(c.trainee) && assignments && goals &&
      session.forall(s => !s.participants.exists(results.contains)),
      results, RuleViolation.incompatible("the race and training assignments"))

  private[career] def rewards(snapshot: CareerSnapshot, results: Map[RunnerId,RaceResult],
      workouts: WorkoutChanges): Vector[(PurchaseResult,ActionResult)] =
    val trained = workouts.participants.map(change => change.runner.runnerId -> change).toMap
    snapshot.roster.map { before =>
      val id = before.runnerId
      trained.get(id) match
        case Some(w) => PurchaseResult(w.runner,w.book) -> w.action
        case None =>
          val goal = snapshot.data.schedules(before.characterId).goals.find(_.turn == snapshot.career.turn)
          val (runner,action) = results.get(id) match
            case Some(event) => TurnRewards.finish(before,event,goal)
            case None => TurnRewards.rest(before)
          PurchaseResult(runner,snapshot.books(id)) -> action
    }

  private[career] def changes(snapshot: CareerSnapshot, settled: Vector[PurchaseResult])
      : (Vector[RunnerRecord], Vector[(RunnerId,SkillBook)]) =
    val prior = snapshot.roster.map(r => r.runnerId -> r).toMap
    val runners = settled.collect {
      case PurchaseResult(r,_) if prior(r.runnerId) != r => r
    }
    val books = settled.collect {
      case PurchaseResult(r,book) if snapshot.books(r.runnerId) != book => r.runnerId -> book
    }
    runners -> books
