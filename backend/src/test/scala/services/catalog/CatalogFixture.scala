package services.catalog

import services.catalog.objects.{Catalog,CourseId,CoursePath}
import services.catalog.utils.{CatalogLoader,CourseGeometry,VenueLoader}

/** Pure test facts, with the same validation and path construction as the production catalog. */
object CatalogFixture:
  lazy val venues = VenueLoader.catalog
  lazy val layout = venues.layouts(venues.current)
  lazy val current: Catalog = CatalogLoader.current
  def path(id: CourseId): CoursePath = CourseGeometry.path(current,current.courses(id))
