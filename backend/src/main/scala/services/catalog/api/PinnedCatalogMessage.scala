package services.catalog.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.Catalog
import services.catalog.tables.CatalogArchiveTable.CatalogArchiveTable
import services.catalog.utils.CatalogLoader
import services.system.api.{APIMessage, RuleViolation}

/** A saved version always selects the complete immutable set of gameplay inputs. */
final case class PinnedCatalogMessage(version: String, verifyStored: Boolean = false) extends APIMessage[Catalog]:
  def plan(connection: Connection): IO[Catalog] =
    // A cache hit alone does not establish that this database owns the archive.
    IO.blocking(CatalogLoader.cached(version)).flatMap {
      case Some(data) if !verifyStored => IO.pure(data)
      case Some(data) if version == CatalogLoader.current.version =>
        CatalogArchiveTable.currentAvailable(connection).flatMap(ok =>
          IO.raiseUnless(ok)(RuleViolation.incompatible("the current gameplay catalog"))).as(data)
      case cached =>
        for
          record <- CatalogArchiveTable.find(connection,version)
          source <- IO.fromOption(record)(RuleViolation.incompatible("the original gameplay catalog"))
          _ <- IO.raiseUnless(CatalogLoader.versionOf(source) == version)(
            RuleViolation.incompatible("the archived catalog digest"))
          data <- IO.blocking(cached.getOrElse(CatalogLoader.load(source)))
        yield data
    }.adaptError {
      case _: io.circe.Error | _: IllegalArgumentException => RuleViolation.incompatible("archived gameplay data")
    }
