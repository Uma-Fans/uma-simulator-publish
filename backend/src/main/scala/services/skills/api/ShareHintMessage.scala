package services.skills.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.Catalog
import services.skills.objects.SkillBook
import services.skills.utils.Offers
import services.system.api.APIMessage

/** Only learned, purchasable skills may spread. The first hint unlocks, later ones reduce price. */
final case class ShareHintMessage(data: Catalog, learner: SkillBook, teacher: SkillBook)
    extends APIMessage[SkillBook]:
  def plan(connection: Connection): IO[SkillBook] =
    IO(Offers.share(data,learner,teacher))
