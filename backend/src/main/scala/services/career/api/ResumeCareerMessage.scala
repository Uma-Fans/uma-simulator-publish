package services.career.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.career.objects.apiTypes.*
import services.training.tables.FriendshipTable.FriendshipTable
import services.system.api.APIMessage

/** Rebuild the public view from the owning tables. Never reroll profiles, decisions or active drills. */
final case class ResumeCareerMessage(owner: UserId, request: CareerRequest) extends APIMessage[CareerView]:
  def plan(connection: Connection): IO[CareerView] =
    for
      state <- LoadCareerMessage(owner,request.careerId).plan(connection)
      bonds <- FriendshipTable.all(connection,state.career.id)
      view <- AssembleCareerMessage(state.career,state.data,state.roster,state.books,bonds).plan(connection)
    yield view
