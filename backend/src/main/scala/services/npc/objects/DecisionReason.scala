package services.npc.objects

import io.circe.{Decoder, Encoder}

enum DecisionReason derives services.system.objects.Wire.Format:
  case Available, SharedGoal, Recovering, RaceEntry, RaceTomorrow, OtherInterest, Ineligible

object DecisionReason:
  def toString(value: DecisionReason): String = value.toString

  def fromString(raw: String): Either[String, DecisionReason] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported DecisionReason")

  given Encoder[DecisionReason] = Encoder.encodeString.contramap(toString)
  given Decoder[DecisionReason] = Decoder.decodeString.emap(fromString)
