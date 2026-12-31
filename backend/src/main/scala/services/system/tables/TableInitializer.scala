package services.system.tables

import cats.effect.IO
import java.nio.charset.StandardCharsets.UTF_8
import java.security.MessageDigest
import java.sql.Connection
import java.util.HexFormat
import scala.util.Using

/** Only table owners supply a fixed release definition. Callers can execute it on a transaction
  * but cannot get the statements or pass SQL to initialize.
  */
abstract class TableInitializer protected (statements: String*):
  private[system] final val checksum: String = TableInitializer.digest(statements)
  final def initialize(connection: Connection): IO[Unit] = IO.blocking {
    require(!connection.getAutoCommit)
    Using.resource(connection.createStatement())(s => statements.foreach(s.executeUpdate))
  }

object TableInitializer:
  private[system] def digest(parts: Seq[String]): String =
    val bytes = parts.mkString("\u0000").getBytes(UTF_8)
    HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes))
