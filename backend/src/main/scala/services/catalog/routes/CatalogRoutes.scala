package services.catalog.routes

import services.catalog.api.{GetCourseMessage, ListArchivedProfilesMessage, ListProfilesMessage}
import services.catalog.objects.CoursePath
import services.catalog.objects.apiTypes.{CatalogRequest, CourseRequest}
import services.catalog.objects.apiTypes.ProfileList
import services.system.routes.Route

/** The public course summary carries the path version used before confirming an entry. */
object CatalogRoutes:
  val apiMessages: List[Route] = List(
    Route.cached[ProfileList, ListProfilesMessage](() => ListProfilesMessage()),
    Route.open[CatalogRequest, ProfileList, ListArchivedProfilesMessage](r =>
      ListArchivedProfilesMessage(r.catalogVersion)),
    Route.open[CourseRequest, CoursePath, GetCourseMessage](r => GetCourseMessage(r.courseId, r.catalogVersion))
  )
