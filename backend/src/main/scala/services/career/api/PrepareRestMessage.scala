package services.career.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.career.objects.apiTypes.CareerCommand
import services.race.api.PrepareEventsMessage
import services.race.objects.RaceResult
import services.system.api.APIMessage

final case class PrepareRestMessage(owner: UserId, request: CareerCommand)
    extends APIMessage[IO[Vector[RaceResult]]]:
  def plan(connection: Connection): IO[IO[Vector[RaceResult]]] =
    for
      snapshot <- CheckRestMessage(owner,request).plan(connection)
      work <- PrepareEventsMessage(snapshot,None).plan(connection)
    yield work
