package services.skills.api

import cats.effect.IO
import java.sql.Connection
import services.career.objects.RunnerRecord
import services.catalog.objects.Catalog
import services.skills.objects.SkillBook
import services.skills.objects.apiTypes.PurchaseResult
import services.skills.utils.Offers
import services.system.api.APIMessage

/** Pure proposal for the turn transaction. The NPC can spend only her own available balance. */
final case class NpcPurchaseMessage(data: Catalog, runner: RunnerRecord, book: SkillBook)
    extends APIMessage[PurchaseResult]:
  def plan(connection: Connection): IO[PurchaseResult] = IO(Offers.purchase(data,runner,book))
