package services.training

import io.circe.parser.decode
import java.nio.file.{Files, Path}
import services.career.objects.RunnerId
import services.catalog.CatalogFixture
import services.catalog.objects.ActivityKind
import services.training.objects.*
import services.training.utils.{Drills, FieldCourses}

/** Replay recorded Godot physics samples against the same checks as a live checkpoint.
  * Run after tools/backend/career/check_roster_workouts.gd, which needs the private models.
  */
object CheckFieldTraces:
  def main(args: Array[String]): Unit =
    verify(Files.readString(Path.of("target/field-traces.json")))

  private[training] def verify(json: String): Unit =
    val catalog = CatalogFixture.current
    val profiles = decode[Map[String,Map[String,Vector[DrillSample]]]](json).fold(throw _,identity)
    require(profiles.keySet == catalog.profiles.values.map(_.slug).toSet, "Incomplete profile set")
    val trainee = RunnerId(1)
    var count = 0
    for (slug,workouts) <- profiles; kind <- ActivityKind.values do
      val (targets,answers) = FieldCourses.challenge(kind,TrainingSuite.FieldSeed,CatalogFixture.layout)
      val recorded = workouts(kind.toString)
      var session = TrainingSession(TrainingId("offline"),1,kind,TrainingMode.Manual,Vector(trainee),
        Map(trainee -> 0),TrainingSuite.FieldSeed,0,targets,answers,Vector.empty,Drills.Version,Vector.empty)
      require(recorded.size == targets.size,s"$slug, $kind incomplete")
      var elapsed = 0L
      for (sample,i) <- recorded.zipWithIndex do
        elapsed += sample.trace.last.elapsedMs
        require(Drills(CatalogFixture.layout).valid(session,Vector(sample),elapsed),s"Rejected $slug, $kind, section ${i+1}")
        session = session.copy(samples = session.samples :+ sample)
        count += 1
      val report = Drills(CatalogFixture.layout).report(session)
      if kind != ActivityKind.Study then
        require(report.score > .8,s"Low performance for $slug, $kind: ${report.score}")
    println(s"Verified $count campus sections from ${profiles.size} starting profiles in Scala.")
