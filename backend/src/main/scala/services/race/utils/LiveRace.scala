package services.race.utils

import cats.effect.{IO, Ref, Resource}
import cats.effect.std.{Queue, Semaphore}
import fs2.Stream
import fs2.concurrent.SignallingRef
import java.util.UUID
import scala.concurrent.duration.*
import services.career.api.state.AccessCareerMessage
import services.account.api.RequireSessionMessage
import services.account.objects.Session
import services.career.objects.CareerId
import services.catalog.api.{GetCourseMessage, PinnedCatalogMessage}
import services.race.api.{ClaimControllerMessage, ReadAttemptMessage}
import services.race.objects.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.tables.Database

/** One authoritative field. A slow display sees a bounded suffix of the newest snapshots. The input trace
  * and checkpoints are never derived from display frames. Only the writer performs SQL.
  */
private[race] final class LiveRace(db: Database, session: Session, career: CareerId, attempt: AttemptId,
    version: String, replay: Boolean, interval: FiniteDuration = 1.second / RaceLimits.TickRate,
    metrics: CheckpointMetrics = CheckpointMetrics(), manualInput: Boolean = false):
  private type Progress = (RaceState, Vector[AppliedInput])

  private def reserve(controller: String): Resource[IO,(Ref[IO,RaceAttempt],Int)] =
    val read = ReadAttemptMessage(session.userId,career,attempt,replay)
    if replay then Resource.eval(db.snapshot(c =>
      RequireSessionMessage(session,protectWrite = false).plan(c) *> read.plan(c).flatMap(Ref.of[IO,RaceAttempt]).map(_ -> 0)))
    else Resource.make(db.transaction { c =>
      for
        _ <- RequireSessionMessage(session,protectWrite = true).plan(c)
        current <- AccessCareerMessage(session.userId,career).plan(c)
        _ <- ClaimControllerMessage(career,attempt,controller).plan(c)
        durable <- read.plan(c).flatMap(Ref.of[IO,RaceAttempt])
      yield durable -> current.revision
    }) { (durable,_) =>
      durable.get.flatMap { saved =>
        IO.whenA(saved.status == AttemptStatus.Pending) {
          db.transaction(c => RaceAttemptTable.release(c,career,attempt,controller))
            .handleErrorWith(e => IO(metrics.releaseFailed(e)))
        }
      }.guarantee(IO(metrics.stop(controller)))
    }

  private def engine(a: RaceAttempt): IO[RaceEngine] =
    db.read { connection =>
      for
        data <- PinnedCatalogMessage(a.setup.version).plan(connection)
        path <- GetCourseMessage(a.setup.courseId,Some(a.setup.version)).plan(connection)
        _ <- RuleViolation.check(version == path.version && version == a.setup.pathVersion &&
          a.setup.version == data.version,ErrorCode.Incompatible,"Update the course pack to resume this race.")
      yield RaceEngine(a.setup,data,path)
    }

  private[race] def run(inputs: Stream[IO,RaceInput]): Stream[IO,RaceSnapshot] =
    for
      controller <- Stream.eval(IO.blocking(UUID.randomUUID().toString))
      (durable,revision) <- Stream.resource(reserve(controller))
      a <- Stream.eval(durable.get)
      race <- Stream.eval(engine(a))
      initial = if replay then race.initial else race.replay(a.inputs,a.tick)
      _ <- Stream.eval(RuleViolation.check(replay || initial.tick == a.tick,ErrorCode.Incompatible,
        "Saved race does not match the recorded inputs. Save preserved."))
      progress <- Stream.eval(Ref.of[IO,Progress](initial -> (if replay then Vector.empty else a.inputs)))
      pending <- Stream.eval(SignallingRef[IO,TickInputs](TickInputs()))
      // Keep the interpolation anchors of a short network stall without
      // applying backpressure to the simulation or retaining a long backlog.
      channel <- Stream.eval(Queue.circularBuffer[IO,RaceSnapshot](if a.setup.physics.usesFormation then 3 else 1))
      lock <- Stream.eval(Semaphore[IO](1))
      _ <- Stream.eval(IO.unlessA(replay)(IO(metrics.start(controller))))
      writer = RaceWriter(db,session,revision,controller,durable,lock,metrics)
      snapshot <- loop(a,race,inputs,progress,pending,channel,writer)
    yield snapshot

  private def loop(a: RaceAttempt, race: RaceEngine, inputs: Stream[IO,RaceInput], state: Ref[IO,Progress],
      pending: SignallingRef[IO,TickInputs], channel: Queue[IO,RaceSnapshot],
      writer: RaceWriter): Stream[IO,RaceSnapshot] =
    val replayInputs = if replay then a.inputs.map(i => i.tick -> i).toMap else Map.empty[Int,AppliedInput]
    val collect = inputs.evalMap { input =>
      RuleViolation.check(!replay && RaceTrace.valid(input),ErrorCode.BadRequest,"Invalid race control.") *>
        pending.update(_.offer(input,a.setup.physics.usesCampusMotion,a.setup.physics.usesFormation))
    }
    def checkpoint: IO[Unit] =
      if replay then IO.unit
      else writer.checkpoint(state.get.map((s,log) => s.tick -> log))
    def finish(s: RaceState, log: Vector[AppliedInput]): IO[Unit] =
      if replay then IO(require(a.result.contains(race.result(s)), "Replay diverged"))
      else writer.finish(race.result(s),log)
    def authorize: IO[Unit] = IO.realTime.flatMap(now =>
      RuleViolation.check(now.toMillis < session.expires,ErrorCode.Unauthorized,"Sign in again to resume."))
    def step: IO[RaceSnapshot] =
      for
        _ <- authorize
        before <- state.get
        (old,log) = before
        _ <- RuleViolation.check(old.tick < RaceTrace.MaxTicks && (!replay || old.tick < a.tick),
          ErrorCode.Incompatible,"Race paused at the recorded or supported tick limit. Save preserved.")
        fresh <- if replay then IO.pure(None) else pending.modify(_.consume(old))
        // The interactive client announces its controls at the handshake. An
        // old pace save must not advance while the first packet is in flight.
        takeover = manualInput && !old.manualMovement
        // A key state is refreshed at least every 100 ms. Drop a stale press
        // after nine ticks of silence, long before the socket times out.
        stale = manualInput && log.lastOption.exists(_.tick <= old.tick - 9)
        inertial = a.setup.physics.usesInertialContact
        rolling = inertial && old.field.exists(m => a.setup.controlled.contains(m.runnerId) && m.actual > 0)
        release = old.manualMovement && (old.control != RunnerIntent(0,0,0) || rolling) && (old.tick == a.tick || stale)
        reset = !replay && (takeover || release) &&
          old.field.exists(m => a.setup.controlled.contains(m.runnerId) && m.finish.isEmpty)
        input = fresh.orElse(
          Option.when(reset && old.accepted < Int.MaxValue - 1)(RaceInput(old.accepted + 1,0,0,0)))
        event = if replay then replayInputs.get(old.tick) else input.map(i =>
          AppliedInput(old.tick, i, Option.when(!old.manualMovement)(true),
            hardStop = Option.when(inertial && fresh.isEmpty)(true)))
        current = race.applyEvent(old,event)
        updated = if replay then log else event.fold(log)(log :+ _)
        frame = race.snapshot(current)
        _ <- IO.uncancelable { _ =>
          state.set(current -> updated) *> (if frame.finished then finish(current,updated) else IO.unit)
        }
      yield frame

    // Show the grid first. Give a held key or a reaction to green time to reach
    // tick zero. Start the clock afterwards so it cannot catch up in a burst.
    val start = if manualInput && !replay && a.tick == 0 then
      pending.discrete.filter(_.latest.exists(i => i.pace != 0 || i.steering != 0))
        .take(1).compile.drain.timeoutTo(400.millis, IO.unit)
    else IO.unit
    val clock = (Stream.exec(start) ++ Stream.awakeEvery[IO](interval)).evalMap(_ => step)
      .takeThrough(!_.finished).evalMap(channel.offer)
    // Replays hold no lease. Give them their own wall-clock poll, independent of the
    // display rate. A live checkpoint checks and holds the session in its write transaction.
    val monitor = if replay then
      Stream.awakeEvery[IO](1.second).evalMap { _ =>
        db.snapshot(c => RequireSessionMessage(session,protectWrite = false).plan(c))
          .timeoutTo(2.seconds,IO.raiseError(RuleViolation(ErrorCode.Busy,"Unable to verify this session.")))
      }
    else Stream.awakeEvery[IO](500.millis).evalMap(_ => checkpoint)
    val output = Stream.repeatEval(channel.take).takeThrough(!_.finished)
      .concurrently(clock).concurrently(collect).concurrently(monitor).onFinalizeCase {
        // A revoked session, lost lease or stale revision has no right to write the final suffix.
        // A second checkpoint here would obscure the original failure.
        case Resource.ExitCase.Errored(RuleViolation(
          ErrorCode.Unauthorized | ErrorCode.Conflict | ErrorCode.StaleRevision,_)) => IO.unit
        // The socket may also close just after sign-out commits.
        case _ => checkpoint.recover { case RuleViolation(ErrorCode.Unauthorized,_) => () }
      }
    // A durable pending finish must settle before the first frame. Consume no extra input.
    Stream.eval(authorize *> state.get).flatMap { (s,log) =>
      val first = race.snapshot(s)
      if first.finished then Stream.eval(finish(s,log).as(first))
      else Stream.emit(first) ++ output
    }
