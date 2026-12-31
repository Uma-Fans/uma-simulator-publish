package services.race.routes

import cats.effect.IO
import fs2.Stream
import io.circe.Json
import io.circe.syntax.*
import services.account.api.ResolveSessionMessage
import services.career.objects.{CareerId, TurnResult}
import services.race.objects.{AttemptId, RaceInput, RaceSnapshot}
import services.race.utils.{CheckpointMetrics,LiveRace,StreamLimit}
import services.system.tables.Database
import services.career.objects.apiTypes.{CareerRequest, RetryRequest}
import services.race.api.*
import services.race.objects.RaceResult
import services.race.objects.apiTypes.*
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.routes.{Route,StreamBinding}
import services.system.objects.Wire

object RaceRoutes:
  private val input = Wire.of[RaceInput]
  val streams = List(input, Wire.of[RaceSnapshot])

  def binding(db: Database, maxLive: Int = 32, maxReplay: Int = 8): StreamBinding = new StreamBinding:
    private val checkpoints = CheckpointMetrics()
    private val live = StreamLimit("live",maxLive,1)
    private val replays = StreamLimit("replay",maxReplay,2)
    def metrics: Map[String,Long] = checkpoints.report ++ live.metrics ++ replays.metrics

    def open(token: String, career: String, attempt: String, version: String, replay: Boolean,
        manualInput: Boolean):
        IO[Stream[IO,Json] => Stream[IO,Json]] =
      val id = CareerId(career)
      val event = AttemptId(attempt)
      db.snapshot { c =>
        for
          session <- ResolveSessionMessage(token).plan(c)
          selected <- ReadAttemptHeaderMessage(session.userId,id,event,replay).plan(c)
          _ <- RuleViolation.check(version == selected.setup.pathVersion,ErrorCode.Incompatible,
            "Course versions differ. Update the client to resume.")
        yield (incoming: Stream[IO,Json]) =>
          val controls = incoming.evalMap { json =>
            RuleViolation.check(Wire.accepts(input,json),ErrorCode.BadRequest,"Invalid control fields.") *>
              IO.fromEither(json.as[RaceInput].left.map(_ => RuleViolation(ErrorCode.BadRequest,"Invalid control.")))
          }
          val capacity = if replay then replays else live
          Stream.resource(capacity.permit(session.userId)).flatMap { _ =>
            LiveRace(db,session,id,event,version,replay,metrics = checkpoints,
              manualInput = manualInput && !replay).run(controls).map(_.asJson)
          }
      }

  val apiMessages = List(
    Route.staged[StartRaceRequest,RaceAttemptView,StartRaceMessage,Vector[RaceResult]](
      PrepareRaceMessage.apply)(StartRaceMessage.apply),
    Route.command[RetryRequest,RaceAttemptView,RetryRaceMessage](RetryRaceMessage.apply),
    Route.command[AcceptLossRequest,TurnResult,AcceptLossMessage](AcceptLossMessage.apply),
    Route.session[CareerRequest,ReviewList,RaceHistoryMessage](RaceHistoryMessage.apply),
    Route.session[RaceHistoryRequest,RaceAttemptView,ReviewRaceMessage](ReviewRaceMessage.apply)
  )
