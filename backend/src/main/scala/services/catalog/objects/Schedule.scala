package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class Schedule(
    characterId: CharacterId,
    preferences: NpcPreferences,
    goals: Vector[CareerGoal]
)

object Schedule:
  given Encoder[Schedule] = deriveEncoder[Schedule]
  given Decoder[Schedule] = deriveDecoder[Schedule]
