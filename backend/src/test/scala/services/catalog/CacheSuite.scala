package services.catalog

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import cats.syntax.all.*
import java.util.concurrent.{CountDownLatch,TimeUnit}
import scala.concurrent.duration.*
import services.catalog.utils.{CatalogCache,CatalogLoader,CourseGeometry}

class CacheSuite extends munit.FunSuite:
  test("a late failed build cannot evict an already successful replacement") {
    val cache = CatalogCache[String,String](1)
    val started = CountDownLatch(1)
    val release = CountDownLatch(1)
    val stale = IO.blocking(cache.load("key") {
      started.countDown()
      require(release.await(4,TimeUnit.SECONDS))
      throw IllegalArgumentException("old failure")
    })
    (for
      fiber <- stale.attempt.start
      _ <- IO.blocking(require(started.await(4,TimeUnit.SECONDS)))
      _ <- IO {
        assertEquals(cache.load("other")("once"),"once")
        assertEquals(cache.load("key")("corrected"),"corrected")
        assertEquals(cache.get("other"),None)
      }.guarantee(IO(release.countDown()))
      result <- fiber.joinWithNever
    yield
      assertEquals(result.left.map(_.getMessage),Left("old failure"))
      assertEquals(cache.get("key"),Some("corrected"))
    ).timeout(6.seconds).unsafeRunSync()
  }

  test("a failed catalog is absent and a course can be rebuilt under the same version") {
    val bad = "broken catalog"
    intercept[io.circe.Error](CatalogLoader.load(bad))
    assertEquals(CatalogLoader.cached(CatalogLoader.versionOf(bad)),None)
    val data = CatalogFixture.current.copy(version = "retry-course")
    val course = data.courses.values.find(_.corners.size >= 4).get
    val invalid = course.copy(laps = Vector.empty)
    val failures = List.fill(8)(IO(CourseGeometry.path(data,invalid)).attempt).parSequence.unsafeRunSync()
    assert(failures.forall(_.isLeft))
    val expected = CourseGeometry.path(data,course)
    assertEquals(expected.courseId,course.courseId)
    assert(CourseGeometry.path(data,course) eq expected)
  }
