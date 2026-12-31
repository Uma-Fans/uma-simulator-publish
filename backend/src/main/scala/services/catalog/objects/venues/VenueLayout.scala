package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class VenueLayout(version: Int, units: String, frame: String, unitsPerMetre: Int,
    sprint: SprintVenue, pool: PoolVenue, cycle: CycleVenue, football: FootballVenue, library: LibraryVenue)

object VenueLayout:
  given Encoder[VenueLayout] = deriveEncoder[VenueLayout]
  given Decoder[VenueLayout] = deriveDecoder[VenueLayout]
