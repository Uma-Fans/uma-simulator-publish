package services.career.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.turn.ResolveTurnMessage
import services.account.objects.UserId
import services.career.objects.*
import services.career.objects.apiTypes.CareerCommand
import services.race.objects.RaceResult
import services.system.api.APIMessage

final case class RestMessage(owner: UserId, request: CareerCommand, events: Vector[RaceResult])
    extends APIMessage[TurnResult]:
  def plan(connection: Connection): IO[TurnResult] =
    for
      snapshot <- CheckRestMessage(owner,request).plan(connection)
      next <- ResolveTurnMessage(snapshot,events).plan(connection)
    yield next.latest.get
