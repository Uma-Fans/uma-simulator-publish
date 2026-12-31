package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.RunnerId
import services.catalog.objects.*

final case class Finish(
    runnerId: RunnerId,
    seconds: Double,
    used: Vector[SkillId]
) derives services.system.objects.Wire.Format

object Finish:
  // A DNF has a position in the official order but no crossing time.
  val DidNotFinish = -1.0
  def crossed(line: Finish): Boolean = line.seconds.isFinite && line.seconds >= 0

  given Encoder[Finish] = deriveEncoder[Finish]
  given Decoder[Finish] = deriveDecoder[Finish].ensure(
    line => crossed(line) || line.seconds == DidNotFinish, "Invalid crossing time")
