package services.race.tables.RaceInputChunkTable

import cats.effect.IO
import io.circe.parser.decode
import io.circe.syntax.*
import java.sql.Connection
import scala.util.Using
import services.career.objects.CareerId
import services.race.objects.{AppliedInput,AttemptId}
import services.race.utils.RaceTrace
import services.system.api.RuleViolation

object RaceInputChunkTable:
  private val verifyFormatSql = "SELECT 1 FROM race_input_chunks WHERE format <> 1 LIMIT 1"
  def verifyFormat(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(verifyFormatSql)) { ps =>
      Using.resource(ps.executeQuery())(rows => RaceTrace.check(!rows.next()))
    }
  }

  // Only the table owning the attempt can append, after an atomic lease and tick comparison.
  private val appendSql =
    "INSERT INTO race_input_chunks(career_id,attempt_id,from_tick,until_tick,format,inputs) VALUES(?,?,?,?,1,?)"
  private[tables] def append(connection: Connection, career: CareerId, id: AttemptId,
      from: Int, until: Int, log: Vector[AppliedInput]): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(appendSql)) { ps =>
        ps.setString(1,career.value)
        ps.setString(2,id.value)
        ps.setInt(3,from)
        ps.setInt(4,until)
        ps.setString(5,log.asJson.noSpaces)
        require(ps.executeUpdate() == 1,"Race input range not written")
      }
    }

  private val loadSql =
    """SELECT from_tick,until_tick,format,inputs FROM race_input_chunks
      |WHERE career_id = ? AND attempt_id = ? ORDER BY from_tick""".stripMargin
  def load(connection: Connection, career: CareerId, id: AttemptId, tick: Int, accepted: Int): IO[Vector[AppliedInput]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(loadSql)) { ps =>
        ps.setString(1,career.value)
        ps.setString(2,id.value)
        Using.resource(ps.executeQuery()) { rows =>
          val builder = Vector.newBuilder[AppliedInput]
          var next = 0
          var last = -1
          while rows.next() do
            val until = rows.getInt(2)
            RaceTrace.check(rows.getInt(1) == next && until > next && until <= tick && rows.getInt(3) == 1)
            val log = decode[Vector[AppliedInput]](rows.getString(4)).fold(_ => throw RuleViolation.incompatible("the race record"),identity)
            last = RaceTrace.validate(next,until,last,log)
            builder ++= log
            next = until
          RaceTrace.check(next == tick && last == accepted)
          builder.result()
        }
      }
    }
