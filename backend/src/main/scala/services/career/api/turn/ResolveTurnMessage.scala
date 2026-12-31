package services.career.api.turn

import cats.effect.IO
import cats.syntax.all.*
import java.sql.Connection
import services.career.api.state.SaveCareerMessage
import services.career.objects.*
import services.career.objects.apiTypes.CareerSnapshot
import services.career.tables.RunnerTable.RunnerTable
import services.career.utils.{TurnRewards,TurnSettlement}
import services.npc.api.PlanNpcTurnMessage
import services.race.objects.RaceResult
import services.skills.api.NpcPurchaseMessage
import services.skills.tables.SkillBookTable.SkillBookTable
import services.system.api.{APIMessage,RuleViolation}
import services.training.api.ResolveWorkoutsMessage
import services.training.objects.WorkoutResult
import services.training.tables.FriendshipTable.FriendshipTable

/** One atomic career transition. Resolve each runner exactly once and save plans for the next turn.
  * All input is internal. The outer action owns the transaction and the authorization check.
  */
final case class ResolveTurnMessage(snapshot: CareerSnapshot, events: Vector[RaceResult],
    race: Option[RaceResult] = None, workout: Option[WorkoutResult] = None)
    extends APIMessage[Career]:
  def plan(connection: Connection): IO[Career] =
    val c = snapshot.career
    val data = snapshot.data
    val roster = snapshot.roster
    val books = snapshot.books
    val session = workout.map(_.session)
    val score = workout.fold(.5)(_.report.score)
    for
      results <- IO.fromEither(TurnSettlement.checkedResults(snapshot,events,race,session))
      bonds <- FriendshipTable.all(connection,c.id)
      workouts <- ResolveWorkoutsMessage(data,c,roster,books,session,score,results.keySet,bonds).plan(connection)
      (rewards,actions) = TurnSettlement.rewards(snapshot,results,workouts).unzip
      settled <- rewards.traverse { reward =>
        if reward.runner.runnerId == c.trainee then IO.pure(reward)
        else NpcPurchaseMessage(data,reward.runner,reward.book).plan(connection)
      }
      runners = settled.map(_.runner)
      trainee <- IO.fromOption(runners.find(_.runnerId == c.trainee))(RuleViolation.incompatible("the trainee"))
      (changedRunners,changedBooks) = TurnSettlement.changes(snapshot,settled)
      _ <- RunnerTable.saveAll(connection,c.id,changedRunners)
      _ <- SkillBookTable.saveAll(connection,c.id,changedBooks)
      _ <- FriendshipTable.saveAll(connection,c.id,workouts.bonds)
      status = TurnRewards.nextStatus(trainee,c.turn,race)
      nextTurn = if status == CareerStatus.Exploring then c.turn + 1 else c.turn
      plans <- if status == CareerStatus.Exploring then
        PlanNpcTurnMessage(data,runners,c.trainee,nextTurn,c.seed).plan(connection) else IO.pure(Vector.empty)
      result = TurnResult(c.turn,actions,race,events,workout.map(_.report))
      next <- SaveCareerMessage(c.copy(turn = nextTurn, status = status, plans = plans,
        session = None, attempt = None, latest = Some(result))).plan(connection)
    yield next
