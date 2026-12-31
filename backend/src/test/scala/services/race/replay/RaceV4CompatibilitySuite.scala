package services.race

import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.security.MessageDigest
import java.util.HexFormat
import services.race.objects.*
import services.race.utils.{FinishOrder, RaceEngine, RaceTrace}

/** Ordered frames and results captured on 3877ac6, including the grid, skill
  * windows, rail contact, changes of direction and a mid-race reload.
  */
class RaceV4CompatibilitySuite extends munit.FunSuite:
  private val trace = Vector(
    (0,1,1,0), (65,1,0,1), (110,1,-1,0), (171,0,0,0), (172,1,0,0),
    (240,0,-1,0), (242,1,0,0), (300,-1,0,0), (312,1,1,1), (359,1,0,0),
    (540,0,0,0), (548,1,0,0), (600,1,-1,0), (634,1,0,0), (950,1,0,1)
  ).zipWithIndex.map { case ((tick,p,s,e),i) => AppliedInput(tick,RaceInput(i,p,s,e)) }

  private def digest(course: Int, manual: Boolean): String =
    val base = FieldFixture.engine(course,human = manual).setup
    val setup = base.copy(physicsVersion = Some(RaceSetup.Inertial),manualMovement = Some(manual))
    def engine = RaceEngine(setup,FieldFixture.data,FieldFixture.geometry(course))
    val race = engine
    val log = if manual then trace else Vector.empty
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

  test("version 4 preserves manual and automatic golden streams across a reload") {
    val actual = Vector(digest(10606,true),digest(10811,false),digest(10301,true))
    assertEquals(actual,Vector(
      "d720a883039a0cf3002110b3a71e9dccea72402eb2d90801646d622bde2c7c3a",
      "3083eaf6b13790eabd278793d1479b3f6e7ce155e18d77171b37ee4b6e34ee43",
      "9c384838ec8f085984f9c55f401810bae654e1c99a8ea22357234db443731408"))
  }

  test("rounded shoulder retains its exact slide and recovery trajectory") {
    val race = TacticalFixture.solo(10304, version = RaceSetup.Inertial)
    val grid = FieldFixture.engine(count = 2).initial.field
    val lead = grid.head.copy(metres = 100, lane = 6)
    val me = grid.last.copy(metres = 99.3, lane = 6.62)
    val hit = services.race.utils.LaneRules.resolve(Vector(lead,me),
      Vector(lead,me.copy(metres = 99.5,actual = 3,speed = 3)),50,2000,
      Some(me.runnerId),tactical = true,inertial = true).last
    val seed = race.initial.field.head.copy(metres = hit.metres, previous = me.metres, lane = hit.lane,
      actual = hit.actual, speed = hit.speed, lateral = hit.lateral)
    var state = race.initial.copy(tick = 51,field = Vector(seed))
    val hash = MessageDigest.getInstance("SHA-256")
    for tick <- 51 until 141 do
      hash.update(race.snapshot(state).asJson.noSpaces.getBytes(UTF_8))
      state = race.advance(state,Some(TacticalFixture.forward(tick)))
    assertEquals(HexFormat.of().formatHex(hash.digest()),
      "6c21c448b57cc4d8cc3313386a7fc803b941bdc8dff418c0b111d4ce8a1eb2ae")
  }
