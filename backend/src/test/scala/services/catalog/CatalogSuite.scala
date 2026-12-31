package services.catalog

import io.circe.parser.decode
import io.circe.syntax.*
import services.catalog.objects.*
import services.catalog.utils.CatalogLoader
import scala.util.Using

class CatalogSuite extends munit.FunSuite:
  private lazy val data = Using.resource(scala.io.Source.fromResource("catalog.json")) { source =>
    decode[CatalogData](source.mkString).fold(throw _, identity)
  }

  test("37 people and 39 starting choices are independent of GLB discovery order") {
    val c = CatalogLoader.current
    assertEquals(c.profiles.size, 39)
    assertEquals(c.schedules.size, 37)
    assertEquals(c.profiles.values.count(_.authored), 4)
    assertEquals(c.skills.size, 120)
    assertEquals(c.skills.values.count(_.cost.isDefined), 76)
    assertEquals(c.courses.size, 138)
    assertEquals(c.courses.values.map(_.venueId).toSet.size, 17)
    assertEquals(c.profiles(ProfileId(105801)).characterId, c.profiles(ProfileId(105802)).characterId)
    assertNotEquals(c.profiles(ProfileId(105801)).stats, c.profiles(ProfileId(105802)).stats)
    assertEquals(CatalogLoader.index(data.copy(profiles = data.profiles.reverse), c.version), c)
    assertEquals(decode[CatalogData](data.asJson.noSpaces), Right(data))
  }

  test("reject duplicate people, mismatched profiles, missing skills, grades and broken schedules") {
    def reject(d: CatalogData): Unit = intercept[IllegalArgumentException](CatalogLoader.index(d, "test"))
    reject(data.copy(schedules = data.schedules :+ data.schedules.head))
    reject(data.copy(profiles = data.profiles :+ data.profiles.head))
    reject(data.copy(profiles = data.profiles.updated(0, data.profiles.head.copy(characterId = CharacterId(1001)))))
    reject(data.copy(skills = data.skills.filterNot(_.id == SkillId(203071))))
    reject(data.copy(courses = data.courses.filterNot(_.courseId == CourseId(10606))))
    assert(decode[Grade]("\"unknown\"").isLeft)
  }

  test("export the actual public response for the headless Godot contract test") {
    import cats.effect.unsafe.implicits.global
    import java.nio.file.{Files, Path}
    import services.system.routes.PublicApi
    val route = PublicApi.byName("listprofiles")
    val db = services.system.DatabaseFixture.localFile()
    services.system.Schema.initialize(db).unsafeRunSync()
    val router = services.system.DatabaseFixture.router(db)
    val json = router.handle(route.name,"",io.circe.Json.obj()).unsafeRunSync()
    services.system.ContractCheck.call(route.name,io.circe.Json.obj(),json)
    Files.writeString(Path.of("target/profile-list.json"), json.noSpaces)
    assertEquals(json.hcursor.downField("profiles").values.get.size, 39)
  }

  test("all paths cover the exact stations, repeated ground coincides, and surfaces change") {
    import services.catalog.utils.CourseGeometry
    val c = CatalogLoader.current
    for layout <- c.courses.values do
      val path = CourseGeometry.path(c, layout)
      val by = path.points.map(p => p.metres.toInt -> p).toMap
      assertEquals(path.points.head.metres, 0.0)
      assertEquals(path.points.last.metres, layout.length.toDouble)
      assertEquals(path.points.size, by.size)
      assert(path.points.forall(p => p.x.isFinite && p.y.isFinite && p.z.isFinite))
      assert(path.points.zip(path.points.tail).forall { (l, r) =>
        r.metres > l.metres && math.hypot(r.x - l.x, r.z - l.z) < 15
      }, layout.courseId.toString)
      layout.corners.foreach(k => assert(by.contains(k.start) && by.contains(k.end)))
      layout.slopes.foreach(s => assert(by.contains(s.start) && by.contains(s.end)))
      layout.changes.foreach(s => assertEquals(by(s.start).surface, s.surface))
      if path.period > 0 then
        for p <- path.points if p.metres >= path.period do
          val first = by(p.metres.toInt % path.period)
          assertEquals((first.x,first.y,first.z), (p.x,p.y,p.z))
      if layout.courseId.value == 10301 then assert(path.points.forall(_.curvature == 0))
    assertEquals(c.courses(CourseId(10606)).straights.last.start, 1875)
    assertEquals(c.courses(CourseId(10602)).straights.last.start, 1075)
  }
