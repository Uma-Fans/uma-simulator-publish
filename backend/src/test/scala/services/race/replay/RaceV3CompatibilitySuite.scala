package services.race

import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.security.MessageDigest
import java.util.HexFormat
import services.race.objects.*
import services.race.utils.{FinishOrder, RaceEngine, RaceTrace}

/** Ordered frames and results captured on 30b8479, including the grid, skill
  * windows, rail contact, changes of direction and a mid-race reload.
  */
class RaceV3CompatibilitySuite extends munit.FunSuite:
  private val trace = Vector(
    (0,1,1,0), (65,1,0,1), (110,1,-1,0), (171,0,0,0), (172,1,0,0),
    (240,0,-1,0), (260,1,0,0), (300,-1,0,0), (308,1,1,1), (359,1,0,0),
    (600,1,-1,0), (634,1,0,0), (950,1,0,1)
  ).zipWithIndex.map { case ((tick,p,s,e),i) => AppliedInput(tick,RaceInput(i,p,s,e)) }

  private def digest(course: Int, manual: Boolean): String =
    val base = FieldFixture.engine(course,human = manual).setup
    val setup = base.copy(physicsVersion = Some(RaceSetup.Tactical),manualMovement = Some(manual))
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

  test("version 3 preserves manual and automatic golden streams across a reload") {
    val actual = Vector(digest(10606,true),digest(10811,false),digest(10301,true))
    assertEquals(actual,Vector(
      "5a894e5ab73f205e41704bc1214f929c416802c2f77570186f5150db784f533d",
      "9f942efe7e75ab53ec038e6e138a2c05182895f3c0a64c732800b95f0eb07993",
      "0472df2977782c5edbdd66165640705ed1c36363db3566903059ee465fae8950"))
  }

  test("v3 still catches the square shoulder corner") {
    val grid = FieldFixture.engine(count = 2).initial.field
    val old = Vector(grid.head.copy(metres = 100,lane = 6),grid.last.copy(metres = 99.3,lane = 6.62))
    val proposed = old.updated(1,old.last.copy(metres = 99.5,actual = 3,speed = 3))
    val hit = services.race.utils.LaneRules.resolve(old,proposed,50,2000,tactical = true).last
    assertEquals(hit.metres,99.37999999999998)
    assertEquals(hit.speed,1.1999999999997444)
  }
