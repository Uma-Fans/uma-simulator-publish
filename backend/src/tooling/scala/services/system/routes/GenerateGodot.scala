package services.system.routes

import io.circe.Json
import io.circe.syntax.*
import java.nio.file.{Files, Path}
import scala.jdk.CollectionConverters.*
import scala.util.Using
import services.system.objects.Wire

/** Build-time only. Regeneration never touches existing Godot UIDs or hand-written transport. */
object GenerateGodot:
  private val header = "# Generated from Scala PublicApi. Run sbt generateApi from backend/.\n"
  private val base = "res://game/main/apis/"

  private def gdType(w: Wire): String = w match
    case Wire.Bounded(v,_) => gdType(v)
    case Wire.Scalar("int53") => "int"
    case Wire.Scalar(k) => k
    case Wire.Optional(_) => "Variant"
    case Wire.Sequence(_) => "Array"
    case Wire.Enumeration(_, _) => "String"
    case _ => "Dictionary"

  private def signature(w: Wire): String = w match
    case Wire.Scalar(k) => k
    case Wire.Optional(v) => "?" + signature(v)
    case Wire.Sequence(v) => "[]" + signature(v)
    case Wire.Bounded(v,_) => signature(v)
    case Wire.Dictionary(v,_) => "#" + signature(v)
    case Wire.Enumeration(name, _) => name
    case Wire.Record(name, _) => name

  private def fields(w: Wire): List[(String, Wire)] = w match
    case Wire.Record(_, fs) => fs
    case _ => throw new IllegalArgumentException("Use a named public record")

  private def declarations(w: Wire): List[(String, Json)] = w match
    case Wire.Scalar(_) => Nil
    case Wire.Optional(v) => declarations(v)
    case Wire.Sequence(v) => declarations(v)
    case Wire.Bounded(v,_) => declarations(v)
    case Wire.Dictionary(v,_) => declarations(v)
    case Wire.Enumeration(name, labels) => List(name -> labels.asJson)
    case Wire.Record(name, fs) =>
      val shape = Json.fromFields(fs.map((k, t) => k -> signature(t).asJson))
      (name -> shape) :: fs.flatMap((_, t) => declarations(t))

  private def caller(r: Route, contracts: GodotContracts): String =
    val fs = r.request.toList.flatMap(fields)
    val result = signature(r.response)
    val args = fs.map((k,t) => s"p_$k: ${gdType(t)}").mkString(", ")
    val members = fs.map((k,t) => s"var $k: ${gdType(t)}").mkString("\n")
    val init = fs.map((k,_) => s"\t$k = p_$k").mkString("\n")
    val ctor = if fs.isEmpty then "" else s"\n$members\n\n\nfunc _init($args) -> void:\n$init\n"
    val body = fs.map((k,_) => s"\"$k\": $k").mkString("{", ", ", "}")
    s"""${header}extends RefCounted
       |
       |const Response := preload("$base${contracts.typePath(result)}")
       |const ROUTE := "${r.name}"
       |const REQUEST := "${r.request.map(signature).getOrElse("")}"
       |$ctor
       |
       |func send(client: Node) -> Response:
       |\tvar result: Variant = await client.send_message(ROUTE, REQUEST, "$result", $body, ${r.policy.authenticated}, ${r.policy.receipt})
       |\treturn Response.new(result) if result != null else null
       |""".stripMargin

  private def response(w: Wire): String =
    val members = fields(w).map((k,t) => s"var $k: ${gdType(t)}").mkString("\n")
    val init = fields(w).map { (k,t) =>
      val access = s"""fields.get("$k")"""
      val cast = if gdType(t) == "int" then s"int($access)" else access
      s"\t$k = $cast"
    }.mkString("\n")
    s"""${header}extends RefCounted
       |
       |$members
       |
       |
       |func _init(fields: Dictionary) -> void:
       |$init
       |""".stripMargin

  private def files(backend: Path): Map[String, String] =
    val routes = PublicApi.routes
    val types = (PublicApi.error :: PublicApi.streams) ++ routes.flatMap(r => r.response :: r.request.toList)
    val declarationsByName = types.flatMap(declarations).distinct.sortBy(_._1)
    require(declarationsByName.map(_._1).distinct.size == declarationsByName.size, "Conflicting public types")
    val contracts = new GodotContracts(backend)
    val callers = routes.map(r => s"${r.service}/${r.message}.gd" -> caller(r, contracts))
    val models = new GodotModels(header, base, contracts)
    val roots = routes.map(_.response).distinct
    val responses = roots.map(w =>
      contracts.typePath(signature(w)) -> models.http(w,response(w)))
    (callers ++ responses).toMap ++ contracts.files(declarationsByName, header, base) ++
      models.files(roots ++ PublicApi.streams) ++ GodotStreams.files(header, base, contracts)

  def main(args: Array[String]): Unit =
    val root = Path.of(args(0))
    val backend = Path.of(args(1))
    val generated = files(backend)
    for route <- PublicApi.routes do
      val source = backend.resolve(route.service).resolve("api").resolve(route.message + ".scala")
      require(Files.isRegularFile(source), s"Missing Scala counterpart: $source")
    val check = args.contains("--check")
    val existing = if Files.isDirectory(root) then Using.resource(Files.walk(root)) { paths =>
      paths.iterator.asScala.filter(p => p.toString.endsWith(".gd")).filter { p =>
        val rel = root.relativize(p)
        rel.getNameCount > 1 || Files.readString(p).startsWith(header)
      }.map(p => root.relativize(p).toString.replace('\\', '/')).toSet
    } else Set.empty[String]
    val extra = existing.diff(generated.keySet)
    require(extra.isEmpty, "Remove obsolete callers and their UIDs: " + extra.mkString(", "))
    if check then
      val ids = generated.keys.map { file =>
        val uid = root.resolve(file + ".uid")
        require(Files.isRegularFile(uid),s"Missing UID for $file")
        val id = Files.readString(uid).trim
        require(id.matches("uid://[a-z0-9]+"),s"Invalid UID for $file")
        id
      }.toList
      require(ids.distinct.size == ids.size,"Duplicate API UIDs")
      Using.resource(Files.walk(root)) { paths =>
        paths.iterator.asScala.filter(_.toString.endsWith(".gd.uid")).foreach { uid =>
          require(Files.isRegularFile(Path.of(uid.toString.stripSuffix(".uid"))),s"Orphan API UID $uid")
        }
      }
    for (file, body) <- generated do
      val path = root.resolve(file)
      val existing = Option.when(Files.exists(path))(Files.readString(path).replace("\r\n","\n"))
      if check then
        require(existing.contains(body), s"Missing or stale API: $file")
      else if !existing.contains(body) then
        Files.createDirectories(path.getParent)
        Files.writeString(path, body)
    println(s"Godot: ${PublicApi.routes.size} public callers, ${PublicApi.streams.size} stream records")
