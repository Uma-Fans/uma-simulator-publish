package services.skills.tables.SkillBookTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using
import io.circe.parser.decode
import io.circe.syntax.*
import services.career.objects.*
import services.skills.objects.SkillBook
import services.system.api.RuleViolation

object SkillBookTable:
  private def read(row: java.sql.ResultSet): SkillBook =
    if row.getInt("state_format") != 1 then throw RuleViolation.incompatible("the skill book format")
    decode[SkillBook](row.getString("book")).fold(_ => throw RuleViolation.incompatible("a skill book"),identity)

  private val saveSql =
    "INSERT INTO skill_books(career_id,runner_id,book) VALUES(?,?,?) ON CONFLICT(career_id,runner_id) DO UPDATE SET book = excluded.book"
  def save(connection: Connection, career: CareerId, runner: RunnerId, book: SkillBook): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(saveSql)) { ps =>
        ps.setString(1, career.value)
        ps.setInt(2, runner.value)
        ps.setString(3, book.asJson.noSpaces)
        ps.executeUpdate()
        ()
      }
    }

  private val saveAllSql = saveSql
  def saveAll(connection: Connection, career: CareerId, books: Vector[(RunnerId,SkillBook)]): IO[Unit] =
    IO.blocking {
      if books.nonEmpty then Using.resource(connection.prepareStatement(saveAllSql)) { ps =>
        books.sortBy(_._1.value).foreach { (runner,book) =>
          ps.setString(1, career.value)
          ps.setInt(2, runner.value)
          ps.setString(3, book.asJson.noSpaces)
          ps.addBatch()
        }
        val counts = ps.executeBatch()
        require(counts.length == books.size && counts.forall(n => n == 1 || n == java.sql.Statement.SUCCESS_NO_INFO),
          "Incomplete SkillBook batch")
      }
    }

  private val allSql =
    "SELECT runner_id,book,state_format FROM skill_books WHERE career_id = ? ORDER BY runner_id"
  def all(connection: Connection, career: CareerId): IO[Vector[(RunnerId, SkillBook)]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(allSql)) { ps =>
        ps.setString(1, career.value)
        Using.resource(ps.executeQuery()) { rows =>
          val result = Vector.newBuilder[(RunnerId, SkillBook)]
          while rows.next() do result += ((RunnerId(rows.getInt(1)), read(rows)))
          result.result()
        }
      }
    }
