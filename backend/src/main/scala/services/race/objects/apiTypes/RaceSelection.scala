package services.race.objects.apiTypes

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}
import services.career.objects.RunnerId
import services.career.objects.apiTypes.CareerSnapshot
import services.catalog.objects.CoursePath

final case class RaceSelection(snapshot: CareerSnapshot, path: CoursePath, field: Vector[RunnerId])

object RaceSelection:
  given Encoder[RaceSelection] = deriveEncoder[RaceSelection]
  given Decoder[RaceSelection] = deriveDecoder[RaceSelection]
