package services.race.tables.RaceAttemptTable

import cats.effect.IO
import cats.syntax.all.*
import io.circe.parser.decode
import io.circe.syntax.*
import java.sql.{Connection,ResultSet}
import scala.util.Using
import services.career.objects.CareerId
import services.race.objects.*
import services.race.tables.RaceInputChunkTable.RaceInputChunkTable
import services.race.utils.RaceTrace
import services.system.api.RuleViolation

/** Headers never load input ranges. A complete attempt always has a verified trace. */
object RaceAttemptTable:
  private def definition(a: RaceAttempt): String = RaceDefinition(a.setup,a.goal,a.otherEvents).asJson.noSpaces

  private def decodeRow(row: ResultSet): RaceAttemptHeader =
    val career = CareerId(row.getString("career_id"))
    val id = AttemptId(row.getString("id"))
    val tick = RaceTick.fromInt(row.getInt("tick")).fold(_ => throw RuleViolation.incompatible("the race tick"),identity)
    val turn = row.getInt("turn")
    val status = AttemptStatus.fromString(row.getString("status")).fold(_ => throw RuleViolation.incompatible("the race status"),identity)
    RaceTrace.check(row.getInt("state_format") == 2 && row.getInt("result_format") == 1)
    val frozen = decode[RaceDefinition](row.getString("state")).fold(_ => throw RuleViolation.incompatible("the race record"),identity)
    val result = Option(row.getString("result_json")).map(s => decode[RaceResult](s).fold(_ => throw RuleViolation.incompatible("the race record"),identity))
    val last = row.getInt("last_sequence")
    RaceTrace.check(last == -1 || (tick.value > 0 && RaceLimits.Sequence.contains(last)))
    val attempt = RaceAttemptHeader(career,turn,frozen.setup,frozen.goal,status,result,tick,last,frozen.otherEvents)
    RaceTrace.check(attempt.setup.attemptId == id && (status == AttemptStatus.Pending) == attempt.result.isEmpty &&
      attempt.result.forall(r => r.attemptId == id && r.ticks == tick.value && r.courseId == attempt.setup.courseId))
    attempt

  private val insertSql =
    """INSERT INTO race_attempts(career_id,id,turn,tick,status,state,state_format,last_sequence,result_json)
      |VALUES(?,?,?,?,?,?,2,?,?)""".stripMargin
  def insert(connection: Connection, attempt: RaceAttempt): IO[Unit] =
    IO.blocking {
      RaceSetup.validate(attempt.setup).fold(_ => throw RuleViolation.incompatible("the race setup"), _ => ())
      val last = RaceTrace.validate(0,attempt.tick,-1,attempt.inputs)
      Using.resource(connection.prepareStatement(insertSql)) { ps =>
        ps.setString(1,attempt.careerId.value)
        ps.setString(2,attempt.setup.attemptId.value)
        ps.setInt(3,attempt.turn)
        ps.setInt(4,attempt.tick)
        ps.setString(5,attempt.status.toString)
        ps.setString(6,definition(attempt))
        ps.setInt(7,last)
        ps.setString(8,attempt.result.map(_.asJson.noSpaces).orNull)
        require(ps.executeUpdate() == 1,"Attempt not inserted")
      }
    } *> IO.whenA(attempt.tick > 0)(RaceInputChunkTable.append(connection,attempt.careerId,
      attempt.setup.attemptId,0,attempt.tick,attempt.inputs))

  private val headerSql =
    """SELECT career_id,id,turn,tick,status,state,state_format,last_sequence,result_json,result_format
      |FROM race_attempts WHERE career_id = ? AND id = ?""".stripMargin
  def header(connection: Connection, career: CareerId, id: AttemptId): IO[Option[RaceAttemptHeader]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(headerSql)) { ps =>
        ps.setString(1,career.value)
        ps.setString(2,id.value)
        Using.resource(ps.executeQuery()) { rows =>
          Option.when(rows.next())(decodeRow(rows))
        }
      }
    }

  /** Use the header from this same snapshot, after checking access to the attempt. */
  def withInputs(connection: Connection, a: RaceAttemptHeader): IO[RaceAttempt] =
    RaceInputChunkTable.load(connection,a.careerId,a.setup.attemptId,a.tick.value,a.lastSequence).map { log =>
      RaceAttempt(a.careerId,a.turn,a.setup,a.goal,a.status,a.result,a.tick.value,log,a.otherEvents)
    }

  def find(connection: Connection, career: CareerId, id: AttemptId): IO[Option[RaceAttempt]] =
    header(connection,career,id).flatMap(_.traverse(withInputs(connection,_)))

  private def time(connection: Connection): String =
    if connection.getMetaData.getDatabaseProductName == "PostgreSQL" then
      "floor(extract(epoch from clock_timestamp()) * 1000)::bigint"
    else "CAST(unixepoch('subsec') * 1000 AS INTEGER)"

  private val claimSql = (now: String) =>
    s"""UPDATE race_attempts SET controller = ?, held_until = $now + 5000
       |WHERE career_id = ? AND id = ? AND status = 'Pending' AND state_format = 2
       |AND (controller IS NULL OR held_until <= $now)""".stripMargin
  def claim(connection: Connection, career: CareerId, id: AttemptId, controller: String): IO[Boolean] =
    IO.blocking {
      Using.resource(connection.prepareStatement(claimSql(time(connection)))) { ps =>
        ps.setString(1,controller)
        ps.setString(2,career.value)
        ps.setString(3,id.value)
        ps.executeUpdate() == 1
      }
    }

  // Advance the cursor and append its suffix in the same transaction.
  private val checkpointSql = (now: String) =>
    s"""UPDATE race_attempts SET tick = ?, last_sequence = ?, held_until = $now + 5000
       |WHERE career_id = ? AND id = ? AND status = 'Pending' AND tick = ?
       |AND controller = ? AND held_until > $now AND state_format = 2 AND last_sequence = ?""".stripMargin
  def checkpoint(connection: Connection, previous: RaceAttempt, tick: Int,
      inputs: Vector[AppliedInput], controller: String): IO[Boolean] =
    IO.defer {
      RaceTrace.check(!connection.getAutoCommit && tick > previous.tick && inputs.startsWith(previous.inputs))
      val suffix = inputs.drop(previous.inputs.size)
      val last = previous.inputs.lastOption.fold(-1)(_.input.sequence)
      val accepted = RaceTrace.validate(previous.tick,tick,last,suffix)
      IO.blocking {
        Using.resource(connection.prepareStatement(checkpointSql(time(connection)))) { ps =>
          ps.setInt(1,tick)
          ps.setInt(2,accepted)
          ps.setString(3,previous.careerId.value)
          ps.setString(4,previous.setup.attemptId.value)
          ps.setInt(5,previous.tick)
          ps.setString(6,controller)
          ps.setInt(7,last)
          ps.executeUpdate() == 1
        }
      }.flatTap { won =>
        IO.whenA(won)(RaceInputChunkTable.append(connection,previous.careerId,previous.setup.attemptId,
          previous.tick,tick,suffix))
      }
    }

  private val finishSql = (now: String) =>
    s"""UPDATE race_attempts SET status = 'Finished',result_json = ?,controller = NULL,held_until = 0
       |WHERE career_id = ? AND id = ? AND status = 'Pending' AND tick = ? AND state_format = 2
       |AND controller = ? AND held_until > $now AND last_sequence = ?""".stripMargin
  def finish(connection: Connection, frozen: RaceAttempt, result: RaceResult, controller: String): IO[Boolean] =
    IO.blocking {
      Using.resource(connection.prepareStatement(finishSql(time(connection)))) { ps =>
        ps.setString(1,result.asJson.noSpaces)
        ps.setString(2,frozen.careerId.value)
        ps.setString(3,result.attemptId.value)
        ps.setInt(4,result.ticks)
        ps.setString(5,controller)
        ps.setInt(6,frozen.inputs.lastOption.fold(-1)(_.input.sequence))
        ps.executeUpdate() == 1
      }
    }

  private val supersedeSql =
    """UPDATE race_attempts SET status = 'Superseded'
      |WHERE career_id = ? AND id = ? AND state_format = 2 AND status = 'Finished'""".stripMargin
  def supersede(connection: Connection, prior: RaceAttempt): IO[Boolean] =
    IO.blocking {
      Using.resource(connection.prepareStatement(supersedeSql)) { ps =>
        ps.setString(1,prior.careerId.value)
        ps.setString(2,prior.setup.attemptId.value)
        ps.executeUpdate() == 1
      }
    }

  private val releaseSql =
    "UPDATE race_attempts SET controller = NULL, held_until = 0 WHERE career_id = ? AND id = ? AND controller = ?"
  def release(connection: Connection, career: CareerId, id: AttemptId, controller: String): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(releaseSql)) { ps =>
        ps.setString(1,career.value)
        ps.setString(2,id.value)
        ps.setString(3,controller)
        ps.executeUpdate()
        ()
      }
    }

  private val historySql =
    """SELECT career_id,id,turn,tick,status,state,state_format,last_sequence,result_json,result_format
      |FROM race_attempts WHERE career_id = ? AND status <> 'Pending' ORDER BY turn,id""".stripMargin
  def history(connection: Connection, career: CareerId): IO[Vector[RaceAttemptHeader]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(historySql)) { ps =>
        ps.setString(1, career.value)
        Using.resource(ps.executeQuery()) { rows =>
          val result = Vector.newBuilder[RaceAttemptHeader]
          while rows.next() do result += decodeRow(rows)
          result.result()
        }
      }
    }

  private val inventorySql = (next: Boolean) =>
    "SELECT career_id,id FROM race_attempts" + (if next then " WHERE (career_id,id) > (?,?)" else "") +
      " ORDER BY career_id,id LIMIT 128"
  def inventory(connection: Connection, after: Option[(CareerId,AttemptId)]): IO[Vector[(CareerId,AttemptId)]] = IO.blocking {
    Using.resource(connection.prepareStatement(inventorySql(after.isDefined))) { ps =>
      after.foreach { (career,id) =>
        ps.setString(1,career.value)
        ps.setString(2,id.value)
      }
      Using.resource(ps.executeQuery()) { rows =>
        Iterator.continually(rows.next()).takeWhile(identity).map(_ =>
          CareerId(rows.getString(1)) -> AttemptId(rows.getString(2))).toVector
      }
    }
  }
