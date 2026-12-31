package services.npc.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.{ActivityKind, CourseId}
import services.career.objects.{ActionKind, RunnerId}

final case class NpcPlan private (
    runnerId: RunnerId,
    action: ActionKind,
    activity: Option[ActivityKind],
    courseId: Option[CourseId],
    reason: DecisionReason
) derives services.system.objects.Wire.Format

object NpcPlan:
  private[npc] def apply(id: RunnerId, choice: PlannedAction): NpcPlan = choice match
    case PlannedAction.Rest =>
      NpcPlan(id,ActionKind.Rest,None,None,DecisionReason.Recovering)
    case PlannedAction.Train(kind) =>
      NpcPlan(id,ActionKind.Train,Some(kind),None,DecisionReason.Available)
    case PlannedAction.Race(course) =>
      NpcPlan(id,ActionKind.Race,None,Some(course),DecisionReason.RaceEntry)

  private def canonical(plan: NpcPlan): Boolean =
    val action = plan.action match
      case ActionKind.Rest => Some(PlannedAction.Rest)
      case ActionKind.Train => plan.activity.map(PlannedAction.Train.apply)
      case ActionKind.Race => plan.courseId.map(PlannedAction.Race.apply)
    action.exists(choice => NpcPlan(plan.runnerId,choice) == plan)

  given Encoder[NpcPlan] = deriveEncoder[NpcPlan]
  given Decoder[NpcPlan] = deriveDecoder[NpcPlan].ensure(canonical, "Inconsistent NPC plan")
