package services.career.tables.CareerTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using
import io.circe.parser.decode
import io.circe.syntax.*
import services.career.objects.*
import services.catalog.objects.ProfileId
import services.account.objects.UserId
import services.system.api.RuleViolation

object CareerTable:
  private def read(row: java.sql.ResultSet, owner: UserId, id: CareerId): Career =
    if row.getInt("state_format") != 1 then throw RuleViolation.incompatible("the career format")
    val c = decode[Career](row.getString("state")).fold(_ => throw RuleViolation.incompatible("career data"),identity)
    if c.id != id || c.owner != owner || c.revision != row.getInt("revision") ||
        c.turn != row.getInt("turn_no") || c.status.toString != row.getString("career_status") then
      throw RuleViolation.incompatible("the career summary")
    if row.getInt("trainee") != c.trainee.value || row.wasNull() then
      throw RuleViolation.incompatible("the trainee profile")
    c

  private val createSql =
    "INSERT INTO careers(id,owner_id,revision,state,modified,trainee_profile,turn_no,career_status) VALUES(?,?,?,?,?,?,?,?)"
  def create(connection: Connection, career: Career, profile: ProfileId): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(createSql)) { ps =>
        ps.setString(1, career.id.value)
        ps.setString(2, career.owner.value)
        ps.setInt(3, career.revision)
        ps.setString(4, career.asJson.noSpaces)
        ps.setLong(5, System.currentTimeMillis())
        ps.setInt(6,profile.value)
        ps.setInt(7,career.turn)
        ps.setString(8,career.status.toString)
        ps.executeUpdate()
        ()
      }
    }

  private val findOwnedSql =
    """SELECT c.state,c.state_format,c.revision,c.turn_no,c.career_status,r.runner_id AS trainee
      |FROM careers c LEFT JOIN runners r ON r.career_id = c.id AND r.profile_id = c.trainee_profile
      |WHERE c.owner_id = ? AND c.id = ?""".stripMargin
  def findOwned(connection: Connection, owner: UserId, id: CareerId): IO[Option[Career]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findOwnedSql)) { ps =>
        ps.setString(1, owner.value)
        ps.setString(2, id.value)
        Using.resource(ps.executeQuery())(rows => Option.when(rows.next())(read(rows,owner,id)))
      }
    }

  private val listOwnedSql =
    "SELECT id,trainee_profile,turn_no,career_status,revision FROM careers WHERE owner_id = ? ORDER BY modified DESC,id"
  def listOwned(connection: Connection, owner: UserId): IO[Vector[CareerSummary]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(listOwnedSql)) { ps =>
        ps.setString(1, owner.value)
        Using.resource(ps.executeQuery()) { rows =>
          val result = Vector.newBuilder[CareerSummary]
          while rows.next() do
            val status = CareerStatus.fromString(rows.getString(4)).fold(
              _ => throw RuleViolation.incompatible("a status in this account’s career list"),identity)
            result += CareerSummary(CareerId(rows.getString(1)),ProfileId(rows.getInt(2)),rows.getInt(3),status,rows.getInt(5))
          result.result()
        }
      }
    }

  private val saveIfCurrentSql =
    "UPDATE careers SET state = ?, revision = ?, modified = ?, turn_no = ?, career_status = ? WHERE id = ? AND owner_id = ? AND revision = ?"
  def saveIfCurrent(connection: Connection, career: Career, expected: Int): IO[Boolean] =
    IO.blocking {
      Using.resource(connection.prepareStatement(saveIfCurrentSql)) { ps =>
        ps.setString(1, career.asJson.noSpaces)
        ps.setInt(2, career.revision)
        ps.setLong(3, System.currentTimeMillis())
        ps.setInt(4,career.turn)
        ps.setString(5,career.status.toString)
        ps.setString(6,career.id.value)
        ps.setString(7,career.owner.value)
        ps.setInt(8,expected)
        ps.executeUpdate() == 1
      }
    }

  private val inventorySql = (next: Boolean) =>
    "SELECT owner_id,id FROM careers" + (if next then " WHERE id > ?" else "") + " ORDER BY id LIMIT 128"
  def inventory(connection: Connection, after: Option[CareerId]): IO[Vector[(UserId,CareerId)]] = IO.blocking {
    Using.resource(connection.prepareStatement(inventorySql(after.isDefined))) { ps =>
      after.foreach(id => ps.setString(1,id.value))
      Using.resource(ps.executeQuery()) { rows =>
        Iterator.continually(rows.next()).takeWhile(identity).map(_ =>
          UserId(rows.getString(1)) -> CareerId(rows.getString(2))).toVector
      }
    }
  }
