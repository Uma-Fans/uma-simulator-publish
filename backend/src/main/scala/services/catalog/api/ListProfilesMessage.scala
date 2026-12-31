package services.catalog.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.apiTypes.ProfileList
import services.catalog.utils.ProfileListing
import services.system.api.NoRequestMessage

/** Current starting choices, independent of installed models. */
final case class ListProfilesMessage() extends NoRequestMessage[ProfileList]:
  def plan(connection: Connection): IO[ProfileList] =
    ReadCatalogMessage().plan(connection).map(ProfileListing.forCatalog)
