package services.catalog

import services.catalog.objects.venues.VenueLayout
import services.catalog.utils.VenueLoader

class VenueSuite extends munit.FunSuite:
  test("reject ambiguous marks, bad coordinate frames, missing baselines and unreachable gates") {
    val catalog = CatalogFixture.venues
    val data = catalog.layouts(1)
    def reject(value: VenueLayout): Unit =
      intercept[IllegalArgumentException](VenueLoader.validate(catalog.copy(layouts = Map(1 -> value))))
    intercept[IllegalArgumentException](VenueLoader.validate(catalog.copy(layouts = Map.empty)))
    reject(data.copy(units = "feet"))
    reject(data.copy(version = 99))
    val shelves = data.library.shelves
    reject(data.copy(library = data.library.copy(shelves = shelves.drop(1))))
    reject(data.copy(library = data.library.copy(shelves = shelves.updated(1,shelves.head))))
    reject(data.copy(library = data.library.copy(shelves =
      shelves.updated(1,shelves.head.copy(id = shelves(1).id,z = shelves.head.z + .10)))))
    val gates = data.cycle.marks
    reject(data.copy(cycle = data.cycle.copy(marks = gates.updated(0,gates.head.copy(x = -123)))))
  }
