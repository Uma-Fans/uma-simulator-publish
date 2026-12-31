package services.race

import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.*
import services.race.TacticalFixture.*

class CampusEnduranceSuite extends munit.FunSuite:
  test("cruise lock retains a reserve on every course and surface") {
    for ground <- List(Condition.Firm,Condition.Heavy) do
      val reserves = for
        layout <- FieldFixture.data.courses.values.toVector.sortBy(_.courseId.value)
        style <- Style.values
      yield
        val race = solo(layout.courseId.value,style,RaceSetup.Campus,ground=ground)
        finish(race).hp / race.initial.field.head.hp
      println(f"v5 $ground empty=${reserves.count(_ == 0)}/${reserves.size} reserve min=${100*reserves.min}%.2f%% mean=${100*reserves.sum/reserves.size}%.2f%%")
      assertEquals(reserves.size,552)
      assert(reserves.min > 0)
  }

  private def repeat(race: RaceEngine, on: Int, cycle: Int): Double =
    var state = race.initial
    while state.tick < RaceTrace.MaxTicks && state.field.head.finish.isEmpty do
      val effort = state.tick % cycle < on || state.field.head.metres >= race.track.limits(2)
      state = race.advance(state,Some(forward(state.tick,if effort then 1 else 0)))
    state.field.head.finish.get

  for course <- List(10304,10104,10309,10811) do
    test(s"a controlled closing run beats continuous and pulsed throttle on $course") {
      val rows = for
        style <- Style.values.toVector
        stat <- List(100,300,600,1200)
        seed <- 1L to 12L
      yield
        val race = solo(course,style,RaceSetup.Campus,seed,stamina=stat,guts=stat)
        val last = finish(race,race.track.length / 3).finish.get
        val held = finish(race,race.track.length).finish.get - last
        val repeated = repeat(race,45,60) - last
        val taps = List(2,4,8,12).map(period => repeat(race,1,period)).min - last
        (held,repeated,taps)
      for (label,col) <- List("held" -> rows.map(_._1),"3on1off" -> rows.map(_._2),"taps" -> rows.map(_._3)) do
        println(f"v5 $course $label n=${col.size} wins=${col.count(_ > 0)} min=${col.min}%.4f mean=${col.sum/col.size}%.4f")
      assertEquals(rows.size,192)
      assert(rows.forall(r => r._1 > 1 && r._2 > 0 && r._3 > 0))
  }

  private case class Run(time: Double, position: Double, empty: Double, hp: Double)
  private def sprint(r: RaceEngine, start: RaceState, ticks: Int): Run =
    var s = start
    val release = s.tick + ticks
    var lead = 0.0
    var empty = 0.0
    var reserve = 0.0
    while s.tick < RaceTrace.MaxTicks && s.field.head.finish.isEmpty do
      val m = s.field.head
      val late = r.track.limits(2)
      val next = r.advance(s, Some(forward(s.tick,if s.tick < release || m.metres >= late then 1 else 0)))
      val n = next.field.head
      if m.metres < late && n.metres >= late then
        reserve = m.hp + (n.hp-m.hp)*(late-m.metres)/(n.metres-m.metres)
      if m.hp > 0 && n.hp <= 0 then empty = (r.track.length - n.metres).max(0)
      s = next
      if s.tick == release then lead = n.metres
    Run(s.field.head.finish.get,lead,empty,reserve)

  for course <- List(10303,10304,10305,10104,10309,10811) do
    test(s"two to four second moves buy position with a finite reserve on $course") {
      val samples = for
        stat <- Vector(100,600,1200)
        style <- Style.values
        seed <- 1L to 18L
        setup = solo(course,style,RaceSetup.Campus,seed).setup
        entry = setup.entries.head.copy(stats = Stats(stat,stat,stat,stat,stat))
        race = RaceEngine(setup.copy(entries = Vector(entry)),FieldFixture.data,FieldFixture.geometry(course))
        last = sprint(race,race.initial,0)
        start <- Vector(90.0,race.track.length / 3)
        from = Iterator.iterate(race.initial)(s => race.advance(s,Some(forward(s.tick))))
          .takeWhile(_.tick < RaceTrace.MaxTicks).find(_.field.head.metres >= start).get
        seconds <- Vector(2,3,4)
      yield
        val ticks = seconds * 15
        val move = sprint(race,from,ticks)
        val cruise = (1 to ticks).foldLeft(from)((s,_) => race.advance(s,None))
        (move.position-cruise.field.head.metres,move.time-last.time,move.empty-last.empty,
          (last.hp-move.hp)*100/race.initial.field.head.hp)
      // Each field tried the same six scripts plus the baseline without a burst.
      // Compare scripts within that field, not fastest times across seeds.
      val best = samples.grouped(6).map { trials =>
        val times = 0.0 +: trials.map(_._2)
        times.indexOf(times.min)
      }.toVector
      val distribution = (0 to 6).map(choice => best.count(_ == choice))
      println(s"v5 best $course baseline,90m(2,3,4),third(2,3,4) = ${distribution.mkString(",")}")
      assert(distribution.max < .75 * best.size)
      val loss = samples.map(_._2)
      println(f"v5 burst $course n=${samples.size} lead=${samples.map(_._1).min}%.2f..${samples.map(_._1).max}%.2f wins=${loss.count(_ < 0)} worst=${loss.max}%.3f earlier=${samples.map(_._3).max}%.1f maxCost=${samples.map(_._4).max}%.2f%%")
      assertEquals(samples.size,1296)
      assert(samples.forall(r => r._1 > 3.5 && r._1 < 12 && r._2 < .8 && r._3 < 70 && r._4 < 8))
    }
