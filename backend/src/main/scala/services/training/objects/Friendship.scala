package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*

final case class Friendship(
    lower: RunnerId,
    higher: RunnerId,
    level: Int
)

object Friendship:
  given Encoder[Friendship] = deriveEncoder[Friendship]
  given Decoder[Friendship] = deriveDecoder[Friendship]
