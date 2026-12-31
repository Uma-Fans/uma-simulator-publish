package services.catalog.utils

import io.circe.parser.decode
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import scala.util.Using
import services.catalog.objects.*

private[catalog] object CatalogLoader:
  private val versions = CatalogCache[String,Catalog](4)
  private[catalog] lazy val source: String =
    Using.resource(getClass.getResourceAsStream("/catalog.json"))(s => String(s.readAllBytes(), StandardCharsets.UTF_8))
  private[catalog] lazy val current: Catalog = load(source)

  private[catalog] def versionOf(text: String): String =
    val hash = MessageDigest.getInstance("SHA-256").digest(text.getBytes(StandardCharsets.UTF_8))
    hash.take(12).map("%02x".format(_)).mkString

  private[catalog] def load(text: String): Catalog =
    val version = versionOf(text)
    versions.load(version)(index(decode[CatalogData](text).fold(throw _,identity),version))

  private[catalog] def cached(version: String): Option[Catalog] =
    if version == current.version then Some(current) else versions.get(version)

  private[catalog] def index(data: CatalogData, version: String): Catalog =
    val profiles = data.profiles.map(p => p.profileId -> p).toMap
    val skills = data.skills.map(s => s.id -> s).toMap
    val schedules = data.schedules.map(s => s.characterId -> s).toMap
    val courses = data.courses.map(c => c.courseId -> c).toMap
    require(profiles.size == data.profiles.size && profiles.nonEmpty, "Duplicate profile")
    require(data.profiles.map(_.slug).distinct.size == profiles.size, "Duplicate model slug")
    require(skills.size == data.skills.size, "Duplicate skill")
    require(courses.size == data.courses.size, "Duplicate course")
    require(schedules.size == data.schedules.size, "Duplicate character")
    require(schedules.keySet == data.profiles.map(_.characterId).toSet, "Missing schedule")
    require(data.activities.map(_.kind).sortBy(_.ordinal) == ActivityKind.values.toVector)
    require(data.activities.map(_.facility).distinct.size == data.activities.size)
    for p <- data.profiles do
      require(p.profileId.value / 100 == p.characterId.value, s"Profile mismatch: ${p.slug}")
      require(p.offers.forall(i => skills.get(i).exists(_.cost.exists(_ > 0))), s"Bad offer: ${p.slug}")
      require(p.uniqueVersions.forall(i => skills.get(i).exists(_.cost.isEmpty)), s"Bad unique: ${p.slug}")
      require(p.stats.productIterator.forall(_.asInstanceOf[Int] > 0))
    for c <- data.courses do
      require(c.length > 0 && c.laps.nonEmpty && c.laps.forall(p => p.end > p.start) && c.laps.head.start == 0 && c.laps.last.end == c.length)
      require(c.laps.zip(c.laps.drop(1)).forall((left, right) => left.end == right.start))
      require(c.changes.map(_.start) == c.changes.map(_.start).distinct.sorted)
      require(c.changes.forall(p => p.start >= 0 && p.start < c.length))
      require(c.corners.forall(i => i.start >= 0 && i.end > i.start && i.end <= c.length))
    for schedule <- data.schedules do
      require(schedule.goals.map(_.stage) == Stage.values.toVector)
      require(schedule.goals.last.top == 1)
      require(schedule.goals.map(_.turn) == schedule.goals.map(_.turn).distinct.sorted)
      require(schedule.goals.forall(g => g.turn > 0 && courses.contains(g.courseId) && g.top >= 1 && g.top <= 9))
    for (turn, goals) <- data.schedules.flatMap(_.goals).groupBy(_.turn) do
      val fields = goals.groupBy(_.courseId).values
      require(fields.forall(_.size <= 9), s"Mandatory field exceeds nine runners on turn $turn")
      // A trainee without a goal must still be free to train or rest.
      val opponents = fields.count(_.size == 1)
      val unbooked = schedules.size - goals.size
      require(opponents <= (unbooked - 1).max(0), s"Insufficient opponents on turn $turn")
    Catalog(version, profiles, skills, schedules, data.activities, courses)
