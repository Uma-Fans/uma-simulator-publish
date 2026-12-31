package services.system

import io.circe.Json
import io.circe.parser.parse
import io.circe.syntax.*
import scala.compiletime.testing.typeCheckErrors
import services.catalog.objects.SkillId
import services.race.objects.RaceInput
import services.system.objects.Wire
import services.system.routes.{PublicApi, Route, RoutePolicy}
import services.training.objects.DrillSample

class WireSuite extends munit.FunSuite:
  test("only explicit scalar codecs flatten records and enums cannot hide a payload") {
    final case class Reading(value: Int) derives Wire.Format
    assertEquals(Wire.of[Reading], Wire.Record("Reading",List("value" -> Wire.of[Int])))
    val errors = typeCheckErrors("""
      enum Choice:
        case Rest
        case Train(id: Int)
      services.system.objects.Wire.Format.derived[Choice]
    """)
    assert(errors.exists(_.message.contains("singleton cases")),errors.toString)
  }

  test("reject ambiguous map keys and out-of-domain race controls before decoding") {
    val scores = Wire.of[Map[SkillId,String]]
    assert(Wire.accepts(scores,Json.obj("12" -> "ok".asJson)))
    for key <- List("01","-0","+2","2147483648","speed") do
      val body = Json.obj(key -> "invalid".asJson)
      assert(!Wire.accepts(scores,body))
      intercept[IllegalArgumentException](ContractCheck.validate(scores,body,"skills"))
    val input = RaceInput(0,-1,1,0)
    assert(Wire.accepts(Wire.of[RaceInput],input.asJson))
    for bad <- List(input.copy(sequence = -1),input.copy(sequence = Int.MaxValue),
      input.copy(pace = -1.5),input.copy(steering = 1.01),input.copy(effort = -0.01)) do
      assert(!Wire.accepts(Wire.of[RaceInput],bad.asJson))
  }

  test("reject request shapes that contradict the trusted identity or receipt policy at registration") {
    val command = PublicApi.byName("startcareer")
    def register(policy: RoutePolicy, fields: (String, Wire)*): Route =
      new Route(command.service, command.message, Some(Wire.Record("Probe", fields.toList)),
        command.response, policy, command.decode)

    val receipt = "requestId" -> Wire.of[String]
    intercept[IllegalArgumentException](register(RoutePolicy.Command))
    intercept[IllegalArgumentException](register(RoutePolicy.Staged, "requestId" -> Wire.of[Int]))
    intercept[IllegalArgumentException](register(RoutePolicy.OwnedRead, receipt))
    for key <- List("userId", "userToken") do
      intercept[IllegalArgumentException](register(RoutePolicy.Command, receipt, key -> Wire.of[String]))
  }

  test("validate present optional coordinates, finite values, collection limits and integer range") {
    val shape = Wire.of[DrillSample]
    def read(s: String) = parse(s).fold(throw _,identity)
    assert(!Wire.accepts(shape,read("""{"trace":[],"book":null}""")))
    assert(Wire.accepts(shape,read("""{"objectId":"goal","trace":[]}""")))
    assert(Wire.accepts(shape,read("""{"objectId":"goal","trace":[],"book":null}""")))
    val valid = read("""{"objectId":"goal","trace":[],"book":{"x":0,"z":2}}""")
    assert(Wire.accepts(shape,valid))
    for invalid <- List("""{"objectId":"goal","trace":[],"book":{"x":0,"z":2,"y":4}}""",
      """{"objectId":"goal","trace":[],"book":{"z":2}}""","""{"objectId":"goal","trace":[],"book":{"x":1e500,"z":2}}""",
      """{"objectId":"goal","trace":[{"elapsedMs":2147483648,"x":0,"y":0,"z":0}]}""",
      """{"objectId":"goal","trace":[{"elapsedMs":1.1,"x":0,"y":0,"z":0}]}""") do
      assert(!Wire.accepts(shape,read(invalid)))
    assert(!Wire.accepts(Wire.Sequence(shape),Vector.fill(101)(valid).asJson))
    assert(!Wire.accepts(Wire.Dictionary(shape),Json.obj("a" -> Json.obj())))
  }

  test("requests, responses and generated time fields use exact integer ranges") {
    for (shape,min,max) <- List((Wire.of[Int],Int.MinValue.toLong,Int.MaxValue.toLong),
        (Wire.of[Long],-9007199254740991L,9007199254740991L)) do
      for n <- List(min,max,0L) do
        assert(Wire.accepts(shape,n.asJson))
        ContractCheck.validate(shape,n.asJson,"bound")
      for n <- List((min-1).asJson,(max+1).asJson,0.125.asJson,"1".asJson) do
        assert(!Wire.accepts(shape,n))
        intercept[IllegalArgumentException](ContractCheck.validate(shape,n,"out of range"))
    val expires = PublicApi.byName("signin").response.asInstanceOf[Wire.Record].fields.toMap.apply("expires")
    assertEquals(expires,Wire.of[Long])
    assert(Wire.accepts(expires,1797601234567L.asJson))
    ContractCheck.validate(Wire.Sequence(expires),Vector.fill(101)(0).asJson,"unbounded output")
  }
