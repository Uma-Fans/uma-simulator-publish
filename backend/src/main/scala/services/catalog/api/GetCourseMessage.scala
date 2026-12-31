package services.catalog.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.{CourseId, CoursePath}
import services.catalog.utils.CourseGeometry
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Both renderers and race initialization request this exact immutable path. */
final case class GetCourseMessage(courseId: CourseId, catalogVersion: Option[String] = None) extends APIMessage[CoursePath]:
  def plan(connection: Connection): IO[CoursePath] =
    for
      catalog <- catalogVersion.fold(ReadCatalogMessage().plan(connection))(v => PinnedCatalogMessage(v).plan(connection))
      course <- RuleViolation.expect(catalog.courses.get(courseId), ErrorCode.NotFound, "Unknown course")
    yield CourseGeometry.path(catalog, course)
