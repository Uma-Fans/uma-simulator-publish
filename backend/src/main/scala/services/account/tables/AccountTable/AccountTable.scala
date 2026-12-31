package services.account.tables.AccountTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using
import services.account.objects.{Account, UserId}

object AccountTable:
  private val insertSql =
    "INSERT INTO accounts(user_id,name,salt,digest) VALUES(?,?,?,?) ON CONFLICT(name) DO NOTHING"
  def insert(connection: Connection, account: Account): IO[Boolean] =
    IO.blocking {
      Using.resource(connection.prepareStatement(insertSql)) { ps =>
        ps.setString(1, account.id.value)
        ps.setString(2, account.name)
        ps.setString(3, account.salt)
        ps.setString(4, account.digest)
        ps.executeUpdate() == 1
      }
    }

  private val findByNameSql =
    "SELECT user_id, name, salt, digest FROM accounts WHERE name = ?"
  def findByName(connection: Connection, name: String): IO[Option[Account]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findByNameSql)) { ps =>
        ps.setString(1, name)
        Using.resource(ps.executeQuery())(rows => Option.when(rows.next())(Account(UserId(rows.getString(1)), rows.getString(2), rows.getString(3), rows.getString(4))))
      }
    }

  private val lockCommandsSql =
    "SELECT user_id FROM accounts WHERE user_id = ?"
  def lockCommands(connection: Connection, id: UserId): IO[Boolean] =
    IO.blocking {
      // SQLite already holds an IMMEDIATE write transaction.
      val lock = if connection.getMetaData.getDatabaseProductName == "PostgreSQL" then " FOR UPDATE" else ""
      Using.resource(connection.prepareStatement(lockCommandsSql + lock)) { ps =>
        ps.setString(1, id.value)
        Using.resource(ps.executeQuery())(_.next())
      }
    }
