package services.training.tables.FriendshipTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using
import services.career.objects.{CareerId, RunnerId}
import services.training.objects.Friendship

object FriendshipTable:
  private val allSql =
    "SELECT low_id,high_id,level FROM friendships WHERE career_id = ? ORDER BY low_id,high_id"
  def all(connection: Connection, career: CareerId): IO[Vector[Friendship]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(allSql)) { ps =>
        ps.setString(1, career.value)
        Using.resource(ps.executeQuery()) { rows =>
          val result = Vector.newBuilder[Friendship]
          while rows.next() do result += Friendship(RunnerId(rows.getInt(1)),RunnerId(rows.getInt(2)),rows.getInt(3))
          result.result()
        }
      }
    }

  private val saveSql =
    "INSERT INTO friendships(career_id,low_id,high_id,level) VALUES(?,?,?,?) ON CONFLICT(career_id,low_id,high_id) DO UPDATE SET level = excluded.level"
  def save(connection: Connection, career: CareerId, bond: Friendship): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(saveSql)) { ps =>
        ps.setString(1, career.value)
        ps.setInt(2, bond.lower.value)
        ps.setInt(3, bond.higher.value)
        ps.setInt(4, bond.level)
        ps.executeUpdate()
        ()
      }
    }

  private val saveAllSql = saveSql
  def saveAll(connection: Connection, career: CareerId, bonds: Vector[Friendship]): IO[Unit] =
    IO.blocking {
      if bonds.nonEmpty then Using.resource(connection.prepareStatement(saveAllSql)) { ps =>
        bonds.sortBy(b => (b.lower.value,b.higher.value)).foreach { bond =>
          ps.setString(1, career.value)
          ps.setInt(2, bond.lower.value)
          ps.setInt(3, bond.higher.value)
          ps.setInt(4, bond.level)
          ps.addBatch()
        }
        val counts = ps.executeBatch()
        require(counts.length == bonds.size && counts.forall(n => n == 1 || n == java.sql.Statement.SUCCESS_NO_INFO),
          "Incomplete Friendship batch")
      }
    }
