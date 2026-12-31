package services.catalog.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.venues.VenueCatalog
import services.catalog.utils.VenueLoader
import services.system.api.NoRequestMessage

/** Internal immutable layouts, independent of the pinned balance catalog and wire version. */
final case class ReadVenuesMessage() extends NoRequestMessage[VenueCatalog]:
  def plan(connection: Connection): IO[VenueCatalog] = IO.blocking(VenueLoader.catalog)
