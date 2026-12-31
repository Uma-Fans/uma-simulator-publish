package services.training.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.race.api.PrepareEventsMessage
import services.race.objects.RaceResult
import services.system.api.APIMessage
import services.training.objects.apiTypes.CompleteTrainingRequest

final case class PrepareTrainingMessage(owner: UserId, request: CompleteTrainingRequest)
    extends APIMessage[IO[Vector[RaceResult]]]:
  def plan(connection: Connection): IO[IO[Vector[RaceResult]]] =
    for
      snapshot <- LoadCareerMessage(owner,request.careerId,Some(request.expectedRevision)).plan(connection)
      career = snapshot.career
      _ <- CheckWorkoutMessage(career,request).plan(connection)
      work <- PrepareEventsMessage(snapshot,None).plan(connection)
    yield work
