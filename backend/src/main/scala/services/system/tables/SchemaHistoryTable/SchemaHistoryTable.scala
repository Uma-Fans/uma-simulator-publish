package services.system.tables.SchemaHistoryTable

import cats.effect.IO
import services.system.tables.TableInitializer
import java.sql.Connection
import scala.util.Using

/** Keep the stored migration checksums separate from validation of the current application tables. */
object SchemaHistoryTable:
  private val lockSql = "SELECT pg_advisory_xact_lock(1953653102,2)"
  def lock(connection: Connection): IO[Unit] =
    IO.blocking {
      if connection.getMetaData.getDatabaseProductName == "PostgreSQL" then
        Using.resource(connection.createStatement()) { statement =>
          statement.execute("SET LOCAL lock_timeout = '10s'")
          statement.execute("SET LOCAL statement_timeout = '60s'")
          statement.execute(lockSql)
          ()
        }
    }

  private val appliedSql = "SELECT version,checksum FROM schema_history ORDER BY version"
  def applied(connection: Connection): IO[Vector[(Int,String)]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(appliedSql)) { ps =>
        Using.resource(ps.executeQuery()) { rows =>
          val out = Vector.newBuilder[(Int,String)]
          while rows.next() do out += rows.getInt(1) -> rows.getString(2)
          out.result()
        }
      }
    }

  private val recordSql = "INSERT INTO schema_history(version,checksum) VALUES(?,?)"
  def record(connection: Connection, version: Int, checksum: String): IO[Unit] =
    IO.blocking {
      Using.resource(connection.prepareStatement(recordSql)) { ps =>
        ps.setInt(1,version)
        ps.setString(2,checksum)
        ps.executeUpdate()
        ()
      }
    }

  private val namesSql =
    "SELECT name FROM sqlite_master WHERE type IN ('table','view') AND name NOT GLOB 'sqlite_*'" ->
    """SELECT relname FROM pg_class r WHERE relnamespace=current_schema()::regnamespace
      | AND relkind IN ('r','p','v','m','f','S') AND NOT EXISTS (
      | SELECT 1 FROM pg_depend WHERE classid='pg_class'::regclass AND objid=r.oid AND deptype='e')""".stripMargin
  def fresh(connection: Connection): IO[Boolean] =
    IO.blocking {
      val sql = if connection.getMetaData.getDatabaseProductName == "PostgreSQL" then namesSql._2 else namesSql._1
      Using.resource(connection.prepareStatement(sql)) { ps =>
        Using.resource(ps.executeQuery()) { rows =>
          val names = Iterator.continually(rows.next()).takeWhile(identity).map(_ => rows.getString(1)).toSet
          require(names.isEmpty || names("schema_history"),"Unrecognized database without history")
          names.isEmpty
        }
      }
    }

  // These are fixed identifiers from the table owners. Never interpolate request data.
  private val owned = """'accounts','sessions','catalog_archive','careers','runners','command_receipts',
    'skill_books','training_sessions','friendships','race_attempts','race_input_chunks','receipt_cutoff','schema_history'"""
  private val indexes = "'session_expiry','career_owner','receipt_expiry','one_pending_race'"
  private val layoutSql =
    s"""SELECT sql FROM sqlite_master m WHERE tbl_name IN ($owned) AND sql IS NOT NULL AND
       | (type <> 'index' OR name IN ($indexes) OR EXISTS
       |   (SELECT 1 FROM pragma_index_list(m.tbl_name) i WHERE i.name=m.name AND i."unique"=1))""".stripMargin ->
    s"""WITH owned AS (
       | SELECT oid,relname,relrowsecurity FROM pg_class WHERE relnamespace = current_schema()::regnamespace
       | AND relkind = 'r' AND relname IN ($owned)
       |)
       |SELECT concat_ws('|',t.relname,a.attname,format_type(a.atttypid,a.atttypmod),a.attnotnull,
       | a.attidentity,a.attgenerated,t.relrowsecurity,pg_get_expr(d.adbin,d.adrelid))
       | FROM owned t JOIN pg_attribute a ON t.oid = a.attrelid
       | LEFT JOIN pg_attrdef d ON t.oid = d.adrelid AND a.attnum = d.adnum
       | WHERE a.attnum > 0 AND NOT a.attisdropped
       |UNION ALL SELECT t.relname || '|' || pg_get_constraintdef(c.oid)
       | FROM owned t JOIN pg_constraint c ON t.oid = c.conrelid WHERE c.contype <> 'n'
       |UNION ALL SELECT replace(pg_get_indexdef(i.indexrelid),' ON ' || quote_ident(current_schema()) || '.', ' ON ')
       | FROM owned t JOIN pg_index i ON t.oid=i.indrelid JOIN pg_class n ON n.oid=i.indexrelid
       | WHERE (n.relname IN ($indexes) OR i.indisunique OR i.indexprs IS NOT NULL) AND i.indisvalid
       |UNION ALL SELECT tgname FROM pg_trigger g JOIN owned t ON t.oid=g.tgrelid WHERE NOT g.tgisinternal""".stripMargin

  def fingerprint(connection: Connection): IO[String] =
    IO.blocking {
      val (sqlite,postgres) = layoutSql
      val local = connection.getMetaData.getDatabaseProductName != "PostgreSQL"
      val sql = if local then sqlite else postgres
      Using.resource(connection.prepareStatement(sql)) { ps =>
        Using.resource(ps.executeQuery()) { rows =>
          val out = Vector.newBuilder[String]
          while rows.next() do
            val line = rows.getString(1).replaceAll("\\s+"," ").trim
            // SQLite preserves declarations in sqlite_master. Compare complete column and
            // constraint clauses, independent of the order of ALTER TABLE ADD COLUMN.
            if local && line.startsWith("CREATE TABLE ") then
              val at = line.indexOf('(')
              val end = line.lastIndexOf(')')
              val clauses = line.slice(at+1,end).split(",(?![^()]*\\))").map(_.trim).sorted
              out += line.take(at).trim + clauses.mkString("(",",",")") + line.drop(end+1)
            else out += line
          val layout = out.result().sorted.mkString("\n")
          TableInitializer.digest(List(layout))
        }
      }
    }
