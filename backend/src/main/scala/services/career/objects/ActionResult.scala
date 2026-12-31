package services.career.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class ActionResult(
    runnerId: RunnerId,
    action: ActionKind,
    activity: Option[ActivityKind],
    success: Boolean,
    gains: Stats,
    points: Int,
    energy: Int,
    hints: Vector[SkillId],
    position: Option[Int]
) derives services.system.objects.Wire.Format

object ActionResult:
  given Encoder[ActionResult] = deriveEncoder[ActionResult]
  given Decoder[ActionResult] = deriveDecoder[ActionResult]
