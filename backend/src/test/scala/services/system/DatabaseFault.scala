package services.system

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import java.lang.reflect.{InvocationTargetException,Proxy}
import java.sql.Connection
import scala.collection.mutable.ArrayBuffer
import scala.util.Using
import services.system.tables.Database

/** Throwaway databases only. Raise on a specific write, including writes deep in a turn. */
object DatabaseFault:
  def statements(db: Database)(plan: Connection => IO[Unit]): Vector[String] =
    val calls = ArrayBuffer.empty[String]
    val stop = new Exception("rollback test")
    val result = db.transaction { c =>
      val proxy = Proxy.newProxyInstance(getClass.getClassLoader,Array(classOf[Connection]),
        (_,method,args) =>
          if method.getName == "prepareStatement" then calls += args.head.toString
          try method.invoke(c,Option(args).getOrElse(Array.empty[Object])*)
          catch case e: InvocationTargetException => throw e.getCause
      ).asInstanceOf[Connection]
      plan(proxy) *> IO.raiseError[Unit](stop)
    }.attempt.unsafeRunSync()
    require(result == Left(stop),result.toString)
    calls.toVector

  def count(db: Database): Long = db.metrics("poolWaitCount")
  def execute(c: Connection, sql: String): IO[Unit] =
    IO.blocking(Using.resource(c.createStatement())(_.execute(sql))).void

  def during[A](db: Database, table: String, change: String, when: String)(body: => A): A =
    val name = "reject_" + table
    val (setup,drop) = if db.local then
      (List(s"CREATE TRIGGER $name BEFORE $change ON $table WHEN $when BEGIN SELECT RAISE(ABORT,'injected failure'); END"),
        List(s"DROP TRIGGER $name"))
    else
      (List(s"CREATE FUNCTION $name() RETURNS trigger LANGUAGE plpgsql AS 'BEGIN RAISE EXCEPTION ''injected failure''; END;'",
        s"CREATE TRIGGER $name BEFORE $change ON $table FOR EACH ROW WHEN ($when) EXECUTE FUNCTION $name()"),
        List(s"DROP TRIGGER $name ON $table",s"DROP FUNCTION $name()"))
    def run(statements: List[String]): Unit = db.transaction(c =>
      statements.foldLeft(IO.unit)((io,sql) => io *> execute(c,sql))).unsafeRunSync()
    run(setup)
    try body finally run(drop)
