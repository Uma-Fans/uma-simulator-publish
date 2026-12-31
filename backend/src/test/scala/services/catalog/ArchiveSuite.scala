package services.catalog

import cats.effect.unsafe.implicits.global
import io.circe.parser.decode
import io.circe.syntax.*
import services.career.CareerFixture
import services.career.tables.CareerTable.CareerTable
import services.catalog.api.PinnedCatalogMessage
import services.catalog.objects.*
import services.catalog.objects.apiTypes.*
import services.catalog.tables.CatalogArchiveTable.CatalogArchiveTable
import services.catalog.utils.{CatalogLoader, VenueLoader}
import services.training.objects.TrainingMode
import services.training.objects.apiTypes.{BeginTrainingRequest,TrainingSessionView}
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

class ArchiveSuite extends services.system.DatabaseTest:
  test("old and new saves select their own schedules, names, balance, layout and path on one database") {
    val f = CareerFixture(fresh())
    val original = f.start()
    val supplied = decode[CatalogData](CatalogLoader.source).fold(throw _, identity)
    val first = original.goals.head
    val previous = supplied.copy(
      schedules = supplied.schedules.map { row =>
        if row.characterId != CharacterId(1001) then row
        else row.copy(goals = row.goals.updated(0, first.copy(top = 2)))
      },
      courses = supplied.courses.map(c =>
        if c.courseId == first.courseId then c.copy(venue = "Earlier venue") else c),
      activities = supplied.activities.map(a => a.copy(points = a.points + 10,
        facility = if a.kind == ActivityKind.Cycling then "gym-bike" else a.facility))
    )
    // Model a database created by an earlier release, using its original resource bytes.
    val archived = f.db.transaction { c =>
      for
        version <- CatalogArchiveTable.archive(c, previous.asJson.noSpaces)
        saved <- CareerTable.findOwned(c, f.user, original.careerId).map(_.get)
        updated <- CareerTable.saveIfCurrent(c,saved.copy(version = version),saved.revision)
      yield
        assert(updated)
        version
    }.unsafeRunSync()
    val rider = f.start()
    f.db.transaction { c =>
      for
        saved <- CareerTable.findOwned(c,f.user,rider.careerId).map(_.get)
        updated <- CareerTable.saveIfCurrent(c,saved.copy(version = archived),saved.revision)
      yield assert(updated)
    }.unsafeRunSync()
    val bike = BeginTrainingRequest(rider.careerId,rider.revision,f.key,ActivityKind.Cycling,"gym-bike",
      TrainingMode.Manual,Vector.empty,Some(VenueLoader.catalog.current))
    val reserved = f.call[TrainingSessionView]("begintraining",bike.asJson)
    assertEquals(reserved.targets.head.start.x,VenueLoader.catalog.layouts(1).cycle.marks.head.x)
    assertEquals(f.resume(rider).session,Some(reserved))
    val current = f.start()
    assertNotEquals(current.catalogVersion, archived)
    assertEquals(current.goals.head, first)
    val before = f.resume(original)
    assertEquals(before.catalogVersion, archived)
    assertEquals(before.goals.head.top, 2)
    assertNotEquals(before.training, current.training)
    val listing = f.call[ProfileList]("listarchivedprofiles", CatalogRequest(archived).asJson)
    val summary = listing.courses.find(_.courseId == first.courseId).get
    assertEquals(summary.venue, "Earlier venue")
    val path = f.call[CoursePath]("getcourse", CourseRequest(first.courseId, Some(archived)).asJson)
    assertEquals(path.version, summary.pathVersion.value)
    assertEquals(f.enter(before, first.courseId).pathVersion, path.version)
    assertNotEquals(f.enter(current, first.courseId).pathVersion, path.version)
    assertEquals(f.resume(before).goals.head.top, 2)
    val missing = intercept[RuleViolation] {
      f.db.read(c => PinnedCatalogMessage("absent").plan(c)).unsafeRunSync()
    }
    assertEquals(missing.code, ErrorCode.Incompatible)
    // A cached version must never stand in for a damaged archive in the selected database.
    f.db.transaction(c => services.system.DatabaseFault.execute(c,
      s"UPDATE catalog_archive SET source='{}' WHERE version='$archived'")).unsafeRunSync()
    assertEquals(intercept[RuleViolation](f.resume(original)).code,ErrorCode.Incompatible)
    assert(f.resume(current).race.isDefined)
  }
