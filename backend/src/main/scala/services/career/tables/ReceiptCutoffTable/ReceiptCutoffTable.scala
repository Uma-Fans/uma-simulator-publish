package services.career.tables.ReceiptCutoffTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

/** The boundary is inclusive. No client value can move it. SQLite writes are IMMEDIATE.
  * PostgreSQL commands hold a shared lock through commit. Only advancing the day conflicts.
  */
object ReceiptCutoffTable:
  private val advanceSql =
    "UPDATE receipt_cutoff SET first_open_day = ? WHERE singleton = 1 AND first_open_day < ?"
  def advance(connection: Connection, firstOpenDay: Int): IO[Unit] = IO.blocking {
    require(!connection.getAutoCommit)
    Using.resource(connection.prepareStatement(advanceSql)) { ps =>
      ps.setInt(1,firstOpenDay)
      ps.setInt(2,firstOpenDay)
      ps.executeUpdate()
      ()
    }
  }

  private val firstOpenSql = "SELECT first_open_day FROM receipt_cutoff WHERE singleton = 1"
  private def read(connection: Connection, lock: String): IO[Int] = IO.blocking {
    require(!connection.getAutoCommit)
    val suffix = if connection.getMetaData.getDatabaseProductName == "PostgreSQL" then lock else ""
    Using.resource(connection.prepareStatement(firstOpenSql + suffix)) { ps =>
      Using.resource(ps.executeQuery()) { rs =>
        require(rs.next(),"Missing receipt cutoff. Preserve the save and restore its migration data.")
        val day = rs.getInt(1)
        require(!rs.wasNull() && day >= 0,"Invalid receipt cutoff.")
        day
      }
    }
  }

  def current(connection: Connection): IO[Int] = read(connection,"")
  def holdForCommand(connection: Connection): IO[Int] = read(connection," FOR SHARE")
