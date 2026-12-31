package services.catalog.utils

import services.catalog.objects.{Catalog, CoursePathVersion, CourseSummary}
import services.catalog.objects.apiTypes.ProfileList

private[catalog] object ProfileListing:
  private[catalog] def forCatalog(data: Catalog): ProfileList =
    val courses = data.courses.values.toVector.sortBy(_.courseId.value).map { c =>
      CourseSummary(c.courseId, c.venue, c.length, c.surface, c.direction, c.distance,
        CoursePathVersion(CourseGeometry.pathVersion(data.version, c.courseId)))
    }
    ProfileList(data.version, data.profiles.values.toVector.sortBy(_.slug), data.activities, courses,
      data.skills.map((id,s) => id -> s.name))
