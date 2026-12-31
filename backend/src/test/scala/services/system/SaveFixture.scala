package services.system

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import io.circe.parser.parse
import java.nio.file.{Files,Path}
import java.security.MessageDigest
import java.util.HexFormat
import java.util.zip.GZIPInputStream
import scala.util.Using
import services.system.tables.Database
import services.system.tables.SchemaHistoryTable.SchemaHistoryTable

/** Current records from a verified schema 6 copy. Only restore to disposable test databases. */
object SaveFixture:
  val root = Path.of("src/test/resources/current")
  val metadata = parse(Files.readString(root.resolve("baseline.json"))).fold(throw _,identity).hcursor
  def hash(bytes: Array[Byte]): String =
    HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes))

  def restore(target: => Database, name: String = "saves"): Database =
    val bytes = Using.resource(new GZIPInputStream(Files.newInputStream(root.resolve(s"$name.sqlite.gz"))))(_.readAllBytes())
    require(metadata.get[String](name) == Right(hash(bytes)))
    val path = Files.createTempFile("current-", ".db")
    path.toFile.deleteOnExit()
    Files.write(path,bytes)
    val original = Database.sqlite(path)
    if !sys.env.contains("TRACEN_TEST_PG_URL") then original
    else
      val hosted = target
      val order = List("accounts","sessions","catalog_archive","careers","runners","skill_books",
        "training_sessions","friendships","race_attempts","race_input_chunks","command_receipts","receipt_cutoff")
      Schema.initialize(hosted).unsafeRunSync()
      original.snapshot { source =>
        hosted.transaction { c =>
          DatabaseFault.execute(c,"DELETE FROM schema_history") *>
          DatabaseFault.execute(c,"DELETE FROM catalog_archive") *>
          DatabaseFault.execute(c,"DELETE FROM receipt_cutoff") *>
          Schema.inherited(false).foldLeft(IO.unit) { case (io,(index,hash)) =>
            io *> SchemaHistoryTable.record(c,index,hash)
          } *> IO.blocking {
            order.foreach { table =>
              Using.Manager { use =>
                val rows = use(use(source.createStatement()).executeQuery(s"SELECT * FROM $table"))
                val n = rows.getMetaData.getColumnCount
                val columns = (1 to n).map(rows.getMetaData.getColumnName).mkString(",")
                val params = Vector.fill(n)("?").mkString(",")
                val insert = use(c.prepareStatement(s"INSERT INTO $table ($columns) VALUES($params)"))
                while rows.next() do
                  (1 to n).foreach(i => insert.setObject(i,rows.getObject(i)))
                  insert.addBatch()
                insert.executeBatch()
              }.get
            }
          }
        }
      }.unsafeRunSync()
      hosted
