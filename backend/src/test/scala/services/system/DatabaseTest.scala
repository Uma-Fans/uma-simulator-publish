package services.system

import cats.effect.{IO, Resource}
import cats.effect.unsafe.implicits.global
import java.util.UUID
import services.system.tables.Database

/** Each fixture owns its schema and pool. Drain connections before removing the schema. */
abstract class DatabaseTest extends munit.FunSuite:
  private var cleanup: IO[Unit] = IO.unit
  protected def fresh(size: Int = 3): Database =
    sys.env.get("TRACEN_TEST_PG_URL") match
      case None => DatabaseFixture.localFile()
      case Some(url) =>
        val name = "test_" + UUID.randomUUID().toString.replace("-","")
        val password = sys.env("TRACEN_TEST_PG_PASSWORD")
        def admin(sql: String) =
          Database.postgres(url,"tracen_test",password,1).use(_.transaction(c => DatabaseFault.execute(c,sql)))
        val schema = Resource.make(admin(s"CREATE SCHEMA $name"))(_ => admin(s"DROP SCHEMA $name CASCADE"))
        val db = schema.flatMap(_ => Database.postgres(url + "?currentSchema=" + name,"tracen_test",password,size))
        val (value,release) = db.allocated.unsafeRunSync()
        cleanup = release.guarantee(cleanup)
        value

  override def afterEach(context: AfterEach): Unit =
    try cleanup.unsafeRunSync()
    finally cleanup = IO.unit
