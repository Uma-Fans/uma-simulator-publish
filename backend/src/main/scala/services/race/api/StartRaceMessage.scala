package services.race.api

import cats.effect.IO
import java.sql.Connection
import java.util.UUID
import services.career.api.state.SaveCareerMessage
import services.account.objects.UserId
import services.career.objects.*
import services.race.objects.*
import services.race.objects.apiTypes.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.race.utils.RaceDay
import services.system.api.APIMessage

/** Reserve the field, starting snapshots and other events before a controller can connect. */
final case class StartRaceMessage(owner: UserId, request: StartRaceRequest, events: Vector[RaceResult])
    extends APIMessage[RaceAttemptView]:
  def plan(connection: Connection): IO[RaceAttemptView] =
    for
      entry <- SelectFieldMessage(owner,request).plan(connection)
      RaceSelection(snapshot,path,field) = entry
      c = snapshot.career
      uuid <- IO.blocking(UUID.randomUUID())
      id = AttemptId(uuid.toString)
      seed <- IO.blocking(UUID.randomUUID().getLeastSignificantBits)
      setup = RaceDay.setup(c,path,id,snapshot.roster.filter(r => field.contains(r.runnerId)),snapshot.books,Some(request.style),seed)
      attempt = RaceAttempt(c.id,c.turn,setup,snapshot.goal,AttemptStatus.Pending,None,0,Vector.empty,events)
      _ <- RaceAttemptTable.insert(connection,attempt)
      next <- SaveCareerMessage(c.copy(status = CareerStatus.Racing, attempt = Some(id))).plan(connection)
      view <- ViewAttemptMessage(next).plan(connection)
    yield view
