package services.race.objects

import io.circe.{Decoder, Encoder}

/** Missing and null both select legacy motion. Explicit, unknown numbers must fail closed. */
enum PhysicsRevision(val code: Option[Int]):
  case Legacy extends PhysicsRevision(None)
  case Progressive extends PhysicsRevision(Some(RaceSetup.Progressive))
  case Tactical extends PhysicsRevision(Some(RaceSetup.Tactical))
  case Inertial extends PhysicsRevision(Some(RaceSetup.Inertial))
  case Campus extends PhysicsRevision(Some(RaceSetup.Campus))
  case Formation extends PhysicsRevision(Some(RaceSetup.Formation))

  private[race] def usesFormation: Boolean = this == Formation
  private[race] def usesCampusMotion: Boolean = this == Campus || usesFormation
  private[race] def usesInertialContact: Boolean = this == Inertial || usesCampusMotion
  private[race] def usesTacticalRules: Boolean = this match
    case Tactical | Inertial | Campus | Formation => true
    case Legacy | Progressive => false

object PhysicsRevision:
  def fromCode(code: Option[Int]): Either[String,PhysicsRevision] =
    values.find(_.code == code).toRight("Unsupported race physics version")

  given Encoder[PhysicsRevision] = Encoder[Option[Int]].contramap(_.code)
  given Decoder[PhysicsRevision] = Decoder[Option[Int]].emap(fromCode)
