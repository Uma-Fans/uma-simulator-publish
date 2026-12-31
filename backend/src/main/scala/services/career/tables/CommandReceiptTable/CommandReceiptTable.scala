package services.career.tables.CommandReceiptTable

import cats.effect.IO
import java.sql.{Connection,ResultSet}
import scala.util.Using
import io.circe.Json
import io.circe.parser.parse
import services.career.objects.RequestId
import services.account.objects.UserId
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

object CommandReceiptTable:
  private val findSql =
    "SELECT fingerprint,response,format,issue_day FROM command_receipts WHERE owner_id = ? AND request_id = ?"
  def find(connection: Connection, owner: UserId, id: RequestId): IO[Option[(String, Json)]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findSql)) { ps =>
        ps.setString(1, owner.value)
        ps.setString(2, id.value)
        Using.resource(ps.executeQuery()) { rows =>
          Option.when(rows.next()) {
            check(rows,id)
            rows.getString(1) -> parse(rows.getString(2)).fold(_ => throw invalid,identity)
          }
        }
      }
    }

  private val storeSql =
    "INSERT INTO command_receipts(owner_id,request_id,fingerprint,response,operation,format,created_ms,issue_day) VALUES(?,?,?,?,?,1,?,?)"
  def store(connection: Connection, owner: UserId, id: RequestId, operation: String, fingerprint: String,
      response: Json, createdMs: Long): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(storeSql)) { ps =>
        ps.setString(1, owner.value)
        ps.setString(2, id.value)
        ps.setString(3, fingerprint)
        ps.setString(4, response.noSpaces)
        ps.setString(5,operation)
        ps.setLong(6,createdMs)
        ps.setInt(7,RequestId.issueDay(id).getOrElse(throw IllegalArgumentException("Undated command")))
        ps.executeUpdate()
        ()
      }
    }

  private def invalid = RuleViolation(ErrorCode.Incompatible,
    "Damaged command receipt. Keep the original and audit a backup before retrying.")

  private def check(rows: ResultSet, id: RequestId): Unit =
    val day = rows.getInt("issue_day")
    if Option.unless(rows.wasNull())(day) != RequestId.issueDay(id) || rows.getInt("format") != 1 then
      throw invalid

  // Validate exactly the rows selected for removal. A mismatch aborts the entire transaction.
  private val pruneBeforeSql = (lock: String) =>
    s"""DELETE FROM command_receipts WHERE (owner_id,request_id) IN (
       | SELECT owner_id,request_id FROM command_receipts WHERE issue_day < ?
       | ORDER BY issue_day,owner_id,request_id LIMIT ?$lock)
       | RETURNING request_id,issue_day,format""".stripMargin
  private[career] def pruneBefore(connection: Connection, firstOpenDay: Int, limit: Int): IO[Int] = IO.blocking {
    require(!connection.getAutoCommit && limit > 0 && limit <= 500)
    val lock = if connection.getMetaData.getDatabaseProductName == "PostgreSQL" then " FOR UPDATE SKIP LOCKED" else ""
    Using.resource(connection.prepareStatement(pruneBeforeSql(lock))) { ps =>
      ps.setInt(1,firstOpenDay)
      ps.setInt(2,limit)
      Using.resource(ps.executeQuery()) { rows =>
        var count = 0
        while rows.next() do
          check(rows,RequestId(rows.getString(1)))
          count += 1
        count
      }
    }
  }

  private val verifySql = "SELECT request_id,issue_day,format FROM command_receipts ORDER BY owner_id,request_id"
  def verify(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(verifySql)) { ps =>
      ps.setFetchSize(256)
      Using.resource(ps.executeQuery()) { rows =>
        while rows.next() do check(rows,RequestId(rows.getString(1)))
      }
    }
  }
