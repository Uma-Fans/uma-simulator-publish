package services.career

import cats.effect.unsafe.implicits.global
import io.circe.{Decoder, Json}
import io.circe.syntax.*
import java.util.UUID
import services.account.api.ResolveSessionMessage
import services.career.objects.*
import services.career.objects.apiTypes.*
import services.catalog.objects.*
import services.race.objects.*
import services.race.objects.apiTypes.*
import services.system.DatabaseFixture
import services.system.objects.Protocol
import services.system.routes.PublicApi
import services.system.tables.Database

/** Use public dispatch including the real token boundary and the database transaction. */
final class CareerFixture(val db: Database, hostedAccount: Boolean = false):
  services.system.Schema.initialize(db).unsafeRunSync()
  val name = UUID.randomUUID().toString.take(24)
  private val local = db.local && !hostedAccount
  val router = PublicApi.router(db,Option.when(local)("test-only-launch-key")).unsafeRunSync()
  val token = DatabaseFixture.login(router,local,name)
  val user = db.read(c => ResolveSessionMessage(token).plan(c)).unsafeRunSync().userId
  def key: RequestId = keyOn(Protocol.utcDay(System.currentTimeMillis()))
  def keyOn(day: Int): RequestId = RequestId(day.toString + "." + UUID.randomUUID().toString.replace("-",""))
  def call[T: Decoder](name: String, body: Json): T =
    val result = router.handle(name,token,body).unsafeRunSync()
    services.system.ContractCheck.call(name,body,result)
    result.as[T].fold(throw _,identity)
  def start(id: Int = 100101): CareerView =
    call[CareerView]("startcareer",StartCareerRequest(ProfileId(id),key).asJson)
  def resume(v: CareerView): CareerView =
    call[CareerView]("resumecareer",CareerRequest(v.careerId).asJson)
  def rest(v: CareerView): TurnResult =
    call[TurnResult]("rest",CareerCommand(v.careerId,v.revision,key).asJson)
  def enter(v: CareerView, course: CourseId): RaceAttemptView =
    call[RaceAttemptView]("startrace",StartRaceRequest(v.careerId,v.revision,key,course,Style.PaceChaser).asJson)
