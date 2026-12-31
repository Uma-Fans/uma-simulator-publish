package services.catalog.tables.CatalogArchiveTable

import services.system.tables.TableInitializer
import cats.effect.IO
import java.sql.Connection
import services.catalog.utils.CatalogLoader

object CatalogArchiveTableInitializer extends TableInitializer(
  """CREATE TABLE catalog_archive (
     |  version TEXT PRIMARY KEY,
     |  source TEXT NOT NULL,
     |  format INTEGER NOT NULL DEFAULT 1
     |)""".stripMargin):
  def archiveCurrent(connection: Connection): IO[Unit] =
    for
      source <- IO.blocking(CatalogLoader.source)
      version <- CatalogArchiveTable.archive(connection,source)
      stored <- CatalogArchiveTable.find(connection,version)
      _ <- IO(require(stored.contains(source),"Missing or changed current catalog"))
    yield ()
