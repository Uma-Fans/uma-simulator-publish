package services.system.utils

import cats.effect.{IO,Ref}
import fs2.{Pull,Stream}
import io.circe.Json
import io.circe.parser.parse
import org.http4s.websocket.WebSocketFrame
import scala.concurrent.duration.*
import scodec.bits.ByteVector
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

/** Ember limits individual frames at the header. Only complete text messages reach the race. */
private[system] object ControlMessages:
  private[system] val MaxBytes = 512
  private def invalid = RuleViolation(ErrorCode.BadRequest,"Invalid race control.")

  private[system] def read(incoming: Stream[IO,WebSocketFrame], replay: Boolean): Stream[IO,Json] =
    val data = incoming.handleErrorWith {
      case _: java.io.IOException | _: java.util.concurrent.TimeoutException => Stream.empty
      case _ => Stream.raiseError[IO](invalid)
    }.takeWhile(!_.isInstanceOf[WebSocketFrame.Close])
    // Ember answers Ping and the builder filters Ping/Pong before this pipe.
    val messages = data.chunkLimit(1).unchunks.pull.timed[ByteVector,Unit] { start =>
      def next(source: Pull.Timed[IO,WebSocketFrame], partial: Option[ByteVector]): Pull[IO,ByteVector,Unit] =
        source.uncons.flatMap {
          case None => Pull.done
          case Some((Left(_),_)) => Pull.raiseError[IO](invalid)
          case Some((Right(chunk),tail)) =>
            val frame = chunk(0)
            val valid = if partial.isEmpty then frame.isInstanceOf[WebSocketFrame.Text]
              else frame.isInstanceOf[WebSocketFrame.Continuation]
            val prior = partial.getOrElse(ByteVector.empty)
            if replay || !valid || frame.data.size > MaxBytes - prior.size then Pull.raiseError[IO](invalid)
            else
              val bytes = prior ++ frame.data
              if frame.last then
                tail.timeout(Duration.Zero) >> Pull.output1(bytes) >> next(tail,None)
              else if partial.isEmpty then tail.timeout(2.seconds) >> next(tail,Some(bytes))
              else next(tail,Some(bytes))
        }
      next(start,None)
    }.stream
    // Only a completed message resets the live idle deadline. Replays have no client inputs.
    val bounded = if replay then messages else messages.timeoutOnPullTo(8.seconds,Stream.empty)
    Stream.eval(Ref.of[IO,(Long,Int)](-1L -> 0)).flatMap { rate =>
      bounded.evalMap { bytes =>
        for
          second <- IO.monotonic.map(_.toSeconds)
          count <- rate.updateAndGet((at,n) => if at == second then (at,n+1) else (second,1))
          _ <- RuleViolation.check(count._2 <= 90,ErrorCode.BadRequest,"Control rate exceeded.")
          json <- IO.fromEither(bytes.decodeUtf8.flatMap(parse).left.map(_ => invalid))
        yield json
      }
    }
