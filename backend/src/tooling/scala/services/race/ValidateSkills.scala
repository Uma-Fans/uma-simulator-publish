package services.race

import io.circe.parser.decode
import java.nio.charset.StandardCharsets.UTF_8
import scala.util.Using
import services.catalog.objects.CatalogData
import services.race.utils.SkillCompiler

object ValidateSkills:
  def main(args: Array[String]): Unit =
    val source = Using.resource(getClass.getResourceAsStream("/catalog.json"))(s => String(s.readAllBytes(),UTF_8))
    val skills = decode[CatalogData](source).fold(throw _,identity).skills
    SkillCompiler.compile(skills.map(s => s.id -> s).toMap)
    println(s"Validated ${skills.size} skill definitions")
