package services.skills.objects.apiTypes

import io.circe.{Encoder,Decoder}
import io.circe.generic.semiauto.{deriveEncoder,deriveDecoder}
import services.career.objects.RunnerRecord
import services.skills.objects.SkillBook

final case class PurchaseResult(runner: RunnerRecord, book: SkillBook)

object PurchaseResult:
  given Encoder[PurchaseResult] = deriveEncoder[PurchaseResult]
  given Decoder[PurchaseResult] = deriveDecoder[PurchaseResult]
