package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class AppliedInput(
    tick: Int,
    input: RaceInput,
    startManual: Option[Boolean] = None,
    hardStop: Option[Boolean] = None
)

object AppliedInput:
  given Encoder[AppliedInput] = deriveEncoder[AppliedInput].mapJsonObject { obj =>
    if obj("hardStop").exists(_.isNull) then obj.remove("hardStop") else obj
  }
  given Decoder[AppliedInput] = deriveDecoder[AppliedInput]
