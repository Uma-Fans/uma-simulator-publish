package services.race

import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.security.MessageDigest
import java.util.HexFormat
import services.race.objects.*
import services.race.utils.{FinishOrder, RaceEngine, RaceTrace}

/** Ordered frames and results captured on 8163a7e, including the grid, skill
  * windows, rail contact, changes of direction and a mid-race reload.
  */
class RaceV5CompatibilitySuite extends munit.FunSuite:
  private val trace = Vector(
    (0,1,1,0), (65,1,0,1), (110,1,-1,0), (171,0,0,0), (172,1,0,0),
    (240,0,-1,0), (242,1,0,0), (300,-1,0,0), (312,1,1,1), (359,1,0,0),
    (540,0,0,0), (548,1,0,0), (600,1,-1,0), (634,1,0,0), (950,1,0,1)
  ).zipWithIndex.map { case ((tick,p,s,e),i) => AppliedInput(tick,RaceInput(i,p,s,e)) }

  private def digest(course: Int, manual: Boolean): String =
    val base = FieldFixture.engine(course,human = manual).setup
    val setup = base.copy(physicsVersion = Some(RaceSetup.Campus),manualMovement = Some(manual))
    def engine = RaceEngine(setup,FieldFixture.data,FieldFixture.geometry(course))
    val race = engine
    val log = if manual then trace ++ Vector(
      AppliedInput(965,RaceInput(15,.8,0,0)),
      AppliedInput(1000,RaceInput(16,.98,.18,.55)),
      AppliedInput(1004,RaceInput(17,0,0,0),hardStop=Some(true)),
      AppliedInput(1006,RaceInput(18,1,0,1))) else Vector.empty
    val events = log.map(e => e.tick -> e).toMap
    val hash = MessageDigest.getInstance("SHA-256")
    var s = race.initial
    var active = false
    var rail = false
    while !FinishOrder.complete(s) && s.tick < RaceTrace.MaxTicks do
      if s.tick == 172 then
        val restored = engine.replay(log.filter(_.tick < s.tick),s.tick)
        assertEquals(restored,s)
        s = restored
      val frame = race.snapshot(s)
      active ||= frame.field.exists(_.active.nonEmpty)
      rail ||= s.field.exists(m => setup.controlled.contains(m.runnerId) &&
        (m.lane < .431 || m.lane > race.track.path.width - .431))
      hash.update(frame.asJson.noSpaces.getBytes(UTF_8))
      s = race.applyEvent(s,events.get(s.tick))
    assert(active && (!manual || rail))
    assert(s.field.forall(_.finish.nonEmpty))
    hash.update(race.snapshot(s).asJson.noSpaces.getBytes(UTF_8))
    hash.update(race.result(s).asJson.noSpaces.getBytes(UTF_8))
    HexFormat.of().formatHex(hash.digest())

  test("version 5 preserves manual and automatic golden streams across a reload") {
    val actual = Vector(digest(10606,true),digest(10811,false),digest(10301,true))
    assertEquals(actual,Vector(
      "9b2469e44c150fb316a88ee69efd1775b6c07a1bf6c2be9f238c7292c5895374",
      "a5cabbe0338d795cc840e1a4aeb3d05868d15d31d4d6818179bd8c98494bffda",
      "3c6ffd89a20518cd22df4d58ebe7bfeb4ee39bb283fa3e00f40cb9ea060041c2"))
  }
