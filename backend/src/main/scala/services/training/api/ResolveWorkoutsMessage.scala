package services.training.api

import cats.effect.IO
import cats.syntax.all.*
import java.sql.Connection
import services.career.objects.*
import services.catalog.objects.*
import services.skills.api.ShareHintMessage
import services.skills.objects.SkillBook
import services.system.api.APIMessage
import services.training.objects.*
import services.training.objects.apiTypes.{WorkoutChange,WorkoutChanges}
import services.training.utils.TrainingRewards

/** Resolve shared workouts and independent NPC practice from the same pre-turn snapshot.
  * Return changes without writing. The turn coordinator owns all participant writes.
  */
final case class ResolveWorkoutsMessage(data: Catalog, career: Career, runners: Vector[RunnerRecord],
    books: Map[RunnerId, SkillBook], session: Option[TrainingSession], score: Double, racing: Set[RunnerId],
    prior: Vector[Friendship])
    extends APIMessage[WorkoutChanges]:
  def plan(connection: Connection): IO[WorkoutChanges] =
    val group = session.toVector.flatMap(_.participants).sortBy(_.value)
    val assigned = career.plans.flatMap(p => p.activity.map(p.runnerId -> _)).toMap ++
      session.toVector.flatMap(s => group.map(_ -> s.activity))
    val pairs = group.combinations(2).map { ids =>
        prior.find(b => b.lower == ids.head && b.higher == ids.last).getOrElse(Friendship(ids.head,ids.last,0))
      }.toVector
    for
      outcomes <- runners.filter(r => assigned.contains(r.runnerId) && !racing(r.runnerId)).traverse { r =>
        val id = r.runnerId
        val bonds = pairs.filter(b => b.lower == id || b.higher == id)
        val action = TrainingRewards.workout(data,career,session,score,r,assigned(id),bonds)
        val teachers = bonds.filter(b => action.success && b.level + 10 >= 20)
          .map(b => if b.lower == id then b.higher else b.lower)
        teachers.foldLeftM(books(id)) { (book,other) =>
          ShareHintMessage(data,book,books(other)).plan(connection)
        }.map { learned =>
          val hints = learned.hints.filter((k,v) => books(id).hints.getOrElse(k,0) < v).keys.toVector.sortBy(_.value)
          WorkoutChange(TrainingRewards.applyResult(r,action),learned,action.copy(hints = hints))
        }
      }
      changed = pairs.filter(_.level < 100).map(b => b.copy(level = (b.level+10).min(100)))
    yield WorkoutChanges(outcomes,changed)
