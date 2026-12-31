package services.system.tables

import cats.effect.{IO, Resource}
import com.zaxxer.hikari.{HikariConfig, HikariDataSource}
import java.nio.file.{Files, Path}
import java.sql.{Connection, SQLTransientConnectionException}
import java.util.concurrent.Semaphore
import java.util.concurrent.atomic.LongAdder
import org.sqlite.SQLiteConfig
import scala.concurrent.duration.*
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.utils.Latency

/** A connection belongs to one bracket, including cancellation, rollback and pool reset.
  * At most two additional waves of callers may wait for a hosted connection.
  */
final class Database private (connect: Boolean => Connection, val local: Boolean, capacity: Int,
    pool: Option[HikariDataSource]):
  private val admission = new Semaphore(capacity * 3)
  // Logins share this budget across routers. Leave one connection for other work.
  // A one-connection pool can reserve only a place in its three-request queue.
  private val loginSlots = new Semaphore(if capacity == 1 then 2 else capacity - 1)
  private val waits = Latency()
  private val rollbacks = LongAdder()
  private val skippedRollbacks = LongAdder()
  private val timeouts = LongAdder()
  private val cleanupFailures = LongAdder()
  private val uncertain = LongAdder()
  private val commitTime = Latency()
  private val log = org.slf4j.LoggerFactory.getLogger(getClass)
  private def cleanupFailed(error: Throwable): IO[Unit] = IO {
    cleanupFailures.increment()
    log.warn(s"Database cleanup failed (${error.getClass.getName})")
  }
  private def evict(c: Connection): IO[Unit] =
    IO.blocking(pool.foreach(_.evictConnection(c))).handleErrorWith(cleanupFailed)
  private def busy = RuleViolation(ErrorCode.Busy,"Database busy. Retry shortly.")

  private def connection(snapshot: Boolean): Resource[IO,Connection] =
    val permit = Resource.make(IO(admission.tryAcquire()))(ok => IO.whenA(ok)(IO(admission.release())))
    permit.flatMap { ok =>
      Resource.make(IO.blocking {
        val start = System.nanoTime()
        try
          if !ok then
            timeouts.increment()
            throw busy
          connect(snapshot)
        catch
          case _: SQLTransientConnectionException =>
            timeouts.increment()
            throw busy
        finally waits.record(System.nanoTime() - start)
      })(c => IO.blocking(c.close()).handleErrorWith(e => cleanupFailed(e) *> evict(c)))
    }

  /** Limit whole hosted sign-ins without borrowing a connection during password work. */
  def withLoginSlot[A](onBusy: IO[A])(signIn: IO[A]): IO[A] =
    Resource.make(IO(loginSlots.tryAcquire()))(ok => IO.whenA(ok)(IO(loginSlots.release())))
      .use(ok => if ok then signIn else onBusy)

  def read[A](operation: Connection => IO[A]): IO[A] = snapshot(operation)

  def transaction[A](operation: Connection => IO[A]): IO[A] = transact(operation,false,10.seconds)

  def snapshot[A](operation: Connection => IO[A]): IO[A] = transact(operation,true,10.seconds)

  private[system] def audit[A](operation: Connection => IO[A]): IO[A] = transact(operation,true,30.minutes)

  private[system] def migration[A](operation: Connection => IO[A]): IO[A] = transact(operation,false,5.minutes)

  private def transact[A](operation: Connection => IO[A], snapshot: Boolean, timeout: FiniteDuration): IO[A] =
    connection(snapshot).use { c =>
      IO.uncancelable { poll =>
        // A broken rollback must not turn an application failure into a retryable SQL failure.
        val rollback = IO.blocking {
          if c.isClosed then skippedRollbacks.increment()
          else
            rollbacks.increment()
            c.rollback()
        }.handleErrorWith(e => cleanupFailed(e) *> evict(c))
        val commit = IO.blocking {
          val start = System.nanoTime()
          try c.commit()
          finally commitTime.record(System.nanoTime() - start)
        }.onError { case _ => IO(uncertain.increment()) *> rollback *> evict(c) }
        val begin = IO.blocking {
          if snapshot && !local then
            c.setReadOnly(true)
            c.setTransactionIsolation(Connection.TRANSACTION_REPEATABLE_READ)
          c.setAutoCommit(false)
        }.onError { case _ => evict(c) }
        begin *> poll(IO.defer(operation(c)).timeoutTo(timeout,IO.raiseError(busy)))
          .onCancel(rollback).onError { case _ => rollback }.flatTap(_ => commit)
      }
    }

  private[system] def metrics: Map[String,Long] =
    val counts = pool.map(_.getHikariPoolMXBean)
    waits.report("poolWait") ++ commitTime.report("commit") ++ Map(
      "uncertainCommits" -> uncertain.sum(),"cleanupFailures" -> cleanupFailures.sum(),
      "timeouts" -> timeouts.sum(),"rollbacks" -> rollbacks.sum(),"skippedRollbacks" -> skippedRollbacks.sum(),
      "connections" -> counts.fold(0L)(_.getTotalConnections.toLong),
      "active" -> counts.fold(0L)(_.getActiveConnections.toLong),
      "waiting" -> counts.fold(0L)(_.getThreadsAwaitingConnection.toLong))

object Database:
  def sqlite(file: Path): Database =
    def options(snapshot: Boolean) =
      val config = new SQLiteConfig()
      config.enforceForeignKeys(true)
      config.setBusyTimeout(5000)
      config.setTransactionMode(if snapshot then SQLiteConfig.TransactionMode.DEFERRED
        else SQLiteConfig.TransactionMode.IMMEDIATE)
      if snapshot then config.setReadOnly(true)
      config.toProperties
    val read = options(true)
    val write = options(false)
    val path = file.toAbsolutePath.normalize()
    new Database(snapshot => {
      if !snapshot then Files.createDirectories(path.getParent)
      new org.sqlite.JDBC().connect("jdbc:sqlite:" + path, if snapshot then read else write)
    }, true,8,None)

  def postgres(url: String, user: String, password: String, size: Int = 8): Resource[IO,Database] =
    require(url.startsWith("jdbc:postgresql:"), "Hosted mode requires a PostgreSQL JDBC URL")
    require(size >= 1 && size <= 128,"Invalid database pool size")
    Resource.fromAutoCloseable(IO.blocking {
      val config = new HikariConfig()
      config.setJdbcUrl(url)
      config.setDriverClassName("org.postgresql.Driver")
      config.setUsername(user)
      config.setPassword(password)
      config.setMaximumPoolSize(size)
      config.setMinimumIdle(size)
      config.setConnectionTimeout(2000)
      config.setValidationTimeout(1000)
      config.addDataSourceProperty("connectTimeout","2")
      config.addDataSourceProperty("socketTimeout","15")
      config.addDataSourceProperty("ApplicationName","tracen")
      config.addDataSourceProperty("options",
        "-c statement_timeout=8000 -c lock_timeout=2000 -c idle_in_transaction_session_timeout=15000")
      new HikariDataSource(config)
    }).map(pool => new Database(_ => pool.getConnection,false,size,Some(pool)))
