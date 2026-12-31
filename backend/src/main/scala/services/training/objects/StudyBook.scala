package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class StudyBook(
    title: String,
    shelf: FieldPoint,
    shelfId: String
) derives services.system.objects.Wire.Format

object StudyBook:
  given Encoder[StudyBook] = deriveEncoder[StudyBook]
  given Decoder[StudyBook] = deriveDecoder[StudyBook]
