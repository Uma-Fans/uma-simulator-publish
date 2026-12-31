package services.system.routes

import cats.effect.IO
import io.circe.Json
import java.sql.Connection
import services.account.objects.{Session,UserId}
import services.career.objects.RequestId

/** Only the composition root chooses the account and receipt owners. */
private[system] trait CommandAccess:
  def resolve(c: Connection, token: String): IO[Session]
  def lock(c: Connection, session: Session): IO[Unit]
  def firstOpen(c: Connection): IO[Int]
  def advance(c: Connection, first: Int): IO[Unit]
  def hold(c: Connection): IO[Int]
  def lookup(c: Connection, owner: UserId, key: RequestId, fingerprint: String): IO[Option[Json]]
  def record(c: Connection, owner: UserId, key: RequestId, name: String, fingerprint: String, result: Json,
      createdMs: Long): IO[Unit]
