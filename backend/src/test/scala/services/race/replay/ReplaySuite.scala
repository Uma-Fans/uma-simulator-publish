package services.race

import cats.effect.unsafe.implicits.global
import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.nio.file.{Files, Path}
import java.security.MessageDigest
import java.util.HexFormat
import services.career.CareerFixture
import services.race.objects.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.race.utils.RaceEngine

class ReplaySuite extends services.system.DatabaseTest:
  test("both storage engines round-trip identical typed entrants, input ticks and crossing times") {
    val f = CareerFixture(fresh())
    val career = f.start()
    val results = Vector(10301,10310,10602,10606,10811,10507).map { course =>
      val race = FieldFixture.engine(course)
      val setup = race.setup.copy(attemptId = AttemptId("fixture-" + course))
      val actual = RaceEngine(setup, FieldFixture.data, race.track.path)
      val state = actual.replay(FieldFixture.trace)
      val inputs = FieldFixture.trace.filter(_.tick < state.tick)
      val saved = RaceAttempt(career.careerId,1,setup,None,AttemptStatus.Finished,Some(actual.result(state)),
        state.tick,inputs,Vector.empty)
      f.db.transaction(c => RaceAttemptTable.insert(c,saved)).unsafeRunSync()
      val loaded = f.db.read(c => RaceAttemptTable.find(c,career.careerId,setup.attemptId)).unsafeRunSync().get
      assertEquals(loaded,saved)
      val replay = RaceEngine(loaded.setup,FieldFixture.data,race.track.path)
      for stride <- Vector(1,3,10) do
        val keys = loaded.inputs.map(i => i.tick -> i.input).toMap
        var current = replay.initial
        while current.tick < loaded.tick do
          current = replay.advance(current,keys.get(current.tick))
          if current.tick % stride == 0 then replay.snapshot(current)
        assertEquals(replay.result(current),loaded.result.get)
      saved.result.get
    }
    val json = results.asJson.noSpaces
    assertEquals(json,Files.readString(Path.of("src/test/resources/current/replays.json")))
    val digest = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(json.getBytes(UTF_8)))
    val engine = if f.db.local then "sqlite" else "postgres"
    Files.writeString(Path.of(s"target/replay-$engine.json"),json)
    println(s"Replay $engine: $digest")
  }
