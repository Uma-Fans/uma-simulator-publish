package services.race.utils

import cats.effect.{IO, Ref}
import cats.effect.std.Semaphore
import java.sql.SQLException
import scala.concurrent.duration.*
import services.career.api.state.AccessCareerMessage
import services.account.api.RequireSessionMessage
import services.account.objects.Session
import services.career.objects.CareerStatus
import services.race.api.FinishRaceMessage
import services.race.objects.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.tables.Database

/** One writer per stream. Never hold a transaction while waiting for a frame or retrying.
  * The durable prefix moves only on a commit or a matching read after an ambiguous commit.
  */
private[race] final class RaceWriter(db: Database, session: Session, revision: Int, controller: String,
    durable: Ref[IO,RaceAttempt], lock: Semaphore[IO], metrics: CheckpointMetrics):

  private def stored(a: RaceAttempt): IO[RaceAttempt] =
    db.snapshot { c =>
      for
        _ <- RequireSessionMessage(session,protectWrite = false).plan(c)
        _ <- AccessCareerMessage(session.userId,a.careerId).plan(c)
        row <- RaceAttemptTable.find(c,a.careerId,a.setup.attemptId)
        value <- RuleViolation.expect(row,ErrorCode.Conflict,"Reload this race.")
      yield value
    }

  private def capture(tick: Int, inputs: Vector[AppliedInput]): IO[RaceAttempt] =
    durable.get.flatMap { prior =>
      if prior.tick == tick && prior.inputs == inputs then IO.pure(prior)
      else
        val next = prior.copy(tick = tick,inputs = inputs)
        val write = db.transaction { c =>
          for
            _ <- RequireSessionMessage(session,protectWrite = true).plan(c)
            // The controller validated the field when claiming the lease. Keep each suffix write small.
            career <- AccessCareerMessage(session.userId,prior.careerId,Some(revision)).plan(c)
            _ <- RuleViolation.check(career.status == CareerStatus.Racing && career.version == prior.setup.version &&
              prior.setup.controlled.contains(career.trainee) && career.attempt.contains(prior.setup.attemptId),
              ErrorCode.Conflict,"Race superseded.")
            ok <- RaceAttemptTable.checkpoint(c,prior,tick,inputs,controller)
            _ <- RuleViolation.check(ok,ErrorCode.Conflict,"Checkpoint superseded. Reload this race.")
          yield ()
        }
        RaceWriter.commit(write,stored(next),prior,next) *> durable.set(next) *>
          IO(metrics.saved(controller,tick - prior.tick,inputs.size - prior.inputs.size)).as(next)
    }

  private[race] def checkpoint(progress: IO[(Int,Vector[AppliedInput])]): IO[Unit] =
    lock.permit.use(_ => IO.uncancelable(_ => progress.flatMap(capture).void))

  private[race] def finish(result: RaceResult, inputs: Vector[AppliedInput]): IO[Unit] =
    lock.permit.use { _ =>
      IO.uncancelable { _ =>
        capture(result.ticks,inputs).flatMap { frozen =>
          val settled = frozen.copy(status = AttemptStatus.Finished,result = Some(result))
          val write = db.transaction(c => FinishRaceMessage(session,revision,controller,frozen,result).plan(c)).void
          RaceWriter.commit(write,stored(frozen),frozen,settled) *> durable.set(settled)
        }
      }
    }

private[race] object RaceWriter:
  private[race] def commit(write: IO[Unit], read: IO[RaceAttempt], before: RaceAttempt, after: RaceAttempt,
      remaining: Int = 2): IO[Unit] =
    def retry: IO[Unit] = IO.sleep(50.millis) *> commit(write,read,before,after,remaining - 1)
    // A lost acknowledgement and a lost connection are indistinguishable. Repeat the
    // read first. A second write is safe only after observing the original durable value.
    def reconcile(problem: SQLException, attempts: Int): IO[Unit] =
      read.attempt.flatMap {
        case Right(value) if value == after => IO.unit
        case Right(value) if value != before =>
          IO.raiseError(RuleViolation(ErrorCode.Conflict,"The race changed. Reload your career."))
        case Right(_) if remaining > 0 => retry
        case Right(_) => IO.raiseError(problem)
        case Left(_: SQLException | RuleViolation(ErrorCode.Busy,_)) if attempts > 0 =>
          IO.sleep(50.millis) *> reconcile(problem,attempts - 1)
        case Left(error) => IO.raiseError(error)
      }
    write.handleErrorWith {
      case e: SQLException => reconcile(e,remaining)
      case RuleViolation(ErrorCode.Busy,_) if remaining > 0 => retry
      case error => IO.raiseError(error)
    }
