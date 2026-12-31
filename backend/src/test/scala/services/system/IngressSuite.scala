package services.system

import cats.effect.unsafe.implicits.global
import ch.qos.logback.classic.{Level,LoggerContext}
import ch.qos.logback.classic.joran.JoranConfigurator
import ch.qos.logback.classic.spi.{ILoggingEvent,LoggingEvent}
import ch.qos.logback.core.OutputStreamAppender
import com.comcast.ip4s.IpAddress
import java.nio.charset.StandardCharsets.UTF_8
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.routes.GameHttp
import services.system.utils.{Diagnostics,Latency}

class IngressSuite extends munit.FunSuite:
  test("every protocol 3 error has an explicit HTTP status") {
    val expected = Map(
      ErrorCode.BadRequest -> 400, ErrorCode.InvalidEvidence -> 400,
      ErrorCode.Unauthorized -> 401, ErrorCode.Forbidden -> 403, ErrorCode.NotFound -> 404,
      ErrorCode.Conflict -> 409, ErrorCode.StaleRevision -> 409, ErrorCode.InvalidStage -> 409,
      ErrorCode.InsufficientPoints -> 409, ErrorCode.Incompatible -> 409,
      ErrorCode.Internal -> 500, ErrorCode.Unavailable -> 503, ErrorCode.Busy -> 503)
    assertEquals(ErrorCode.values.map(code => code -> GameHttp.status(code).code).toMap,expected)
  }

  test("only the configured direct proxy can provide exactly one canonical client IP") {
    val proxy = IpAddress.fromString("127.0.0.1")
    val peer = IpAddress.fromString("192.0.2.1")
    def source(value: List[String], remote: Option[IpAddress] = proxy, trusted: Option[IpAddress] = proxy) =
      GameHttp.clientAddress(remote,trusted,value).unsafeRunSync()
    assertEquals(source(List("192.0.2.1"),proxy,None),"127.0.0.1")
    assertEquals(source(List("::ffff:192.0.2.1")),"192.0.2.1")
    assertEquals(source(List("192.0.2.2")),"192.0.2.2")
    for bad <- List(Nil,List("a"),List("192.0.2.1,192.0.2.2"),List("192.0.2.1","192.0.2.1")) do
      assertEquals(intercept[RuleViolation](source(bad)).code,ErrorCode.Forbidden)
    assertEquals(intercept[RuleViolation](source(List("192.0.2.1"),peer)).code,ErrorCode.Forbidden)
  }

  test("a latency spike leaves the recent window without changing lifetime evidence") {
    var now = -10000000000L
    val time = Latency(() => now)
    time.record(500000000L)
    now += 50000000000L
    time.record(9000L)
    assertEquals(time.report("test")("testRecentMaxUs"),500000L)
    now += 10000000000L
    val metrics = time.report("test")
    assertEquals(metrics("testRecentCount"),1L)
    assertEquals(metrics("testRecentP99us"),9L)
    assertEquals(metrics("testMaxUs"),500000L)
    now += 60000000000L
    assertEquals(time.report("test")("testRecentMaxUs"),0L)
    time.record(1000L)
    assertEquals(time.report("test")("testRecentCount"),1L)
  }

  test("diagnostics bound nested causes and exclude exception details") {
    val inner = new java.sql.SQLException("SELECT secret FROM player")
    val outer = new IllegalStateException("Bearer private-session",inner)
    // Configure the shipped encoder independently of other suites starting the global logger.
    val context = new LoggerContext()
    val output = try
      val config = new JoranConfigurator()
      config.setContext(context)
      config.doConfigure(getClass.getResource("/logback.xml"))
      val root = context.getLogger(org.slf4j.Logger.ROOT_LOGGER_NAME)
      val appender = root.getAppender("STDERR").asInstanceOf[OutputStreamAppender[ILoggingEvent]]
      val event = new LoggingEvent(getClass.getName,root,Level.ERROR,"WebSocket failed",outer,null)
      String(appender.getEncoder.encode(event),UTF_8)
    finally context.stop()
    assert(output.contains("WebSocket failed") && !output.contains("private-session") && !output.contains("SELECT"))
    assertEquals(Diagnostics.cause(outer),"java.lang.IllegalStateException <- java.sql.SQLException")
    assertEquals(Diagnostics.cause((1 to 6).foldLeft[Throwable](outer)((e,_) => new Exception(e))).split(" <- ").length,4)
  }
