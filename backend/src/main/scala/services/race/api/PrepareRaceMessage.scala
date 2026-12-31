package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.race.objects.RaceResult
import services.race.objects.apiTypes.StartRaceRequest
import services.system.api.APIMessage

final case class PrepareRaceMessage(owner: UserId, request: StartRaceRequest)
    extends APIMessage[IO[Vector[RaceResult]]]:
  def plan(connection: Connection): IO[IO[Vector[RaceResult]]] =
    for
      entry <- SelectFieldMessage(owner,request).plan(connection)
      work <- PrepareEventsMessage(entry.snapshot,Some(request.courseId)).plan(connection)
    yield work
