package services.training.utils

import io.circe.parser
import services.catalog.objects.ActivityKind
import services.catalog.objects.venues.VenueCatalog
import services.system.api.RuleViolation
import services.training.objects.*

private[training] object StoredWorkout:
  private[training] def decode(raw: String, venues: VenueCatalog, storedLayout: Int): TrainingSession =
    val session = parser.decode[TrainingSession](raw).fold(_ => incompatible(),identity)
    if session.version != Drills.Version || session.layoutVersion != storedLayout ||
        session.priorGrades.exists(g => !g.isFinite || g < 0 || g > 1) then incompatible()
    val layout = venues.layouts.getOrElse(storedLayout,incompatible())
    val drills = Drills(layout)
    val validSamples = session.samples.zipWithIndex.forall { (sample,index) =>
      session.targets.lift(session.priorGrades.size + index).exists { target =>
        Drills.validTrace(sample) && drills.objectId(target,sample.book).contains(sample.objectId)
      }
    }
    val validAnswers = if session.activity == ActivityKind.Study && session.mode == TrainingMode.Manual then
      session.answers.size == session.targets.size && session.answers.zip(session.targets).forall { (choice,target) =>
        target.books.indices.contains(choice)
      }
    else session.answers.isEmpty
    if Drills.progress(session) > session.targets.size || !FieldCourses.matches(session,layout) ||
        !validSamples || !validAnswers then incompatible()
    session

  private def incompatible(): Nothing =
    throw RuleViolation.incompatible("the saved campus targets")
