package services.career.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.skills.objects.*
import services.npc.objects.NpcPlan

final case class RunnerState(
    record: RunnerRecord,
    skills: SkillBook,
    goal: Option[CareerGoal],
    friendship: Int,
    plan: Option[NpcPlan]
) derives services.system.objects.Wire.Format

object RunnerState:
  given Encoder[RunnerState] = deriveEncoder[RunnerState]
  given Decoder[RunnerState] = deriveDecoder[RunnerState]
