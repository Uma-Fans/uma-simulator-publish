package services.career.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.account.objects.UserId
import services.training.objects.*
import services.race.objects.*
import services.npc.objects.NpcPlan

final case class Career(
    id: CareerId,
    owner: UserId,
    trainee: RunnerId,
    turn: Int,
    status: CareerStatus,
    revision: Int,
    retries: Int,
    version: String,
    rules: Int,
    seed: Long,
    plans: Vector[NpcPlan],
    session: Option[TrainingId],
    attempt: Option[AttemptId],
    latest: Option[TurnResult]
)

object Career:
  given Encoder[Career] = deriveEncoder[Career]
  given Decoder[Career] = deriveDecoder[Career]
