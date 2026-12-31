package services.training.tables.TrainingSessionTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using
import io.circe.syntax.*
import services.career.objects.*
import services.catalog.objects.venues.VenueCatalog
import services.training.objects.{TrainingId, TrainingSession}
import services.training.utils.StoredWorkout
import services.system.api.RuleViolation

object TrainingSessionTable:
  private val startSql =
    "INSERT INTO training_sessions(career_id,id,turn,state,layout_version) VALUES(?,?,?,?,?)"
  def start(connection: Connection, career: CareerId, session: TrainingSession): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(startSql)) { ps =>
        ps.setString(1, career.value)
        ps.setString(2, session.id.value)
        ps.setInt(3, session.turn)
        ps.setString(4, session.asJson.noSpaces)
        ps.setInt(5,session.layoutVersion)
        ps.executeUpdate()
        ()
      }
    }

  private val findSql =
    "SELECT state,turn,layout_version FROM training_sessions WHERE career_id = ? AND id = ?"
  def find(connection: Connection, career: CareerId, id: TrainingId, venues: VenueCatalog): IO[Option[TrainingSession]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findSql)) { ps =>
        ps.setString(1, career.value)
        ps.setString(2, id.value)
        Using.resource(ps.executeQuery()) { rows =>
          Option.when(rows.next()) {
            val stored = StoredWorkout.decode(rows.getString(1),venues,rows.getInt(3))
            if stored.id != id || stored.turn != rows.getInt(2) then throw RuleViolation.incompatible("the workout identity")
            stored
          }
        }
      }
    }

  private val progressSql =
    "UPDATE training_sessions SET state = ? WHERE career_id = ? AND id = ? AND turn = ? AND layout_version = ?"
  def progress(connection: Connection, career: CareerId, session: TrainingSession): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(progressSql)) { ps =>
        ps.setString(1, session.asJson.noSpaces)
        ps.setString(2, career.value)
        ps.setString(3, session.id.value)
        ps.setInt(4, session.turn)
        ps.setInt(5,session.layoutVersion)
        require(ps.executeUpdate() == 1, "Missing session")
      }
    }
