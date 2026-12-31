package services.system.utils

import cats.effect.{IO, Resource}
import io.circe.Json
import io.circe.syntax.*
import java.nio.channels.FileChannel
import java.nio.file.{Files, Path, StandardCopyOption, StandardOpenOption}
import java.nio.file.attribute.PosixFilePermissions
import java.security.SecureRandom
import java.util.HexFormat
import scala.concurrent.duration.*

/** The launch secret is never a command line argument, a log entry or a network discovery service. */
private[system] object LocalLaunch:
  private[system] def secret: IO[String] = IO.blocking {
    val bytes = new Array[Byte](32)
    new SecureRandom().nextBytes(bytes)
    HexFormat.of().formatHex(bytes)
  }

  private[system] def exclusive(file: Path): Resource[IO,Unit] =
    Resource.fromAutoCloseable(IO.blocking {
      Files.createDirectories(file.getParent)
      FileChannel.open(file.resolveSibling(file.getFileName.toString + ".lock"),
        StandardOpenOption.CREATE,StandardOpenOption.WRITE)
    }).evalMap(channel => IO.blocking {
      require(channel.tryLock() != null,"A local game already owns this save file")
    })

  private[system] def incompatible(ready: Path, detail: String): IO[Unit] =
    publish(ready,Json.obj("pid" -> ProcessHandle.current().pid().asJson,"incompatible" -> detail.asJson))

  private def publish(ready: Path, message: Json): IO[Unit] =
    IO.blocking {
      val dir = Files.createDirectories(ready.getParent)
      val tmp = if Files.getFileStore(dir).supportsFileAttributeView("posix") then
        Files.createTempFile(dir,".launch-",".tmp",
          PosixFilePermissions.asFileAttribute(PosixFilePermissions.fromString("rw-------")))
      else Files.createTempFile(dir,".launch-",".tmp")
      try
        Files.writeString(tmp,message.noSpaces)
        Files.move(tmp,ready,StandardCopyOption.ATOMIC_MOVE)
      finally Files.deleteIfExists(tmp)
    }

  private[system] def waitForClient(ready: Path, parent: Long, port: Int, key: String): IO[Unit] =
    val stop = ready.resolveSibling(ready.getFileName.toString + ".stop")
    val announce = publish(ready,Json.obj("port" -> port.asJson,"key" -> key.asJson,
      "pid" -> ProcessHandle.current().pid().asJson))
    val running = IO.blocking {
      val client = ProcessHandle.of(parent)
      client.isPresent && client.get().isAlive && !Files.exists(stop)
    }
    val cleanup = IO.blocking {
      Files.deleteIfExists(ready)
      Files.deleteIfExists(stop)
      ()
    }
    (announce *> (IO.sleep(400.millis) *> running).iterateWhile(identity).void).guarantee(cleanup)
