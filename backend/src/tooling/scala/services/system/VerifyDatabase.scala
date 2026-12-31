package services.system

import cats.effect.{IO,Resource}
import cats.effect.unsafe.implicits.global
import java.nio.file.{Files,Path}
import services.system.tables.Database

/** Offline operator tool. Use only a stopped copy or an isolated restore. */
object VerifyDatabase:
  def main(args: Array[String]): Unit =
    val store: Resource[IO,Database] = args.toList match
      case "--sqlite" :: file :: Nil =>
        val path = Path.of(file)
        require(Files.isRegularFile(path),"Specify an existing SQLite backup file.")
        Resource.pure(Database.sqlite(path))
      case "--postgres" :: Nil =>
        Database.postgres(sys.env("TRACEN_PG_URL"),sys.env("TRACEN_PG_USER"),sys.env("TRACEN_PG_PASSWORD"),1)
      case _ => throw IllegalArgumentException("Expected --sqlite FILE or --postgres")
    val (careers,attempts) = store.use(Schema.audit).unsafeRunSync()
    println(s"Read-only audit passed for $careers careers and $attempts race attempts.")
