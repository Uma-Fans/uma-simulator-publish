package services.system.routes

import io.circe.Json
import java.nio.file.{Files, Path}
import scala.jdk.CollectionConverters.*
import scala.util.Using
import services.system.objects.{Protocol, Wire}

/** Keep every public shape beside its owning service's callers. Shared references use
  * the same immutable index even when the consumer belongs to a different service.
  */
private[routes] final class GodotContracts(backend: Path):
  private val owners = Using.resource(Files.walk(backend)) { paths =>
    paths.iterator.asScala.filter(p => p.toString.endsWith(".scala")).map(backend.relativize)
      .filter(p => p.getNameCount >= 3 && p.getName(1).toString == "objects").toList
      .groupMap(_.getFileName.toString.stripSuffix(".scala"))(_.getName(0).toString)
  }

  private def owner(name: String): String = owners.getOrElse(name, Nil) match
    case service :: Nil => service
    case matches => throw IllegalArgumentException(
      s"Expected one objects/ source for public type $name, found: ${matches.mkString(", ")}")

  def typePath(name: String): String = s"${owner(name)}/types/$name.gd"

  def modelPath(name: String): String =
    val source = if name == "RacePhase" then "Phase" else name
    s"${owner(source)}/models/$name.gd"

  def files(definitions: List[(String, Json)], header: String, base: String): Map[String, String] =
    val services = definitions.groupBy((name, _) => owner(name)).toList.sortBy(_._1)

    val prefix = header + "extends RefCounted\n\n"
    val schemas = services.map { (service, records) =>
      s"$service/contracts.gd" -> (prefix + "const TYPES = " + Json.fromFields(records).spaces2 + "\n")
    }
    val imports = services.map { (service, _) =>
      s"""const ${service.capitalize} := preload("${base}$service/contracts.gd")"""
    }
    val entries = services.flatMap { (service, records) =>
      records.map { (name, _) => s"""\t"$name": ${service.capitalize}.TYPES.$name,""" }
    }
    // Keep the P3 #value signatures byte-for-byte. Key constraints are additional metadata.
    def intKeys(w: Wire): List[String] = w match
      case Wire.Record(n,fs) => fs.flatMap {
        case (k,Wire.Dictionary(_, Wire.Key.Int32)) => List(s"$n.$k")
        case (_,nested) => intKeys(nested)
      }
      case Wire.Optional(v) => intKeys(v)
      case Wire.Sequence(v) => intKeys(v)
      case _ => Nil
    val roots = PublicApi.streams ++ PublicApi.routes.flatMap(r => r.response :: r.request.toList)
    val keys = Json.arr(roots.flatMap(intKeys).distinct.sorted.map(Json.fromString)*).noSpaces
    val index = s"""${prefix}const PROTOCOL := ${Protocol.Version}
                   |const MAX_INPUT_ITEMS := ${Wire.MaxInputItems}
                   |const INT_MAP_KEYS := $keys
                   |
                   |${imports.mkString("\n")}
                   |
                   |const TYPES = {
                   |${entries.mkString("\n")}
                   |}
                   |""".stripMargin
    schemas.toMap + ("contracts.gd" -> index)
