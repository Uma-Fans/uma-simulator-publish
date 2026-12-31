package services.race

import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*
import services.race.TacticalFixture.*
import scala.concurrent.duration.*

class EnduranceV3Suite extends munit.FunSuite:
  // The full route matrix runs millions of steps alongside the other physics suites.
  override val munitTimeout: Duration = 2.minutes

  test("plain W completes every route and style with reserve, preserving the v2 control sample") {
    val courses = FieldFixture.data.courses.values.toVector.sortBy(_.courseId.value)
    assertEquals(courses.size,138)
    for ground <- List(Condition.Firm,Condition.Heavy) do
      var oldEmpty = 0
      for distance <- Distance.values do
        val rows = for
          layout <- courses.filter(_.distance == distance)
          style <- Style.values
        yield
          val old = solo(layout.courseId.value,style,RaceSetup.Progressive,ground = ground)
          val race = solo(layout.courseId.value,style,ground = ground)
          val end = finish(race)
          val v4 = finish(solo(layout.courseId.value,style,RaceSetup.Inertial,ground = ground))
          assertEqualsDouble(v4.hp,end.hp,1e-7)
          assertEqualsDouble(v4.finish.get,end.finish.get,1e-7)
          (finish(old).hp, end.hp / race.initial.field.head.hp)
        val count = rows.count(_._1 <= 0)
        val empty = rows.count(_._2 <= 0)
        val avg = rows.map(_._2).sum * 100 / rows.size
        println(f"$ground $distance n=${rows.size} v2 empty=$count v3/v4 empty=$empty average reserve=$avg%.2f%%")
        oldEmpty += count
        assertEquals(empty,0)
        assert(rows.forall(r => r._2 > 0 && r._2 < 1))
      assertEquals(oldEmpty,if ground == Condition.Firm then 74 else 95)
  }

  test("saving a closing push beats holding right from the gate for mile and longer races") {
    for course <- List(10301,10101,10304,10104,10309,10811) do
      val race = solo(course)
      val length = race.track.length
      val steady = finish(race)
      val held = finish(race,length)
      val late = finish(race,length / 3)
      val reserve = finish(race,300)
      def time(m: Motion): Double = m.finish.get
      println(f"$course W=${time(steady)}%.3f all=${time(held)}%.3f finalThird=${time(late)}%.3f last300=${time(reserve)}%.3f W HP=${steady.hp}%.1f last300 HP=${reserve.hp}%.1f")
      assert(reserve.hp > 0 && reserve.hp < steady.hp)
      assert(time(reserve) < time(steady))
      if length <= 1200 then assert(time(held) < time(late))
      else
        val burst = race.replay(Vector(AppliedInput(0,forward(0,1)), AppliedInput(75,forward(1)))).field.head
        assert(burst.hp > 0 && time(burst) < time(steady))
        assert(held.hp == 0)
        assert(time(late) < time(held) - 1)
        val gains = (1 to 12).map { seed =>
          val run = solo(course,seed = seed.toLong)
          time(finish(run,length)) - time(finish(run,length / 3))
        }
        println(f"$course 12 seeds gain mean=${gains.sum/12}%.3f min=${gains.min}%.3f")
        assert(gains.sum / gains.size > 1 && gains.min > 0)
  }

  test("stamina raises initial HP, guts reduces late cost, full draft saves at most four percent") {
    val normal = solo(10811)
    val tough = solo(10811,guts = 300)
    val trained = solo(10811,stamina = 300)
    assertEqualsDouble(trained.initial.field.head.hp - normal.initial.field.head.hp,142.4,1e-8)
    assert(finish(tough).hp > finish(normal).hp)
    def rate(draft: Double) = EnduranceRules.tacticalRate(20,normal.track,500,false,
      Surface.Turf,Condition.Firm,false,false,0,draft)
    assertEqualsDouble(rate(1)/rate(0),.96,1e-9)
    val pack = FieldFixture.engine(10606,3)
    val runners = pack.initial.field.zipWithIndex.map { (m,i) =>
      m.copy(metres = 104 - i*2, previous = 103 - i*2, lane = 4, actual = 20)
    }
    def wake(field: Vector[Motion]) = EnduranceRules.draft(new RaceFacts(pack.setup,pack.track,
      pack.setup.entries.find(_.runnerId == field.last.runnerId).get,field,3,100,2000,0))
    assertEquals(wake(runners),1.0)
    assertEquals(wake(runners.map(m => m.copy(actual = 0))),0.0)
    assertEquals(wake(runners.updated(2,runners.last.copy(lane = 5))),0.0)
  }

  test("a timed sprint still beats a full hold across four styles and four endurance tiers") {
    for version <- List(RaceSetup.Tactical,RaceSetup.Inertial)
        course <- List(10304,10104,10309,10811) do
      val margins = List(100,300,600,1200).map { stat =>
        val gains = for style <- Style.values.toVector; seed <- 1L to 12L yield
          val race = solo(course,style,version,seed = seed,stamina = stat,guts = stat)
          val all = finish(race,race.track.length)
          val late = finish(race,race.track.length / 3)
          all.finish.get - late.finish.get
        assert(gains.min > 1.0,s"course=$course stat=$stat worst advantage=${gains.min}")
        val mean = gains.sum / gains.size
        println(f"v$version mix $course stamina=guts=$stat final third wins=${gains.count(_ > 0)}/48 mean=$mean%.3f min=${gains.min}%.3f")
        mean
      }
      assert(margins.head > margins.last)
  }

  test("a tactical move during a rush pays both premiums without compounding them") {
    val track = solo(10304).track
    def price(rush: Boolean, effort: Double): Double =
      EnduranceRules.tacticalRate(track.base,track,500,false,
        Surface.Turf,Condition.Firm,rush,false,effort,0)
    val cruise = price(false,0)
    assertEqualsDouble(price(false,1) / cruise,1.84,1e-9)
    assertEqualsDouble(price(true,1) / cruise,2.44,1e-9)
    assertEqualsDouble(price(true,.5) / cruise,1.81,1e-9)
  }

  test("manual drive depends on paid HP above budget and can recover without a new input") {
    def drive(course: Int, excess: Double, late: Double = 0): Double =
      val race = solo(course)
      val before = race.track.limits(2)
      val start = race.initial.field.head
      val m = start.copy(metres = before + late)
      val f = new RaceFacts(race.setup,race.track,race.setup.entries.head,Vector(m),1,1000,start.hp,0)
      EnduranceRules.driveFraction(f,start.hp - excess - .91 * before - 2.05 * late)
    assertEqualsDouble(drive(10101,300),1,1e-9)
    for course <- List(10303,10304,10811) do
      assertEqualsDouble(drive(course,180),1,1e-9)
      assertEqualsDouble(drive(course,230),.5,1e-9)
      assertEqualsDouble(drive(course,280),0,1e-9)
      assertEqualsDouble(drive(course,230,100),.5,1e-9)
  }

  private final case class Outcome(seconds: Double, emptyMetres: Double, reserve: Double, position: Double)

  /** Compare the same gate, reaction delay, style, weather and skill-free field.
    * Sample the lead at release (equal time), HP on entry to the last third
    * (equal distance by interpolation), and actual crossing times.
    */
  private def burstRace(race: RaceEngine, from: RaceState, duration: Int): Outcome =
    val late = race.track.limits(2)
    val release = from.tick + duration
    var s = from
    var reserve = 0.0
    var empty = 0.0
    var position = from.field.head.metres
    while s.tick < RaceTrace.MaxTicks && s.field.head.finish.isEmpty do
      val m = s.field.head
      val pushing = s.tick < release || m.metres >= late
      val next = race.advance(s,Some(forward(s.tick,if pushing then 1 else 0)))
      val n = next.field.head
      if next.tick == release then position = n.metres
      if m.metres < late && n.metres >= late then
        reserve = m.hp + (n.hp - m.hp) * ((late - m.metres) / (n.metres - m.metres))
      if n.hp <= 0 && m.hp > 0 then empty = (race.track.length - n.metres).max(0)
      s = next
    Outcome(s.field.head.finish.get,empty,reserve,position)

  private def trained(course: Int, style: Style, seed: Long, stat: Int): RaceEngine =
    val setup = solo(course,style,seed = seed).setup
    val entry = setup.entries.head.copy(stats = Stats(stat,stat,stat,stat,stat))
    RaceEngine(setup.copy(entries = Vector(entry)),FieldFixture.data,FieldFixture.geometry(course))

  private final case class Move(lead: Double, extraHp: Double, loss: Double, earlierEmpty: Double)
  private final case class Trial(steady: Double, held: Double, late: Double, moves: Vector[Move])

  for course <- List(10303,10304,10305,10104,10309,10811) do
    test(s"short moves buy track position without sacrificing the closing sprint on $course") {
      for stat <- List(100,600,1200) do
        val runs = for style <- Style.values.toVector; seed <- 1L to 18L yield
          val race = trained(course,style,seed,stat)
          val steady = finish(race).finish.get
          val held = finish(race,race.track.length).finish.get
          val late = burstRace(race,race.initial,0)
          val moves = for
            start <- Vector(90.0, race.track.length / 3)
            from = Iterator.iterate(race.initial)(s => race.advance(s,Some(forward(s.tick))))
              .takeWhile(_.tick < RaceTrace.MaxTicks).find(_.field.head.metres >= start).get
            seconds <- Vector(3,4,5)
          yield
            val ticks = 15 * seconds
            val end = burstRace(race,from,ticks)
            val rolling = (1 to ticks).foldLeft(from)((s,_) => race.advance(s,None))
            val lead = end.position - rolling.field.head.metres
            val extraHp = (late.reserve - end.reserve) * 100 / race.initial.field.head.hp
            val move = Move(lead,extraHp,end.seconds - late.seconds,end.emptyMetres - late.emptyMetres)
            val context = s"$course stat=$stat $style seed=$seed start=$start seconds=$seconds $move"
            assert(move.lead > 3.5 && move.lead < 9,context)
            // A change of arrival tick on a downhill can yield a net saving.
            assert(move.extraHp < 8,context)
            assert(end.seconds < steady && move.loss < .8 && move.earlierEmpty < 70,context)
            move
          Trial(steady,held,late.seconds,moves)
        val samples = runs.flatMap(_.moves)
        def avg(xs: Vector[Double]): Double = xs.sum / xs.length
        val deltas = samples.map(_.loss)
        val cost = avg(samples.map(_.extraHp))
        val closing = avg(runs.map(_.late))
        println(f"burst $course $stat W=${avg(runs.map(_.steady))}%.3f all=${avg(runs.map(_.held))}%.3f " +
          f"last=$closing%.3f burst=${closing + avg(deltas)}%.3f lead=${avg(samples.map(_.lead))}%.2f " +
          f"min=${samples.map(_.lead).min}%.2f extraHP=$cost%.2f%% loss=${avg(deltas)}%.3f " +
          f"max=${deltas.max}%.3f earlierEmpty=${samples.map(_.earlierEmpty).max}%.1f wins=${deltas.count(_ < 0)}")
        assertEquals(samples.size,432)
        assert(cost > 0 && cost < 4.8 && avg(deltas) < .5)
        assert(runs.forall(r => r.late < r.held))
        if stat >= 600 || Set(10303,10304,10305).contains(course) then
          assert(avg(deltas) < -.15 && deltas.count(_ < 0) >= samples.size * .80)
    }

  test("releasing for one second between repeated three-second pushes does not reset fatigue") {
    val margins = for
      course <- List(10304,10104,10309,10811)
      style <- Style.values.toList
      stat <- List(100,600,1200)
    yield
      val race = trained(course,style,42L,stat)
      var s = race.initial
      while s.tick < RaceTrace.MaxTicks && s.field.head.finish.isEmpty do
        val push = s.tick % 60 < 45 || s.field.head.metres >= race.track.limits(2)
        s = race.advance(s,Some(forward(s.tick,if push then 1 else 0)))
      s.field.head.finish.get - finish(race,race.track.length / 3).finish.get
    println(f"3s on, 1s off: closing wins=${margins.count(_ > 0)}/${margins.size} min=${margins.min}%.3f")
    assert(margins.min > 0)
  }
