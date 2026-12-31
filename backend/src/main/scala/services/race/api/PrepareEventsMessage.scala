package services.race.api

import cats.effect.IO
import cats.syntax.all.*
import java.sql.Connection
import java.util.UUID
import java.nio.charset.StandardCharsets.UTF_8
import services.career.objects.apiTypes.CareerSnapshot
import services.catalog.api.GetCourseMessage
import services.catalog.objects.{Catalog,CourseId,CoursePath}
import services.race.objects.*
import services.race.utils.{RaceDay, RaceEngine}
import services.system.api.APIMessage

/** Freeze every rival field from the same snapshot as command eligibility. The returned
  * cold calculation closes over immutable values only and is run after returning the connection.
  */
final case class PrepareEventsMessage(snapshot: CareerSnapshot, selected: Option[CourseId]) extends APIMessage[IO[Vector[RaceResult]]]:
  def plan(connection: Connection): IO[IO[Vector[RaceResult]]] =
    val c = snapshot.career
    val events = c.plans.flatMap(_.courseId).distinct.filterNot(selected.contains).sortBy(_.value)
    if events.isEmpty then IO.pure(IO.pure(Vector.empty))
    else for
      fields <- events.traverse { course =>
        GetCourseMessage(course,Some(c.version)).plan(connection).map { path =>
          val assigned = c.plans.filter(_.courseId.contains(course)).map(_.runnerId).toSet
          val uuid = UUID.nameUUIDFromBytes(s"${c.seed}/${c.turn}/${course.value}".getBytes(UTF_8))
          val setup = RaceDay.setup(c,path,AttemptId(uuid.toString),snapshot.roster.filter(r => assigned(r.runnerId)),
            snapshot.books,None,uuid.getLeastSignificantBits)
          (path,setup)
        }
      }
    yield simulate(snapshot.data,fields)

  private def simulate(data: Catalog, fields: Vector[(CoursePath,RaceSetup)]): IO[Vector[RaceResult]] =
    fields.traverse { (path,setup) =>
      IO.cede *> IO {
        val engine = RaceEngine(setup,data,path)
        engine.result(engine.replay(Vector.empty))
      }
    }
