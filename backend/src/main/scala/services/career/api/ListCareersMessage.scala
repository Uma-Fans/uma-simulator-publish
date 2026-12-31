package services.career.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.career.objects.apiTypes.CareerList
import services.career.tables.CareerTable.CareerTable
import services.system.api.NoRequestMessage

final case class ListCareersMessage(owner: UserId) extends NoRequestMessage[CareerList]:
  def plan(connection: Connection): IO[CareerList] =
    CareerTable.listOwned(connection,owner).map(CareerList.apply)
