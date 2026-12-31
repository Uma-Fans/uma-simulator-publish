package services.training

import java.nio.charset.StandardCharsets.UTF_8
import java.nio.file.Files
import java.util.zip.GZIPInputStream
import scala.util.Using
import services.system.SaveFixture

/** The fixed roster traces use real campus object IDs. No models are required in CI. */
class RecordedFieldSuite extends munit.FunSuite:
  test("all 975 Godot sections pass the same evidence checks as live input") {
    val path = SaveFixture.root.resolve("field-traces.json.gz")
    val bytes = Using.resource(new GZIPInputStream(Files.newInputStream(path)))(_.readAllBytes())
    assertEquals(SaveFixture.hash(bytes),SaveFixture.metadata.get[String]("traces").toOption.get)
    CheckFieldTraces.verify(String(bytes,UTF_8))
  }
