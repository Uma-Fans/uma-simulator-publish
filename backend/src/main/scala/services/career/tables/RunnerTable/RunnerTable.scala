package services.career.tables.RunnerTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using
import io.circe.parser.decode
import io.circe.syntax.*
import services.career.objects.*
import services.system.api.RuleViolation

object RunnerTable:
  private def read(row: java.sql.ResultSet): RunnerRecord =
    if row.getInt("state_format") != 1 then throw RuleViolation.incompatible("the runner format")
    val r = decode[RunnerRecord](row.getString("state")).fold(_ => throw RuleViolation.incompatible("runner data"),identity)
    if row.getInt("runner_id") != r.runnerId.value || row.getInt("character_id") != r.characterId.value ||
        row.getInt("profile_id") != r.profileId.value then throw RuleViolation.incompatible("runner identity")
    r

  private val insertAllSql =
    "INSERT INTO runners(career_id,runner_id,character_id,profile_id,state) VALUES(?,?,?,?,?)"
  def insertAll(connection: Connection, career: CareerId, runners: Vector[RunnerRecord]): IO[Unit] =
    IO.blocking {
      if runners.nonEmpty then Using.resource(connection.prepareStatement(insertAllSql)) { ps =>
        runners.sortBy(_.runnerId.value).foreach { runner =>
          ps.setString(1, career.value)
          ps.setInt(2, runner.runnerId.value)
          ps.setInt(3, runner.characterId.value)
          ps.setInt(4, runner.profileId.value)
          ps.setString(5, runner.asJson.noSpaces)
          ps.addBatch()
        }
        val counts = ps.executeBatch()
        require(counts.length == runners.size && counts.forall(n => n == 1 || n == java.sql.Statement.SUCCESS_NO_INFO),
          "Incomplete Runner batch")
      }
    }

  private val allSql =
    "SELECT runner_id,character_id,profile_id,state,state_format FROM runners WHERE career_id = ? ORDER BY runner_id"
  def all(connection: Connection, career: CareerId): IO[Vector[RunnerRecord]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(allSql)) { ps =>
        ps.setString(1, career.value)
        Using.resource(ps.executeQuery()) { rows =>
          val result = Vector.newBuilder[RunnerRecord]
          while rows.next() do result += read(rows)
          result.result()
        }
      }
    }

  private val saveSql =
    "UPDATE runners SET state = ? WHERE career_id = ? AND runner_id = ? AND character_id = ? AND profile_id = ?"
  def save(connection: Connection, career: CareerId, runner: RunnerRecord): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(saveSql)) { ps =>
        ps.setString(1, runner.asJson.noSpaces)
        ps.setString(2, career.value)
        ps.setInt(3, runner.runnerId.value)
        ps.setInt(4, runner.characterId.value)
        ps.setInt(5, runner.profileId.value)
        require(ps.executeUpdate() == 1, "Unknown runner or changed identity")
      }
    }

  private val saveAllSql = saveSql
  def saveAll(connection: Connection, career: CareerId, runners: Vector[RunnerRecord]): IO[Unit] =
    IO.blocking {
      if runners.nonEmpty then Using.resource(connection.prepareStatement(saveAllSql)) { ps =>
        runners.sortBy(_.runnerId.value).foreach { runner =>
          ps.setString(1, runner.asJson.noSpaces)
          ps.setString(2, career.value)
          ps.setInt(3, runner.runnerId.value)
          ps.setInt(4, runner.characterId.value)
          ps.setInt(5, runner.profileId.value)
          ps.addBatch()
        }
        val counts = ps.executeBatch()
        require(counts.length == runners.size && counts.forall(n => n == 1 || n == java.sql.Statement.SUCCESS_NO_INFO),
          "Incomplete Runner batch")
      }
    }
