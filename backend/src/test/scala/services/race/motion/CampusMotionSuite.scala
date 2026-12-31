package services.race

import scala.math.*
import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*
import services.race.TacticalFixture.*

class CampusMotionSuite extends munit.FunSuite:
  private val race = solo(10301,version=RaceSetup.Campus)
  private val entry = race.setup.entries.head
  private val stats = RaceInitialization.adjust(entry,race.track.layout,Condition.Firm,Map.empty)
  private val start = race.initial.field.head.copy(metres=100,previous=98.7,speed=20,actual=20,dash=false)
  private def stride(m: Motion, input: RunnerIntent, normal: Double = 20): Motion =
    val f = new RaceFacts(race.setup,race.track,entry,Vector(m),1,100,start.hp,0)
    val step = new CampusMotion(f,m,input,stats,normal,.30,0,1.0/15)
    new InertialContact(Vector(m),Vector(m),Some(race.track),Some(step)).resolve(100,race.track.length).head

  test("campus pull, coast, braking, reverse and a distinct conserve gear") {
    val gas = RunnerIntent(1,0,1)
    val w = RunnerIntent(1,0,0)
    val fast = Vector.iterate(start,9)(m => stride(m,gas))
    assertEqualsDouble(fast(3).speed,21.3,1e-9)
    assertEqualsDouble(fast(7).speed,22.8,1e-9)
    val coast = Vector.iterate(fast.last,12)(m => stride(m,w))
    assertEquals(coast.indexWhere(_.speed == 20),10)
    val lower = Vector.iterate(fast.last,21)(m => stride(m,RunnerIntent(.8,0,0)))
    assertEquals(lower.indexWhere(_.speed == 16),18)
    val stopped = Vector.iterate(start,20)(m => stride(m,RunnerIntent(0,0,1)))
    assertEquals(stopped.indexWhere(_.speed == 0),17)
    assertEqualsDouble(stopped.last.metres-start.metres,9.84,.01)
    assert(stopped(17).hp < stopped(16).hp && stopped(17).hp == stopped.last.hp)
    val reversed = Vector.iterate(start,23)(m => stride(m,RunnerIntent(-1,0,0)))
    assert(reversed(15).metres > reversed(14).metres && reversed(18).speed < 1)
    assert(reversed.last.metres < reversed(17).metres)
    val slow = Vector.iterate(start.copy(speed=16,actual=16),31)(m => stride(m,RunnerIntent(.8,0,0)))
    assert((start.hp-slow.last.hp)/(slow.last.metres-start.metres) < .6)
    println(f"v5 tap=${fast(3).speed}%.3f full=${fast.last.speed}%.3f coast=10/18 ticks stop=${stopped.last.metres-100}%.5f m")
  }

  test("a world turn follows the arc, skill 28 and 35 only help an intended turn") {
    for deg <- List(5,15,29) do
      val angle = toRadians(deg)
      val axes = RunnerIntent(cos(angle),sin(angle),0)
      val arc = Vector.iterate(start,5)(m => stride(m,axes))
      val end = arc.last
      assertEqualsDouble(end.lateral,20*sin(angle),1e-8)
      assertEqualsDouble(end.speed,20,1e-9)
      assertEqualsDouble(end.corner,0,1e-9)
      if deg == 15 then
        assertEqualsDouble(arc(1).lane - start.lane,.16142,.0001)
        assertEqualsDouble(arc(1).heading,3.65/15,1e-8)
      println(f"v5 turn=$deg lateral=${end.lateral}%.6f first=${arc(1).lane-start.lane}%.6f")
    val d = RunnerIntent(0,1,0)
    val cut = stride(start,d)
    assert(cut.corner > 0 && cut.speed < 20 && cut.heading < Pi/2)
    for (kind,amount) <- List((28,.1),(35,.85)) do
      val buff = start.copy(effects = Vector(ActiveEffect(SkillId(200452),kind,amount,200,0,0)))
      assert(stride(buff,d).heading > cut.heading)
      assertEquals(stride(buff,RunnerIntent(1,0,0)).lane,start.lane)
    val side = stride(start.copy(speed=0,actual=0),d)
    assertEquals(side.metres,start.metres)
    assert(side.lane > start.lane && side.hp < start.hp)
  }

  test("all course segments preserve world bearing, including signed yaw wraps and fitted ovals") {
    var segments = 0
    var fitted = 0
    var error = 0.0
    var metric = 0.0
    for course <- FieldFixture.data.courses.values do
      val r = solo(course.courseId.value,version=RaceSetup.Campus)
      val sign = if course.direction == Direction.Right then -1 else 1
      var differs = false
      for (p,q) <- r.track.path.points.zip(r.track.path.points.tail) do
        val span = q.metres - p.metres
        val delta = CampusMotion.wrap(q.yaw-p.yaw)
        if abs(delta/span-p.curvature) > 1e-6 then differs = true
        val station = p.metres + .4*span
        val y = r.track.path.width*.65
        val angle = if segments%2 == 0 then Pi/12 else -Pi/12
        val m = start.copy(metres=station,lane=y,heading=angle,previous=station-1)
        val f = new RaceFacts(r.setup,r.track,r.setup.entries.head,Vector(m),1,100,m.hp,0)
        val plan = new CampusMotion(f,m,RunnerIntent(cos(angle),sin(angle),0),stats,20,.30,0,1.0/15)
        plan.propose(station,y,0)
        val origin = p.yaw + delta*.4
        val end = origin + delta*plan.forward/span
        val offset = y - r.track.path.width*.5
        val dx = (q.x-p.x)*plan.forward/span + sign*((offset+plan.side)*cos(end)-offset*cos(origin))
        val dz = (q.z-p.z)*plan.forward/span + sign*((offset+plan.side)*sin(end)-offset*sin(origin))
        error = max(error,abs(CampusMotion.wrap(atan2(dx,-dz)-origin-sign*angle)))
        metric = max(metric,abs(hypot(plan.forward*(1+abs(p.curvature)*y),plan.side)*150-20))
        segments += 1
      if differs then fitted += 1
    println(f"v5 paths=138 segments=$segments fitted=$fitted maxYaw=$error%.9f maxSpeedError=$metric%.12f")
    assertEquals(fitted,62)
    assert(error < .0001 && metric < 1e-7)
  }

  test("partial replays preserve heading, braking, fatigue and safety stops") {
    val log = Vector((0,1,0,1),(70,1,1,0),(74,1,-1,0),(76,0,0,0),(77,1,0,1),
      (104,0,0,0),(134,1,0,0)).zipWithIndex.map { case ((t,x,y,e),i) =>
      AppliedInput(t,RaceInput(i,x,y,e),hardStop = Option.when(t == 104)(true))
    }
    val stop = race.replay(log,105).field.head
    assert(stop.speed == 0 && stop.actual == 0 && stop.recoverySpeed == 0)
    val other = solo(10301,version=RaceSetup.Campus)
    assertEquals(other.replay(log),race.replay(log))
    var s = other.replay(log,73)
    while s.tick < 151 do s = other.applyEvent(s,log.find(_.tick == s.tick))
    assertEquals(s,race.replay(log,151))
  }
