package services.system

import cats.effect.unsafe.implicits.global
import cats.syntax.all.*
import io.circe.Json
import io.circe.parser.parse
import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.nio.file.{Files,Path}
import scala.jdk.CollectionConverters.*
import scala.util.Using
import services.account.objects.UserId
import services.career.api.{ListCareersMessage, ResumeCareerMessage}
import services.career.objects.CareerStatus
import services.career.objects.apiTypes.{CareerRequest,CareerView}
import services.catalog.api.ReadCatalogMessage
import services.system.objects.{Protocol,Wire}
import services.system.routes.PublicApi

class SaveFixtureSuite extends DatabaseTest:
  /** Restore the original ordering for the frozen protocol-3 checksum. A new
    * service file must not silently add, drop or change a public declaration.
    */
  private def contractSnapshot(root: Path): String =
    val entries = Using.resource(Files.list(root)) { files =>
      files.iterator.asScala.map(_.resolve("contracts.gd")).filter(Files.isRegularFile(_)).toList.flatMap { path =>
        val source = Files.readString(path).split("const TYPES = ", 2).last
        parse(source).fold(throw _,identity).asObject.get.toList
      }
    }
    assertEquals(entries.map(_._1).distinct.size, entries.size)
    val prefix = Files.readString(root.resolve("contracts.gd")).linesIterator.take(4).mkString("\n")
    s"$prefix\nconst TYPES = ${Json.fromFields(entries.sortBy(_._1)).spaces2}\n"

  /** Reconstruct just the two historical shallow stream wrappers from today's
    * wire descriptors. Their original digests still constrain field order, names
    * and scalar representation. checkApi separately verifies the recursive code.
    */
  private def streamProjection(record: Wire.Record): String =
    val fields = record.fields.map {
      case (name,Wire.Scalar(kind)) => name -> kind
      case (name,Wire.Bounded(Wire.Scalar(kind),_)) => name -> kind
      case (name,Wire.Sequence(_)) => name -> "Array"
      case other => fail(s"Unexpected P3 stream field $other")
    }
    val members = fields.map((k,t) => s"var $k: $t").mkString("\n")
    val assignments = fields.map { (k,t) =>
      val get = s"""fields.get("$k")"""
      val access = if t == "int" then s"int($get)" else get
      s"\t$k = $access"
    }.mkString("\n")
    s"""# Generated from Scala PublicApi. Run sbt generateApi from backend/.
       |extends RefCounted
       |
       |$members
       |
       |
       |func _init(fields: Dictionary) -> void:
       |$assignments
       |""".stripMargin

  test("preserve catalog, profile selections, unchanged API files, stream schemas and UIDs") {
    val db = fresh()
    Schema.initialize(db).unsafeRunSync()
    val data = db.read(c => ReadCatalogMessage().plan(c)).unsafeRunSync()
    val actual = Using.resource(getClass.getResourceAsStream("/catalog.json"))(_.readAllBytes())
    assertEquals(SaveFixture.metadata.get[String]("catalog").toOption.get,SaveFixture.hash(actual))
    assertEquals(data.profiles.keys.map(_.value).toVector.sorted,
      SaveFixture.metadata.get[Vector[Int]]("profiles").toOption.get)
    assertEquals(Protocol.Version,3)
    assertEquals(PublicApi.routes.size,19)
    assertEquals(PublicApi.streams.size,2)
    val root = Path.of("../game/main/apis")
    val streams = PublicApi.streams.collect { case r: Wire.Record => s"types/${r.name}.gd" -> r }.toMap
    assertEquals(streams.keySet,Set("types/RaceInput.gd","types/RaceSnapshot.gd"))
    // P3 recorded a flat types/ folder. Require a single owner for each script,
    // then compare its original UID and project only the moved imports for hashing.
    val generated = SaveFixture.metadata.get[Map[String,String]]("generated").toOption.get
    val services = Using.resource(Files.list(root))(_.iterator.asScala.filter(Files.isDirectory(_)).toList)
    val typePaths = generated.keysIterator.filter(_.startsWith("types/")).map { name =>
      val matches = services.filter(dir => Files.isRegularFile(dir.resolve(name)))
      assertEquals(matches.size, 1, name)
      name -> s"${matches.head.getFileName}/$name"
    }.toMap
    def script(name: String): String = typePaths.getOrElse(name, name)
    generated.foreach { (name,hash) =>
      val text = if name == "contracts.gd" then contractSnapshot(root)
        else if streams.contains(name) then streamProjection(streams(name))
        else
          val source = Files.readString(root.resolve(script(name))).replace("\r\n","\n")
          // Keep each existing HTTP wrapper's exact P3 surface before the added typed projection.
          if name.startsWith("types/") then source.split("\n\nconst Model :=",2).head
          else typePaths.foldLeft(source) { case (text, (original, current)) =>
            text.replace(s"res://game/main/apis/$current", s"res://game/main/apis/$original")
          }
      assertEquals(SaveFixture.hash(text.getBytes(UTF_8)),hash,name)
    }
    assert(!contractSnapshot(root).contains("SessionHandle"))
    SaveFixture.metadata.get[Map[String,String]]("uids").toOption.get.foreach { (name,uid) =>
      val path = script(name.stripSuffix(".uid")) + ".uid"
      assertEquals(Files.readString(root.resolve(path)).trim,uid,name)
    }
  }

  test("mark all four current careers once, then reopen without rerolling") {
    val db = SaveFixture.restore(fresh())
    val owner = UserId("local")
    def views = db.snapshot { c =>
      ListCareersMessage(owner).plan(c).flatMap(_.careers.traverse { item =>
        ResumeCareerMessage(owner,CareerRequest(item.careerId)).plan(c)
      })
    }.unsafeRunSync().map(v => v.status -> v).toMap
    Schema.initialize(db).unsafeRunSync()
    val saved = views
    assertEquals(saved.size,4)
    val out = Files.createDirectories(Path.of("target/fixture"))
    saved.foreach { (status,view) =>
      val json = view.asJson
      ContractCheck.validate(Wire.of[CareerView],json,status.toString)
      Files.writeString(out.resolve(s"career-$status.json"),json.noSpaces)
    }
    assert(saved.values.forall(_.runners.size == 37))
    assertEquals(saved(CareerStatus.Training).session.get.progress,1)
    assertEquals(saved(CareerStatus.Racing).race.get.tick,242)
    assertEquals(saved(CareerStatus.Exploring).latest.get.actions.size,37)
    assertEquals(saved(CareerStatus.AwaitingRetry).retries,3)
    Schema.initialize(db).unsafeRunSync()
    assertEquals(views,saved)
  }
