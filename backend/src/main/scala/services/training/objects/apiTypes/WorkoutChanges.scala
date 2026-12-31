package services.training.objects.apiTypes

import io.circe.{Encoder,Decoder}
import io.circe.generic.semiauto.{deriveEncoder,deriveDecoder}
import services.training.objects.Friendship

final case class WorkoutChanges(participants: Vector[WorkoutChange], bonds: Vector[Friendship])

object WorkoutChanges:
  given Encoder[WorkoutChanges] = deriveEncoder[WorkoutChanges]
  given Decoder[WorkoutChanges] = deriveDecoder[WorkoutChanges]
