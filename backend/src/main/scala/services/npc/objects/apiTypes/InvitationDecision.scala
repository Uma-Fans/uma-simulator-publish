package services.npc.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.npc.objects.*

final case class InvitationDecision(
    partnerId: RunnerId,
    accepted: Boolean,
    reason: DecisionReason
) derives services.system.objects.Wire.Format

object InvitationDecision:
  given Encoder[InvitationDecision] = deriveEncoder[InvitationDecision]
  given Decoder[InvitationDecision] = deriveDecoder[InvitationDecision]
