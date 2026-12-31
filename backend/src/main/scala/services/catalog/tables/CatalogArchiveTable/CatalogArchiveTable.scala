package services.catalog.tables.CatalogArchiveTable

import cats.effect.IO
import java.sql.Connection
import scala.util.Using
import services.catalog.utils.CatalogLoader

object CatalogArchiveTable:
  private val archiveSql =
    "INSERT INTO catalog_archive(version, source) VALUES(?,?) ON CONFLICT(version) DO NOTHING"
  def archive(connection: Connection, source: String): IO[String] =
    IO.blocking {
      val version = CatalogLoader.versionOf(source)
      Using.resource(connection.prepareStatement(archiveSql)) { ps =>
        ps.setString(1, version)
        ps.setString(2, source)
        ps.executeUpdate()
      }
      version
    }

  private val findSql = "SELECT source FROM catalog_archive WHERE version = ? AND format = 1"
  def find(connection: Connection, version: String): IO[Option[String]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findSql)) { ps =>
        ps.setString(1, version)
        Using.resource(ps.executeQuery())(row => Option.when(row.next())(row.getString(1)))
      }
    }

  private val currentAvailableSql = "SELECT 1 FROM catalog_archive WHERE version = ? AND format = 1"
  def currentAvailable(connection: Connection): IO[Boolean] =
    IO.blocking {
      Using.resource(connection.prepareStatement(currentAvailableSql)) { ps =>
        ps.setString(1,CatalogLoader.current.version)
        Using.resource(ps.executeQuery())(_.next())
      }
    }

  private val populatedSql = "SELECT 1 FROM catalog_archive LIMIT 1"
  def populated(connection: Connection): IO[Boolean] = IO.blocking {
    Using.resource(connection.prepareStatement(populatedSql))(ps => Using.resource(ps.executeQuery())(_.next()))
  }

  private val verifySql = "SELECT version,source,format FROM catalog_archive ORDER BY version"
  def verify(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(verifySql)) { ps =>
      ps.setFetchSize(8)
      Using.resource(ps.executeQuery()) { rows =>
        while rows.next() do
          require(rows.getInt(3) == 1 && rows.getString(1) == CatalogLoader.versionOf(rows.getString(2)))
      }
    }
  }
