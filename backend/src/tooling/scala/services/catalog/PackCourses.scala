package services.catalog

import io.circe.Json
import io.circe.syntax.*
import java.nio.file.{Files,Path}
import services.catalog.utils.{CatalogLoader,CourseGeometry}

/** Build-only access to catalog internals. Uses the same immutable catalog and geometry as GetCourse. */
object PackCourses:
  def main(args: Array[String]): Unit =
    val directory = Files.createDirectories(Path.of(args.head))
    val data = CatalogLoader.current
    val versions = data.courses.values.toVector.sortBy(_.courseId.value).map { course =>
      val path = CourseGeometry.path(data,course)
      val key = course.courseId.value.toString
      Files.writeString(directory.resolve(key + ".json"),path.asJson.noSpaces)
      key -> path.version.asJson
    }
    Files.writeString(directory.resolve("index.json"),
      Json.obj("catalog" -> data.version.asJson,"paths" -> Json.fromFields(versions)).noSpaces)
    println(s"Staged ${versions.size} course paths")
