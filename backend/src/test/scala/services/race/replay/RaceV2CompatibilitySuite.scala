package services.race

import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.security.MessageDigest
import java.util.HexFormat
import services.race.objects.*
import services.race.utils.RaceEngine

/** Golden streams captured from bfbd165 before adding tactical physics.
  * Hash every ordered, authoritative frame including HP, skills and sub-tick finish times.
  */
class RaceV2CompatibilitySuite extends munit.FunSuite:
  private val controls = Map(
    0 -> RaceInput(0,1,0,0), 44 -> RaceInput(1,1,-.18,0), 58 -> RaceInput(2,1,0,1),
    150 -> RaceInput(3,1,0,0), 410 -> RaceInput(4,1,.25,0), 420 -> RaceInput(5,1,0,0),
    1120 -> RaceInput(6,1,0,1))

  private def digest(course: Int, manual: Boolean): String =
    val base = FieldFixture.engine(course,human = manual).setup
    val race = RaceEngine(base.copy(physicsVersion = Some(RaceSetup.Progressive),
      manualMovement = Some(manual)),FieldFixture.data,FieldFixture.geometry(course))
    val hash = MessageDigest.getInstance("SHA-256")
    var s = race.initial
    var snapshot = race.snapshot(s)
    while !snapshot.finished do
      hash.update(snapshot.asJson.noSpaces.getBytes(UTF_8))
      s = race.advance(s,if manual then controls.get(s.tick) else None)
      snapshot = race.snapshot(s)
    hash.update(snapshot.asJson.noSpaces.getBytes(UTF_8))
    hash.update(race.result(s).asJson.noSpaces.getBytes(UTF_8))
    HexFormat.of().formatHex(hash.digest())

  test("manual and automatic progressive races retain their complete v2 trajectories") {
    val actual = Vector(digest(10606,true),digest(10811,false))
    assertEquals(actual,Vector(
      "3120359d40586dbece1c5616714df9b4c16efca2449bac2d41dc8233547847b1",
      "bba3ab061f8ddc848b51d839990d8ac9f1ea81970eb51b0726f5f7de7de2c6c8"))
  }
