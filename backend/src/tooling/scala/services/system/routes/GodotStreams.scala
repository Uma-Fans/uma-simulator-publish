package services.system.routes

import services.race.objects.{Finish, Phase, RaceInput, RaceLimits, RaceSeason, Weather}
import services.system.objects.{ErrorCode, Protocol, Wire}

/** The stream and HTTP share protocol, scalar codecs and canonical labels. */
private[routes] object GodotStreams:
  private def key(name: String): String =
    name.replaceAll("([a-z])([A-Z])","$1_$2").toUpperCase(java.util.Locale.ROOT)

  private def labels(name: String, names: List[String]): String =
    val members = names.map(key).mkString(", ")
    s"""enum Value { $members }
       |const LABELS := Contracts.TYPES.$name
       |
       |
       |static func parse(text: String) -> Value:
       |\treturn LABELS.find(text) as Value
       |
       |
       |static func label(value: Value) -> String:
       |\treturn LABELS[value]
       |""".stripMargin

  def files(header: String, base: String, contracts: GodotContracts): Map[String,String] =
    val prefix = header + "extends RefCounted\n\n"
    val withIndex = prefix + s"""const Contracts := preload("${base}contracts.gd")\n\n"""
    val weather = Weather.values.map(w => s"${key(w.toString)} = ${w.code}").mkString(", ")
    val fields = Wire.of[RaceInput] match
      case Wire.Record(_,items) => items.map {
        case (name,Wire.Bounded(Wire.Scalar(kind),bounds)) => (name,kind,bounds)
        case (name,_) => throw IllegalArgumentException(s"Missing numeric race control limits for $name")
      }
      case _ => throw IllegalArgumentException("Expected RaceInput")
    val parameters = fields.map((name,kind,_) => s"$name: $kind").mkString(", ")
    val body = fields.map((name,_,_) => s""""$name": $name""").mkString(", ")
    val controls = fields.map { (name,_,bounds) =>
      s"""\t"$name": Vector2i(${bounds.min}, ${bounds.max}),"""
    }.mkString("\n")
    val constants = s"""const TICK_RATE := ${RaceLimits.TickRate}
       |const MAX_TICKS := ${RaceLimits.MaxTicks}
       |const MAX_RUNNERS := ${RaceLimits.MaxRunners}
       |const DNF := ${Finish.DidNotFinish}
       |const LIVE := "${StreamBinding.Live}"
       |const REPLAY := "${StreamBinding.Replay}"
       |const SEASONS := ${RaceSeason.values.map(_.code).mkString("[",", ","]")}
       |const CONTROLS := {
       |$controls
       |}
       |
       |
       |static func path(career: String, attempt: String, version: String, replay: bool, manual: bool) -> String:
       |\tvar mode := REPLAY if replay else LIVE
       |\tvar suffix := "?${StreamBinding.Input}=${StreamBinding.Manual}" if manual and not replay else ""
       |\treturn "/api/${Protocol.Path}/%s/%s/%s/%s" % [mode, career.uri_encode(), attempt.uri_encode(), version.uri_encode()] + suffix
       |""".stripMargin
    val codec = s"""const Wire := preload("${base}wire.gd")
       |const RaceInput := preload("$base${contracts.typePath("RaceInput")}")
       |const RaceSnapshot := preload("$base${contracts.typePath("RaceSnapshot")}")
       |
       |
       |static func control($parameters) -> RaceInput:
       |\tvar raw := {$body}
       |\treturn RaceInput.new(raw) if Wire.accepts_input("RaceInput", raw) else null
       |
       |
       |static func snapshot(data: Variant, attempt_id: String, expected: Array[int]) -> RaceSnapshot:
       |\tif not Wire.accepts("RaceSnapshot", data) or data.attemptId != attempt_id:
       |\t\treturn null
       |\tif not expected.is_empty():
       |\t\tif expected.size() != data.field.size():
       |\t\t\treturn null
       |\t\tfor runner: Dictionary in data.field:
       |\t\t\tif not expected.has(int(runner.runnerId)):
       |\t\t\t\treturn null
       |\treturn RaceSnapshot.new(data)
       |""".stripMargin
    Map(
      contracts.modelPath("RacePhase") -> (withIndex + labels("Phase",Phase.values.toList.map(Phase.toString))),
      contracts.modelPath("ErrorCode") -> (withIndex + labels("ErrorCode",ErrorCode.values.toList.map(ErrorCode.toString))),
      contracts.modelPath("Weather") -> (prefix + s"enum Value { $weather }\n"),
      "race/RaceConstants.gd" -> (prefix + constants),
      "race/RaceStreamCodec.gd" -> (prefix + codec))
