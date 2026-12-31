package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class CourseLayout(
    courseId: CourseId,
    venueId: Int,
    venue: String,
    length: Int,
    distance: Distance,
    surface: Surface,
    direction: Direction,
    corners: Vector[Corner],
    slopes: Vector[Slope],
    straights: Vector[TrackInterval],
    laps: Vector[TrackInterval],
    thresholds: Vector[Int],
    changes: Vector[SurfaceChange]
)

object CourseLayout:
  given Encoder[CourseLayout] = deriveEncoder[CourseLayout]
  given Decoder[CourseLayout] = deriveDecoder[CourseLayout]
