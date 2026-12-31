package services.npc.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.career.objects.*
import services.npc.objects.*

final case class InvitationRequest(
    careerId: CareerId,
    partnerId: RunnerId,
    activity: ActivityKind,
    facility: String
) derives services.system.objects.Wire.Format

object InvitationRequest:
  given Encoder[InvitationRequest] = deriveEncoder[InvitationRequest]
  given Decoder[InvitationRequest] = deriveDecoder[InvitationRequest]
