package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class LibraryVenue(entrance: VenueMark, aisleX: Double, markerToleranceMm: Int, heightTolerance: Double,
    contact: Double, reachPadding: Double, shelves: Vector[VenueMark], motion: MotionLimits)

object LibraryVenue:
  given Encoder[LibraryVenue] = deriveEncoder[LibraryVenue]
  given Decoder[LibraryVenue] = deriveDecoder[LibraryVenue]
