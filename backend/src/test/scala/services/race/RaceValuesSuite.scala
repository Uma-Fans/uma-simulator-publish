package services.race

import io.circe.Json
import io.circe.syntax.*
import services.catalog.objects.{CatalogVersion, CoursePathVersion}
import services.race.objects.*

class RaceValuesSuite extends munit.FunSuite:
  test("frozen scalar codes keep their original JSON and the live season excludes predicate-only code 5") {
    val setup = FieldFixture.engine().setup
    for sky <- Weather.values; season <- RaceSeason.values; physics <- PhysicsRevision.values do
      val fields = setup.copy(weather = sky.code, season = season.code, physicsVersion = physics.code)
      val json = fields.asJson
      val result = json.as[RaceSetup].fold(throw _, identity)
      val environment = result.environment.fold(fail(_), identity)
      assertEquals(environment.weather,sky)
      assertEquals(environment.season,season)
      assertEquals(environment.physics,physics)
      assertEquals(environment.weather.asJson,Json.fromInt(sky.code))
      assertEquals(environment.season.asJson,Json.fromInt(season.code))
      assertEquals(environment.physics.asJson,physics.code.asJson)
      assertEquals(environment.version.asJson,setup.version.asJson)
      assertEquals(environment.pathVersion.asJson,setup.pathVersion.asJson)
      assertEquals(result.asJson,json)
    val legacy = setup.asJson.mapObject(_.remove("physicsVersion"))
    assertEquals(legacy.as[RaceSetup].toOption.flatMap(_.environment.toOption).map(_.physics),Some(PhysicsRevision.Legacy))
    for code <- List(0,5) do
      assert(setup.copy(weather = code).asJson.as[RaceSetup].isLeft)
      assert(setup.copy(season = code).asJson.as[RaceSetup].isLeft)
    assert(setup.copy(version = setup.pathVersion).asJson.as[RaceSetup].isLeft)
    assert(setup.copy(pathVersion = setup.version).asJson.as[RaceSetup].isLeft)
    assert(setup.copy(pathVersion = FieldFixture.geometry(10301).version).asJson.as[RaceSetup].isLeft)
    assert(setup.copy(entries = Vector.empty).asJson.as[RaceSetup].isLeft)
    assert(setup.copy(entries = Vector.fill(2)(setup.entries.head)).asJson.as[RaceSetup].isLeft)
    assert(setup.copy(entries = setup.entries.tail).asJson.as[RaceSetup].isLeft)
    assert(CatalogVersion.fromString("bad").isLeft)
    assert(CoursePathVersion.fromString("../course").isLeft)
  }

  test("durable tick includes the grid and terminal step and DNF is the only negative time") {
    for tick <- List(0,1,RaceLimits.MaxTicks) do
      assertEquals(Json.fromInt(tick).as[RaceTick].map(_.asJson),Right(Json.fromInt(tick)))
    for tick <- List(-1,RaceLimits.MaxTicks+1) do assert(Json.fromInt(tick).as[RaceTick].isLeft)
    val dnf = Finish(services.career.objects.RunnerId(1),Finish.DidNotFinish,Vector.empty)
    assertEquals(dnf.asJson.as[Finish],Right(dnf))
    assert(!Finish.crossed(dnf))
    assert(dnf.copy(seconds = -2).asJson.as[Finish].isLeft)
  }
