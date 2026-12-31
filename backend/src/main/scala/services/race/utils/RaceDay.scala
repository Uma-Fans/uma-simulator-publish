package services.race.utils

import services.career.objects.*
import services.catalog.objects.*
import services.race.objects.*
import services.skills.objects.SkillBook

/** Start grid and field selection use the turn's saved plans. No live state is shared between races. */
private[race] object RaceDay:
  private[race] def select(c: Career, course: CourseLayout, roster: Vector[RunnerRecord]): Vector[RunnerId] =
    val booked = c.plans.filter(_.action == ActionKind.Race)
    val required = booked.filter(_.courseId.contains(course.courseId)).map(_.runnerId)
    val free = roster.filter(r => r.runnerId != c.trainee && !booked.exists(_.runnerId == r.runnerId))
    val fill = free.sortBy { r =>
      val aptitude = RaceInitialization.distance(r.aptitudes, course.distance).ordinal +
        RaceInitialization.surface(r.aptitudes, course.surface).ordinal
      (aptitude, -r.energy, Draw.unit(c.seed, r.runnerId.value, c.turn, course.courseId.value))
    }
    c.trainee +: (required ++ fill.take(8 - required.size).map(_.runnerId))

  private[race] def setup(c: Career, path: CoursePath, id: AttemptId, runners: Vector[RunnerRecord],
      books: Map[RunnerId, SkillBook], style: Option[Style], seed: Long): RaceSetup =
    val entries = runners.map { r =>
      val strategy = if r.runnerId == c.trainee then style.get
        else Style.values.minBy(s => RaceInitialization.style(r.aptitudes, s).ordinal)
      RaceEntry(r.runnerId,r.profileId,strategy,r.stats,r.aptitudes,books(r.runnerId).learned)
    }.sortBy(r => Draw.unit(seed,r.runnerId.value,88))
    val weather = 1 + (Draw.unit(seed,0,74) * 4).toInt
    val conditions = Condition.fromOrdinal((Draw.unit(seed,0,76) * 4).toInt)
    RaceSetup(id,path.courseId,style.map(_ => c.trainee),entries,seed,conditions,weather,
      1 + ((c.turn - 1) / 3) % 4,c.version,path.version,seed,manualMovement = Some(style.isDefined),
      physicsVersion = Some(RaceSetup.Formation))
