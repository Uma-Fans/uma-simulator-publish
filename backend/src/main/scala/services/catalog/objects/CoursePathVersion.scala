package services.catalog.objects

import io.circe.{Decoder, Encoder}
import services.system.objects.Wire

/** The geometry revision is opaque. It may differ between old and newly packaged layouts. */
final case class CoursePathVersion private[catalog] (value: String):
  def belongsTo(version: CatalogVersion, course: CourseId): Boolean =
    value.startsWith(version.value + "-") && value.endsWith("-" + course.value)

object CoursePathVersion:
  def fromString(raw: String): Either[String,CoursePathVersion] =
    Either.cond(raw.matches("[a-zA-Z0-9][a-zA-Z0-9._-]*"),
      CoursePathVersion(raw), "Invalid course path version")

  given Wire.Format[CoursePathVersion] = Wire.Format(Wire.of[String])
  given Encoder[CoursePathVersion] = Encoder.encodeString.contramap(_.value)
  given Decoder[CoursePathVersion] = Decoder.decodeString.emap(fromString)
