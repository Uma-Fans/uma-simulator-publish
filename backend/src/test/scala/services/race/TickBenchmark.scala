package services.race

import services.race.objects.{RaceInput, RaceSetup}
import services.race.utils.RaceEngine

/** Informational CPU timings. The separate hosted client measures the complete socket path. */
object TickBenchmark:
  def main(args: Array[String]): Unit =
    for version <- Vector(RaceSetup.Progressive, RaceSetup.Tactical, RaceSetup.Inertial, RaceSetup.Campus, RaceSetup.Formation); size <- Vector(2,5,9) do
      val setup = FieldFixture.engine(10606,size).setup.copy(manualMovement = Some(true),
        physicsVersion = Some(version))
      val race = RaceEngine(setup, FieldFixture.data, FieldFixture.geometry(10606))
      for _ <- 0 until 6 do race.replay(FieldFixture.trace)
      val times = new Array[Long](18000)
      var state = race.initial
      var index = 0
      var checksum = 0.0
      while index < times.length do
        if state.field.forall(_.finish.nonEmpty) then state = race.initial
        val t = state.tick
        val input = Some(RaceInput(t,.6,if t % 96 < 18 then -.6 else 0,if t > 1200 then .55 else 0))
        val start = System.nanoTime()
        state = race.advance(state,input)
        val frame = race.snapshot(state)
        times(index) = System.nanoTime()-start
        checksum += frame.field.head.metres
        index += 1
      java.util.Arrays.sort(times)
      def usec(p: Double): Double = times(((times.length-1)*p).toInt) / 1000.0
      println(f"v$version $size runners, 18000 steps including snapshot (us), p50 ${usec(.5)}%.2f p95 ${usec(.95)}%.2f " +
        f"p99 ${usec(.99)}%.2f max ${usec(1)}%.2f, late ${times.count(_ > 66666667L)}, check $checksum%.1f")
