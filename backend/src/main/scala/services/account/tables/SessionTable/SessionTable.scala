package services.account.tables.SessionTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using
import services.account.objects.{Session, SessionHandle, UserId}

object SessionTable:
  private val issueSql =
    "INSERT INTO sessions(token_hash,user_id,expires) VALUES(?,?,?)"
  def issue(connection: Connection, session: Session): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(issueSql)) { ps =>
        ps.setString(1, session.handle.value)
        ps.setString(2, session.userId.value)
        ps.setLong(3, session.expires)
        ps.executeUpdate()
        ()
      }
    }

  private val lookupSql =
    "SELECT user_id,expires FROM sessions WHERE token_hash = ?"
  def lookup(connection: Connection, handle: SessionHandle, protectWrite: Boolean = false): IO[Option[Session]] =
    IO.blocking {
      val lock = if protectWrite && connection.getMetaData.getDatabaseProductName == "PostgreSQL" then " FOR SHARE" else ""
      Using.resource(connection.prepareStatement(lookupSql + lock)) { ps =>
        ps.setString(1,handle.value)
        Using.resource(ps.executeQuery())(rows => Option.when(rows.next())(Session(UserId(rows.getString(1)), rows.getLong(2),handle)))
      }
    }

  private val expireSql =
    "DELETE FROM sessions WHERE expires <= ?"
  def expire(connection: Connection, before: Long): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(expireSql)) { ps =>
        ps.setLong(1, before)
        ps.executeUpdate()
        ()
      }
    }

  private val revokeSql =
    "DELETE FROM sessions WHERE token_hash = ? AND user_id = ? AND expires = ?"
  def revoke(connection: Connection, session: Session): IO[Boolean] =
    IO.blocking {
      Using.resource(connection.prepareStatement(revokeSql)) { ps =>
        ps.setString(1,session.handle.value)
        ps.setString(2,session.userId.value)
        ps.setLong(3,session.expires)
        ps.executeUpdate() == 1
      }
    }

  private val expireBatchSql = (lock: String) =>
    s"""DELETE FROM sessions WHERE token_hash IN
       |(SELECT token_hash FROM sessions WHERE expires <= ? ORDER BY expires,token_hash LIMIT ?$lock)""".stripMargin
  def expireBatch(connection: Connection, before: Long, limit: Int): IO[Int] =
    IO.blocking {
      require(!connection.getAutoCommit && limit > 0 && limit <= 500)
      val lock = if connection.getMetaData.getDatabaseProductName == "PostgreSQL" then " FOR UPDATE SKIP LOCKED" else ""
      Using.resource(connection.prepareStatement(expireBatchSql(lock))) { ps =>
        ps.setLong(1,before)
        ps.setInt(2,limit)
        ps.executeUpdate()
      }
    }
