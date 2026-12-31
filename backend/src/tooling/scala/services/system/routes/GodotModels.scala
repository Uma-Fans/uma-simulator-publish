package services.system.routes

import services.system.objects.Wire
import services.system.objects.Wire.*

/** Project already validated JSON into typed values. HTTP callers still expose
  * their P3 fields to external scripts until those consumers migrate.
  */
private[routes] final class GodotModels(header: String, base: String, contracts: GodotContracts):
  private val prefix = header + "extends RefCounted\n\n"

  private def records(w: Wire): List[Record] = w match
    case r: Record => r :: r.fields.flatMap((_, child) => records(child))
    case Sequence(v) => records(v)
    case Optional(v) => records(v)
    case _ => Nil

  private def composite(r: Record): Boolean = r.fields.exists {
    case (_, _: Sequence | _: Dictionary | _: Record | _: Optional) => true
    case _ => false
  }

  def http(root: Wire, legacy: String): String = root match
    case r: Record if composite(r) =>
      val args = r.fields.map((k,_) => s""""$k": $k""").mkString(", ")
      legacy + s"""
        |
        |const Model := preload("$base${contracts.modelPath(r.name)}")
        |
        |
        |func typed() -> Model:
        |\treturn Model.new({$args})
        |""".stripMargin
    case _ => legacy

  private def kind(w: Wire): String = w match
    case Scalar("int53") => "int"
    case Scalar(k) => k
    case Bounded(v,_) => kind(v)
    case Enumeration("Phase",_) => "RacePhase.Value"
    case Enumeration(_,_) => "String"
    case Record(n,_) => n
    case Optional(r: Record) => r.name
    case Optional(_) => "Variant"
    case Sequence(element) => s"Array[${kind(element)}]"
    case Dictionary(element,key) =>
      val k = if key == Key.Int32 then "int" else "String"
      s"Dictionary[$k, ${kind(element)}]"

  private def decode(w: Wire, v: String): String = w match
    case Scalar("int" | "int53") => s"int($v)"
    case Scalar("float") => s"float($v)"
    case Bounded(t,_) => decode(t,v)
    case Record(n,_) => s"$n.new($v)"
    case Enumeration("Phase",_) => s"RacePhase.parse($v)"
    case Optional(t) => s"${decode(t,v)} if $v != null else null"
    case _ => v

  private def read(owner: String, key: String, w: Wire): String =
    val value = s"""fields.get("$key")"""
    def sequence(element: Wire, indent: String): String =
      s"""${indent}for item: Variant in $value:
         |$indent\t$key.append(${decode(element,"item")})
         |$indent$key.make_read_only()""".stripMargin
    w match
      case Sequence(t) => sequence(t,"\t")
      case Optional(Sequence(t)) =>
        s"""\tif $value != null:
           |\t\tvar values: Array[${kind(t)}] = []
           |\t\t$key = values
           |${sequence(t,"\t\t")}""".stripMargin
      case Dictionary(t,k) =>
        val index = if k == Key.Int32 then "int(id)" else "id"
        s"""\tfor id: String in $value:
           |\t\t$key[$index] = ${decode(t,s"$value[id]")}
           |\t$key.make_read_only()""".stripMargin
      case _ if owner == "RaceAttemptView" && key == "weather" => s"\t$key = int($value) as Weather.Value"
      case _ => s"\t$key = ${decode(w,value)}"

  private def encode(w: Wire, v: String): String = w match
    case _: Record => s"$v.to_wire()"
    case Enumeration("Phase",_) => s"RacePhase.label($v)"
    case Optional(_: Scalar | _: Enumeration) => v
    case Optional(t) => s"${encode(t,v)} if $v != null else null"
    case Sequence(r: Record) => s"$v.map(func(item: ${r.name}) -> Dictionary: return item.to_wire())"
    case _: Dictionary => s"encoded_$v"
    case _: Sequence => s"$v.duplicate()"
    case _ => v

  private def model(r: Record): String =
    val weather = r.name == "RaceAttemptView"
    val imports = r.fields.flatMap { (_, t) =>
      def refs(w: Wire): List[String] = w match
        case Record(n,_) => List(n)
        case Sequence(v) => refs(v)
        case Optional(v) => refs(v)
        case Enumeration("Phase",_) => List("RacePhase")
        case _ => Nil
      refs(t)
    } ++ Option.when(weather)("Weather")
    val constants = imports.distinct.sorted.map(n =>
      s"""const $n := preload("$base${contracts.modelPath(n)}")""").mkString("\n")
    val fields = r.fields.map { (k,t) =>
      val typ = if weather && k == "weather" then "Weather.Value" else kind(t)
      s"var $k: $typ"
    }.mkString("\n")
    val init = r.fields.map((k,t) => read(r.name,k,t)).mkString("\n")
    val maps = r.fields.collect { case (k,_: Dictionary) =>
      s"\tvar encoded_$k := {}\n\tfor id in $k:\n\t\tencoded_$k[str(id)] = $k[id]\n"
    }.mkString
    val props = r.fields.map((k,t) => s"""\t\t"$k": ${encode(t,k)},""").mkString("\n")
    val helpers = if r.name == "Finish" then "\n\nfunc did_finish() -> bool:\n\treturn seconds >= 0.0\n" else ""
    prefix + (if constants.isEmpty then "" else constants + "\n\n") + fields +
      s"""
         |
         |
         |func _init(fields: Dictionary) -> void:
         |$init
         |
         |
         |func to_wire() -> Dictionary:
         |$maps\treturn {
         |$props
         |\t}
         |$helpers""".stripMargin

  def files(roots: List[Wire]): Map[String,String] =
    val streams = PublicApi.streams.toSet
    val included = roots.filter {
      case r: Record => composite(r) || streams(r)
      case _ => false
    }
    // Only nested request records cross a page boundary. The top-level
    // request already has a concrete Message class.
    val inputs = PublicApi.routes.flatMap(_.request).flatMap(records(_).drop(1))
    (included.flatMap(records) ++ inputs).distinct.map { r =>
      val path = if streams(r) then contracts.typePath(r.name) else contracts.modelPath(r.name)
      path -> model(r)
    }.toMap
