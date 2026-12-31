package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class Stats(
    speed: Int,
    stamina: Int,
    power: Int,
    guts: Int,
    wit: Int
) derives services.system.objects.Wire.Format

object Stats:
  given Encoder[Stats] = deriveEncoder[Stats]
  given Decoder[Stats] = deriveDecoder[Stats]
