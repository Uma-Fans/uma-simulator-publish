package services.skills.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.{Catalog, ProfileId}
import services.skills.objects.{SkillBook, SkillOffer}
import services.skills.utils.Offers
import services.system.api.APIMessage

/** Internal view for the trainee panel. */
final case class SkillOffersMessage(data: Catalog, profileId: ProfileId, book: SkillBook)
    extends APIMessage[Vector[SkillOffer]]:
  def plan(connection: Connection): IO[Vector[SkillOffer]] = IO(Offers.list(data, profileId, book))
