package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class Aptitudes(
    turf: Grade,
    dirt: Grade,
    sprint: Grade,
    mile: Grade,
    medium: Grade,
    long: Grade,
    frontRunner: Grade,
    paceChaser: Grade,
    lateSurger: Grade,
    endCloser: Grade
) derives services.system.objects.Wire.Format

object Aptitudes:
  given Encoder[Aptitudes] = deriveEncoder[Aptitudes]
  given Decoder[Aptitudes] = deriveDecoder[Aptitudes]
