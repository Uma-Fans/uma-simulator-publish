package services.catalog.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.apiTypes.ProfileList
import services.catalog.utils.ProfileListing
import services.system.api.APIMessage

/** Public names, profile options and layout versions matching an older career. */
final case class ListArchivedProfilesMessage(catalogVersion: String) extends APIMessage[ProfileList]:
  def plan(connection: Connection): IO[ProfileList] =
    PinnedCatalogMessage(catalogVersion).plan(connection).map(ProfileListing.forCatalog)
