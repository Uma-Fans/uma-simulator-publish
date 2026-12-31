package services.race

import services.catalog.CatalogFixture
import services.catalog.objects.*
import services.career.objects.RunnerId
import services.race.objects.*
import services.race.utils.*

/** Independent examples for each of the pinned skill variants. No database or random success roll. */
class SkillScenariosSuite extends munit.FunSuite:
  private val data = CatalogFixture.current
  private val code = SkillCompiler.compile(data.skills)
  private val tracks = Vector(10301, 10310, 10501, 10602, 10606, 10811).map { id =>
    val c = CourseId(id)
    id -> new CourseProgress(data.courses(c), CatalogFixture.path(c))
  }.toMap
  private val main = data.profiles(ProfileId(100101))
  private val entries = Vector.tabulate(9)(i => RaceEntry(RunnerId(i + 1), main.profileId,
    if i == 0 || i % 2 == 1 then Style.PaceChaser else Style.FrontRunner,
    main.stats, main.aptitudes, Vector.empty))
  private val base = RaceSetup(AttemptId("skill"), CourseId(10606), None, entries,
    231, Condition.Firm, 1, 1, data.version, tracks(10606).path.version, 42)
  private val start = RaceEngine(base, data, tracks(10606).path).initial.field.sortBy(_.runnerId.value)
  private val clean = start.head.history
  private val busy = SkillHistory(Map.empty, Set.empty, 3, 3, 30, 30, 30, 30, 30)

  /** Numbers are metres from the gate and metres to the next competitor in each direction. */
  private case class Example(m: Double = 1250, rank: Int = 3, course: Int = 10606, style: Int = 2,
      gap: Double = 1, prior: Int = 1, spurt: Int = 2, history: SkillHistory = busy,
      timed: Boolean = false, tick: Int = 1000, behind: Boolean = true, hp: Double = 700,
      delayed: Boolean = false, closing: Boolean = true):
    def facts: RaceFacts =
      val track = tracks(course)
      val me = entries.head.copy(style = Style.fromOrdinal(style - 1))
      val grid = base.copy(courseId = CourseId(course), pathVersion = track.path.version,
        entries = me +: (if delayed then entries.tail.map(_.copy(style = Style.LateSurger)) else entries.tail),
        condition = if delayed then Condition.Soft else Condition.Firm,
        weather = if delayed then 3 else 1, season = if delayed then 2 else 1)
      val runner = start.head.copy(metres = m, lane = 4, lateral = if closing then .3 else 0,
        previous = m - 1, actual = if closing then 20 else 16, rank = (rank + prior).min(9),
        hp = hp, sprinting = spurt > 0, spurt = Option.when(spurt > 0)(Spurt(m - 10, 22, spurt)), history = history)
      val others = start.tail.zipWithIndex.map { (o,i) =>
        val places = if i < rank - 1 then rank - i - 1 else rank - i - 2
        val lane = if places == 1 then 4.55 else if places == -1 && behind then 3.5 else 4.0
        o.copy(metres = m + places * gap, lane = lane, actual = 18.0,
          rushUntil = if places == -1 && behind then tick + 5 else -1)
      }
      new RaceFacts(grid, track, me, others.patch(rank - 1, Vector(runner), 0),
        rank, tick, 1000, if delayed then .09 else .03)

  private def scenarios: Map[Int, Example] =
    def cases(e: Example, keys: Int*): Vector[(Int, Example)] = keys.toVector.map(_ -> e)
    val mid = Example()
    val early = Example(200, style = 1)
    val lastBend = Example(1800)
    val straight = Example(1875)
    val late = Example(2200)
    val random = Example(timed = true)
    val long = Example(2600, course = 10811)
    val sprint = Example(550, course = 10301)
    val wide = Example(1875, gap = 4)
    val wonBefore = busy.copy(used = Map(2030610 -> 10, 2030710 -> 30))
    val boost = busy.copy(used = Map(2037810 -> -1))
    val all =
      cases(mid, 1002811, 106210, 1006210, 2001520, 2001720, 2002120, 2002820, 2003820,
        2004320, 2004820, 2007710, 2011620, 2013320, 2015320, 2015910, 2016110,
        1202410, 1012711) ++
      cases(mid.copy(rank = 6), 100710, 1000710) ++
      cases(mid.copy(rank = 1), 100910, 1000210, 1000910) ++
      cases(mid.copy(rank = 2, m = 1200), 1002110) ++
      cases(mid.copy(m = 580), 2003520) ++
      cases(mid.copy(prior = -1), 2004720) ++
      cases(mid.copy(style = 3), 2037810) ++
      cases(mid.copy(style = 1, m = 1150), 2012820) ++
      cases(mid.copy(style = 4), 2014720, 2014920) ++
      cases(mid.copy(style = 1, m = 840, rank = 1, gap = 3), 106610, 1006610) ++
      cases(early, 2005320, 2012620) ++
      cases(lastBend, 101810, 1000110, 1000410, 1001010, 1001311, 1001510, 1001810,
        2007320, 1001610, 1005810, 1001910) ++
      cases(lastBend.copy(history = clean), 1001611) ++
      cases(lastBend.copy(rank = 1), 1002010) ++
      cases(lastBend.copy(history = boost), 1009710) ++
      cases(straight, 101110, 1000310, 1001110, 1001410, 1001710, 1001210, 1104510,
        1006710, 1105810, 2004920) ++
      cases(straight.copy(rank = 1), 101410) ++
      cases(straight.copy(spurt = 0), 1001411) ++
      cases(straight.copy(style = 3), 1000311) ++
      cases(wide, 1003310, 1006711) ++
      cases(wide.copy(rank = 8), 1003311) ++
      cases(late, 100810, 1000610, 1000810, 1000510, 106611, 1006611) ++
      cases(late.copy(rank = 1, gap = 4), 1000211) ++
      cases(late.copy(m = 2000), 1007711) ++
      cases(late.copy(m = 2100), 1009711) ++
      cases(sprint, 1002810, 2001420) ++
      cases(sprint.copy(m = 300, rank = 1), 2030610) ++
      cases(sprint.copy(m = 410, rank = 1), 2030710) ++
      cases(Example(350, 1, 10501), 2030611, 2000120) ++
      cases(Example(480, 1, 10501), 2030711) ++
      cases(sprint.copy(m = 655, history = wonBefore), 1012010) ++
      cases(sprint.copy(m = 655), 1012011) ++
      cases(mid.copy(course = 10602), 2010620, 2010720) ++
      cases(long, 1001310, 2012120) ++
      cases(long.copy(m = 2800), 1007710, 1012710) ++
      cases(long.copy(m = 2400), 2024820) ++
      cases(long.copy(m = 2900, style = 1), 2028220) ++
      cases(random, 104510, 1004510, 2003320, 2003420, 2003620, 2004520, 2005020, 2005120,
        2005620, 2005720, 2005820, 2007120, 2007220, 2008710, 2008810, 2011020, 2011120,
        2011220, 2011320, 2013120, 2013520, 2013720, 2019020, 2038020, 2038021) ++
      cases(random.copy(rank = 6), 2011520, 2037920) ++
      cases(random.copy(style = 1), 2005420, 2012420, 2023920, 2032020) ++
      cases(random.copy(style = 1, rank = 1), 2005520) ++
      cases(random.copy(style = 3, rank = 6), 2005920, 2006020, 2013820, 2016920) ++
      cases(random.copy(style = 4), 2006320) ++
      cases(random.copy(course = 10602), 2010520) ++
      cases(random.copy(course = 10602, rank = 6), 2007020) ++
      cases(random.copy(course = 10301), 2009620, 2010020) ++
      cases(random.copy(course = 10310), 2016820) ++
      cases(random.copy(course = 10811), 2007420, 2020120, 2021920, 2027720) ++
      cases(random.copy(course = 10811, rank = 1, gap = 4), 2011920)
    assertEquals(all.size, all.toMap.size)
    all.toMap

  private val earlier = Map(
    1000310 -> Example(1670, 2), 1000311 -> Example(1670, 2), 2006320 -> Example(1650, 7),
    1001610 -> Example(900), 1001210 -> Example(1720, 5), 1000510 -> Example(1680, 2),
    2024820 -> Example(1970, 2, 10811), 1007710 -> Example(1970, 2, 10811), 1007711 -> Example(1500, 2)
  )

  test("all 137 groups can fire in the intended circumstances and suppress a second use") {
    val cases = scenarios
    assertEquals(cases.keySet, code.values.flatten.map(_.key).toSet)
    val positive = scala.collection.mutable.Set.empty[Predicate]
    val negative = scala.collection.mutable.Set.empty[Predicate]
    val hits = scala.collection.mutable.Set.empty[Int]
    val ineligible = Vector(
      Example(0, 9, 10310, 4, gap = 15, prior = 0, spurt = 0, history = clean,
        tick = 0, behind = false, hp = 0, delayed = true, closing = false),
      Example(150, 1, 10501, 1, prior = 0, spurt = 0, history = clean, tick = 0),
      Example(2380, 5, 10606, 2, gap = 1, prior = 0, spurt = 0, history = clean, closing = false),
      Example(1450, 7, 10602, 3, prior = 0, spurt = 0, history = clean, closing = false),
      Example(1700, 3, 10606, 1, prior = 0, spurt = 0, history = clean, closing = false)
    ).map(_.facts)
    for (key, chosen) <- cases.toVector.sortBy(_._1) do
      val ts = code(SkillId(key / 10)).map(t => SkillCompiler.windows(t, tracks(chosen.course), 1, 231))
      val test = ts(key % 10)
      val events = test.when.flatten.flatMap(_.windows)
      assertEquals(events.nonEmpty, chosen.timed, s"window $key")
      val example = events.headOption.fold(chosen)(m => chosen.copy(m = m))
      val startHistory = example.history
      val noHistory = example.copy(history = clean).facts
      def witness(f: RaceFacts, branches: Vector[Vector[SkillCondition]]): Unit =
        for c <- branches.flatten do
          if c.accepts(f, test.continuation) then positive += c.name
          if ineligible.exists(x => !c.accepts(x, false)) then negative += c.name
      val history =
        if test.before.nonEmpty then
          val before = earlier(key).copy(tick = 600).facts
          witness(before, test.before)
          val (pending, active) = SkillActivation.activate(Vector(test), before)
          assert(pending.pending.contains(key) && active.isEmpty, s"latch $key")
          assert(ineligible.exists(f => !SkillActivation.activate(Vector(test), f)._1.pending(key)))
          startHistory.copy(pending = pending.pending)
        else if test.continuation then
          assertEquals(SkillActivation.activate(Vector(test), noHistory)._2.size, 0)
          val first = ts.head
          val prior = cases(first.key)
          val point = first.when.flatten.flatMap(_.windows).headOption.getOrElse(prior.m)
          val (saved, fired) = SkillActivation.activate(Vector(first), prior.copy(m = point, tick = 400).facts)
          assertEquals(fired, Vector(first))
          startHistory.copy(used = saved.used)
        else startHistory
      val f = example.copy(history = history).facts
      witness(f, test.when)
      val (updated, fired) = SkillActivation.activate(ts, f)
      assertEquals(fired.map(_.key), Vector(key), s"scenario $key at ${f.runner.metres}m")
      assertEquals(updated.used(key), example.tick)
      val again = example.copy(history = updated, tick = example.tick + 1).facts
      assertEquals(SkillActivation.activate(ts, again)._2.size, 0, s"repeat $key")
      if !test.when.flatten.forall(_.name == Predicate.always) then
        assert(ineligible.exists(x => SkillActivation.activate(Vector(test), x)._2.isEmpty), s"negative $key")
      val effects = SkillActivation.effects(f, fired)
      assert(effects.nonEmpty, s"no targets $key")
      for effect <- test.group.effects do
        val targets = effect.target match
          case 0 => Vector(RunnerId(1))
          case 9 => f.field.take(f.order - 1).takeRight(effect.detail).map(_.runnerId)
          case 10 => f.field.drop(f.order).take(effect.detail).map(_.runnerId)
          case 18 => Vector(2,4,6,8).map(RunnerId.apply)
          case 20 => Vector(f.field(f.order).runnerId)
        assertEquals(SkillActivation.targets(f, effect), targets, s"target $key")
        for id <- targets do
          val e = effects.find((r,a) => r == id && a.kind == effect.kind && a.value == effect.amount / 10000.0)
            .getOrElse(fail(s"missing effect $key on $id"))._2
          hits += e.kind
          val ticks = (test.group.baseTime.toLong * f.track.layout.length * 15 + 9999999) / 10000000
          val expiry = if test.group.baseTime < 0 then Int.MaxValue else example.tick + ticks.toInt.max(1)
          assertEquals(e.expires, expiry, s"duration $key")
      for term <- test.when.flatten if term.windows.nonEmpty do
        val point = term.windows.head
        assert(!term.accepts(example.copy(m = point - .001).facts, false))
        assert(term.accepts(example.copy(m = point + 9.999).facts, false))
        assert(!term.accepts(example.copy(m = point + 10).facts, false))
    assertEquals(positive.toSet, Predicate.values.toSet)
    assertEquals(negative.toSet, Predicate.values.toSet - Predicate.always)
    assertEquals(hits.size, 15)
  }

  test("final-phase debuffs remain in the race program after initialization") {
    for id <- Vector(10661, 100661) do
      val first = entries.head.copy(skills = Vector(SkillId(id)))
      val engine = RaceEngine(base.copy(entries = Vector(first, entries(1))), data, tracks(10606).path)
      def field(m: Double) = start.take(2).zipWithIndex.map { (r,i) =>
        r.copy(metres = m - i * 5, previous = m - i * 5 - 1, hp = 2000, actual = 20, speed = 20, dash = false)
      }
      val mid = engine.advance(engine.initial.copy(tick = 600, field = field(830)), None)
      assertEquals(mid.field.head.history.used.keySet, Set(id * 10))
      val last = field(2050).updated(0, field(2050).head.copy(history = mid.field.head.history))
      val effect = engine.advance(mid.copy(tick = 1600, field = last), None).field.head.effects.head
      assertEquals(effect.kind, 21)
      assertEquals(effect.value, -.05)
      assertEquals(effect.expires, Int.MaxValue)
  }
