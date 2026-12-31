package services.career.objects.apiTypes

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}
import services.career.objects.{Career,RunnerId,RunnerRecord}
import services.catalog.objects.{Catalog,CareerGoal}
import services.skills.objects.SkillBook

/** Internal facts for a single authorized read or command transaction. */
final case class CareerSnapshot(career: Career, data: Catalog, roster: Vector[RunnerRecord],
    books: Map[RunnerId,SkillBook], goal: Option[CareerGoal])

object CareerSnapshot:
  given Encoder[CareerSnapshot] = deriveEncoder[CareerSnapshot]
  given Decoder[CareerSnapshot] = deriveDecoder[CareerSnapshot]
