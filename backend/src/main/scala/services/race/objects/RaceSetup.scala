package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.RunnerId
import services.catalog.objects.*

final case class RaceSetup(
    attemptId: AttemptId,
    courseId: CourseId,
    controlled: Option[RunnerId],
    entries: Vector[RaceEntry],
    seed: Long,
    condition: Condition,
    weather: Int,
    season: Int,
    version: String,
    pathVersion: String,
    gateSeed: Long,
    directControl: Option[Boolean] = None,
    manualMovement: Option[Boolean] = None,
    physicsVersion: Option[Int] = None
):
  private[race] lazy val physics: PhysicsRevision =
    PhysicsRevision.fromCode(physicsVersion).fold(msg => throw IllegalArgumentException(msg), identity)

  // The simulation and historical JSON use scalar fields. Validate the full set together
  // so that a version from one namespace cannot substitute for a different one.
  lazy val environment: Either[String,RaceEnvironment] =
    for
      sky <- Weather.fromCode(weather)
      time <- RaceSeason.fromCode(season)
      catalog <- CatalogVersion.fromString(version)
      path <- CoursePathVersion.fromString(pathVersion)
      _ <- Either.cond(path.belongsTo(catalog,courseId), (), "Path does not belong to the selected catalog and course")
      physics <- PhysicsRevision.fromCode(physicsVersion)
    yield RaceEnvironment(sky,time,catalog,path,physics)

object RaceSetup:
  // A missing version selects the original curves, including the first manual races.
  val Progressive = 2
  val Tactical = 3
  val Inertial = 4
  val Campus = 5
  val Formation = 6

  private[race] def validate(setup: RaceSetup): Either[String,RaceSetup] =
    val ids = setup.entries.map(_.runnerId)
    val field = ids.nonEmpty && ids.size <= RaceLimits.MaxRunners && ids.distinct.size == ids.size &&
      setup.controlled.forall(ids.contains)
    setup.environment.flatMap(_ => Either.cond(field,setup,"Invalid race field"))

  given Encoder[RaceSetup] = deriveEncoder[RaceSetup]
  given Decoder[RaceSetup] = deriveDecoder[RaceSetup].emap(validate)
