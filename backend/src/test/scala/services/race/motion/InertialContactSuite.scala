package services.race

import scala.math.*
import services.race.objects.Motion
import services.race.utils.{CourseProgress, LaneRules}

class InertialContactSuite extends munit.FunSuite:
  private val race = FieldFixture.engine()
  private def runner(i: Int, metres: Double, lane: Double): Motion =
    race.initial.field(i).copy(metres = metres, previous = metres, lane = lane, lateral = 0, speed = 0, actual = 0)

  private def stride(m: Motion, x: Double, y: Double = 0, scale: Double = 1): Motion =
    val speed = hypot(x * scale, y) * 15
    m.copy(metres = m.metres + x, lane = m.lane + y, lateral = y * 15, speed = speed, actual = speed)

  private def resolve(old: Vector[Motion], intended: Vector[Motion],
      track: Option[CourseProgress] = None): Vector[Motion] =
    LaneRules.resolve(old, intended, 1800, 2400, Some(old.last.runnerId), tactical = true,
      inertial = true, track = track)

  private def clearance(a: Motion, b: Motion): Double =
    hypot(max(0, abs(a.metres - b.metres) - .47), max(0, abs(a.lane - b.lane) - .50)) - .15

  test("rounding frees the square shoulder without permitting a cut through its arc") {
    val lead = runner(0, 100, 6)
    val free = runner(1, 99.3, 6.62)
    val next = stride(free, .12)
    assertEquals(resolve(Vector(lead, free), Vector(lead, next)).last, next)
    val brush = resolve(Vector(lead, free), Vector(lead, stride(free, .2))).last
    println(f"v4 shoulder progress=${brush.metres - free.metres}%.5f m lane=${brush.lane}%.5f speed=${brush.speed}%.5f")
    assert(brush.metres > 99.44 && brush.lane > 6.62)
    assert(clearance(lead, brush) >= -1e-9)
    assert(hypot(brush.metres - free.metres, brush.lane - free.lane) <= .2 + 1e-9)
    assert(brush.speed <= 3.0 + 1e-9)
  }

  test("a shallow chord cannot tunnel between two clear substep endpoints") {
    val lead = runner(0, 100, 6)
    val me = runner(1, 99.45, 6.635)
    assert(clearance(lead, me) > 0 && clearance(lead, stride(me, .1, .02)) > 0)
    assert(clearance(lead, stride(me, .05, .01)) < 0)
    val goal = stride(me, 1, .2)
    val result = resolve(Vector(lead, me), Vector(lead, goal)).last
    assert(result.lane > goal.lane && result.metres < goal.metres)
    assert(hypot(result.metres - me.metres, result.lane - me.lane) <= hypot(1, .2) + 1e-9)
  }

  test("a moving shoulder removes only the inward component, including on bends") {
    val turn = (10 to 2000).find(m => race.track.progress(m, 6, 1, 0) < .98).get
    for course <- List(None, Some(race.track)) do
      val lead = runner(0, turn, 6)
      val me = runner(1, turn, 6.65)
      val scale = course.fold(1.0)(c => 1 / c.progress(turn, me.lane, 1, 0))
      val advance = 1.3 / scale
      val next = stride(me, advance, -.2, scale)
      val result = resolve(Vector(lead, me), Vector(stride(lead, advance), next.copy(speed = next.speed * .9)), course)
      assertEqualsDouble(result.last.metres, result.head.metres, 1e-9)
      assertEqualsDouble(result.last.lane, me.lane, 1e-9)
      assertEqualsDouble(result.last.lateral, 0, 1e-8)
      assertEqualsDouble(result.last.actual, 19.5, 1e-8)
      assertEqualsDouble(result.last.speed, 19.5 * .9, 1e-8)
  }

  test("front contact matches a moving back and fully stops behind a stationary one") {
    for advance <- List(0.0, .8) do
      val lead = runner(0, 101, 6)
      val me = runner(1, 100, 6)
      val result = resolve(Vector(lead, me), Vector(stride(lead, advance), stride(me, 1.45)))
      assertEqualsDouble(result.head.metres - result.last.metres, .62, 1e-9)
      assertEqualsDouble(result.last.actual, advance * 15, 1e-8)
      assertEqualsDouble(result.last.speed, advance * 15, 1e-8)
      assertEqualsDouble(result.last.lane, 6, 1e-9)
  }

  test("prior order reserves the gap, including against a manual player") {
    val a = runner(0, 100, 5)
    // Fifteen 2.5 cm shifts fit in the gap. On slice eight only the
    // higher-priority runner can take the final shift.
    val b = runner(1, 100, 6.025)
    val intended = Vector(stride(a, 1, .25), stride(b, 1, -.25))
    val result = resolve(Vector(a, b), intended)
    assertEqualsDouble(result.head.lane, 5.20, 1e-9)
    assertEqualsDouble(result.last.lane, 5.85, 1e-9)
    assertEqualsDouble(result.last.metres, 101, 1e-9)
    assertEqualsDouble(result.last.speed, 15, 1e-8)
  }

  test("no reverse tunnelling, swaps or free longitudinal drive under lateral contact") {
    val a = runner(0, 101, 5)
    val b = runner(1, 99, 5)
    val headOn = resolve(Vector(a, b), Vector(stride(a, -1.8), stride(b, 1.8)))
    assertEqualsDouble(headOn.head.metres - headOn.last.metres, .62, 1e-9)
    val side = runner(1, 100.45, 5.7)
    val result = resolve(Vector(a, side), Vector(a, stride(side, 0, -.26)))
    assertEqualsDouble(result.last.metres, side.metres, 1e-10)
    assertEqualsDouble(clearance(result.head, result.last), 0, 1e-9)
    assertEqualsDouble(result.last.speed, 0, 1e-8)
  }

  test("a rounded shoulder against the rail cannot push through it or add speed") {
    for direction <- List(-1, 1) do
      val rail = if direction < 0 then .43 else 11.57
      val lead = runner(0, 101, rail - direction * .59)
      val me = runner(1, 100, rail)
      val result = resolve(Vector(lead, me), Vector(lead, stride(me, 1.8)))
      assertEqualsDouble(result.last.lane, rail, 1e-9)
      assertEqualsDouble(clearance(result.head, result.last), 0, 1e-9)
      assertEqualsDouble(result.last.actual, 0, 1e-8)
  }

  test("4096 close approaches preserve separation and each runner's speed budget") {
    val random = new scala.util.Random(4004)
    val a = runner(0, 100, 6)
    val base = runner(1, 100, 6)
    def axis(limit: Double): Double = limit * (2 * random.nextDouble() - 1)
    def move(m: Motion): Motion = stride(m, axis(2), axis(.28))
    for i <- 0 until 4096 do
      val angle = axis(Pi / 2)
      val distance = .15 + (if i % 2 == 0 then 0 else abs(axis(.2)))
      val b = base.copy(metres = 100 - .47 - distance * cos(angle),
        lane = 6 + .5 * signum(angle) + distance * sin(angle))
      val old = Vector(a, b)
      val intended = old.map(move)
      val result = resolve(old, intended)
      assert(clearance(result.head, result.last) >= -1e-8, s"overlap on sample $i")
      for j <- 0 to 1 do
        val m = result(j)
        val speed = hypot(m.metres - old(j).metres, m.lane - old(j).lane) * 15
        assert(speed <= intended(j).actual + 1e-8 && m.actual <= intended(j).actual + 1e-8)
        assert(abs(m.lateral) <= 4.2 + 1e-8)
  }

  test("finished runners keep their finish times and do not obstruct the last stride") {
    val lead = runner(0, 2400, 5).copy(finish = Some(119.0))
    val me = runner(1, 2399, 5)
    val result = resolve(Vector(lead, me), Vector(lead, stride(me, 1.5)))
    assertEquals(result.head, lead)
    assertEqualsDouble(result.last.finish.get, 120 + 1 / 22.5, 1e-10)
    assertEquals(result.last.metres, 2400.0)
  }
