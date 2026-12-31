package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.RunnerId

final case class Motion(
    runnerId: RunnerId,
    metres: Double,
    lane: Double,
    lateral: Double,
    speed: Double,
    actual: Double,
    hp: Double,
    rank: Int,
    dash: Boolean,
    downhill: Boolean,
    rushUntil: Int,
    spurt: Option[Spurt],
    history: SkillHistory,
    effects: Vector[ActiveEffect],
    previous: Double,
    finish: Option[Double],
    sprinting: Boolean = false,
    // Reconstructed from the input log. Never negotiated with the client.
    coastTicks: Int = 0,
    movingTime: Double = 0.0,
    heading: Double = 0.0,
    corner: Double = 0.0,
    recoverySpeed: Double = 0.0,
    pedalLoad: Double = 0.0,
    pushSeconds: Double = 0.0
)

object Motion:
  given Encoder[Motion] = deriveEncoder[Motion]
  given Decoder[Motion] = deriveDecoder[Motion]
