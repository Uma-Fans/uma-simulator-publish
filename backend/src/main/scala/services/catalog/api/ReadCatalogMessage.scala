package services.catalog.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.Catalog
import services.catalog.utils.CatalogLoader
import services.system.api.NoRequestMessage

/** Internal read of the immutable, validated catalog. No per-command file reads. */
final case class ReadCatalogMessage() extends NoRequestMessage[Catalog]:
  def plan(connection: Connection): IO[Catalog] = IO.blocking(CatalogLoader.current)
