package services.race.utils

import services.race.objects.*

private[race] object FinishOrder:
  private[race] def ordered(field: Vector[Motion]): Vector[Motion] =
    field.sortBy(m => (m.finish.getOrElse(Double.PositiveInfinity), -m.metres, m.runnerId.value))

  private[race] def complete(state: RaceState): Boolean =
    state.field.forall(_.finish.nonEmpty) || (state.manualMovement && state.tick >= RaceTrace.MaxTicks)

  private[race] def result(setup: RaceSetup, state: RaceState): RaceResult =
    require(complete(state), "Attempt is still running")
    val order = ordered(state.field).map { m =>
      val used = m.history.used.toVector.sortBy((k, t) => (t,k)).map((k, _) =>
        services.catalog.objects.SkillId(k / 10)).distinct
      // A negative time identifies DNF without inventing a crossing or moving the runner.
      Finish(m.runnerId, m.finish.getOrElse(-1.0), used)
    }
    RaceResult(setup.attemptId, setup.courseId, order, state.tick)
