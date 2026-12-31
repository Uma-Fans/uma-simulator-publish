package services.system.routes

import cats.effect.IO
import fs2.Stream
import io.circe.Json

/** HTTP owns framing and timeouts. The registering service owns admission and payloads. */
trait StreamBinding:
  def open(token: String, career: String, attempt: String, version: String, replay: Boolean,
      manualInput: Boolean = false):
    IO[Stream[IO,Json] => Stream[IO,Json]]
  def metrics: Map[String,Long]

/** P3 stream path segments and query names shared with the generated client. */
object StreamBinding:
  val Live = "live"
  val Replay = "replay"
  val Input = "input"
  val Manual = "manual"
  val Modes = Set(Live,Replay)
