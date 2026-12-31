package services.system

import cats.effect.IO
import cats.syntax.all.*
import java.sql.Connection
import services.account.objects.UserId
import services.account.tables.AccountTable.AccountTableInitializer
import services.account.tables.SessionTable.{SessionTable, SessionTableInitializer}
import services.career.api.ResumeCareerMessage
import services.career.objects.CareerId
import services.career.objects.apiTypes.CareerRequest
import services.career.tables.CareerTable.{CareerTable,CareerTableInitializer}
import services.career.tables.CommandReceiptTable.{CommandReceiptTable,CommandReceiptTableInitializer}
import services.career.tables.ReceiptCutoffTable.{ReceiptCutoffTable,ReceiptCutoffTableInitializer}
import services.career.tables.RunnerTable.RunnerTableInitializer
import services.catalog.api.PinnedCatalogMessage
import services.catalog.tables.CatalogArchiveTable.{CatalogArchiveTable,CatalogArchiveTableInitializer}
import services.race.objects.AttemptId
import services.race.tables.RaceAttemptTable.{RaceAttemptTable,RaceAttemptTableInitializer}
import services.race.tables.RaceInputChunkTable.{RaceInputChunkTable,RaceInputChunkTableInitializer}
import services.skills.tables.SkillBookTable.SkillBookTableInitializer
import services.system.tables.SchemaHistoryTable.{SchemaHistoryTable, SchemaHistoryTableInitializer}
import services.system.tables.{Database,TableInitializer}
import services.training.tables.FriendshipTable.FriendshipTableInitializer
import services.training.tables.TrainingSessionTable.TrainingSessionTableInitializer

/** One storage baseline. An upgrade appends its marker only after the existing data passes. */
object Schema:
  private val owners = Vector(SchemaHistoryTableInitializer,AccountTableInitializer,SessionTableInitializer,
    CatalogArchiveTableInitializer,CareerTableInitializer,RunnerTableInitializer,CommandReceiptTableInitializer,
    SkillBookTableInitializer,TrainingSessionTableInitializer,FriendshipTableInitializer,
    RaceAttemptTableInitializer,RaceInputChunkTableInitializer,ReceiptCutoffTableInitializer)
  private val baseline = Vector(7 -> TableInitializer.digest(owners.map(_.checksum)))

  // Preserve exactly the six checkpoints issued by the previous release. No former DDL runs here.
  private[system] def inherited(local: Boolean): Vector[(Int,String)] =
    val hashes = if local then Vector(
      "4b5c6138a004692307c3dec64bb27ab6732bcb98f2b18326de61f76fdb9a8e11",
      "5d8e98973e187a9e4b1581bf2e5d8aaffebb44658a295f46d232722f971b82fe",
      "4ca8d2dbb251867281a80280eca86c25dd668bb9ed289eac022901deaf95dc94",
      "d474a7bc1d604ebd1758ff7da458b56511157e871bbee253965df958e615b3b9",
      "f4186428618839c5e62f9a5837ce613d6182543a052692d11712c15b03a2c5aa",
      "0924c9f0b8c9a232f23ab7b023eac83c0ca90323d6c9b658d3d11a27e426f67f")
    else Vector(
      "8ac4a9e71d5dab65c27650d9341118999a288054e62e1e65bfce55069012974d",
      "ca23fc1cccac4f7e6a8b1c735e7a7189bd93a057d6de21505de68db3d12e6f01",
      "504ef85b59bf44a4344499ac3d7be2001c2caeb639a771e077bf1f0ea59f8de5",
      "82aebc8060eb7675e823556df40aba1cf4207748f3d6da22c1a5ede040aff20a",
      "282fb840ac681e3ee2fc4c6838dbab00efd4e44c8706503d197a6ca94ab139ae",
      "6d71b347991ce09ad5bb8053af7cd074b394ec41e86eeabdbad4689d5f7e41a1")
    hashes.zipWithIndex.map((value,i) => (i+1) -> value)

  private def current(local: Boolean, steps: Vector[(Int,String)]): Boolean =
    steps == baseline || steps == inherited(local) ++ baseline

  private[system] final class Incompatible(reason: String, cause: Throwable = null)
    extends Exception(s"Incompatible save. $reason Keep the original. Check a backup in a separate location.",cause)

  private def check[A](reason: String)(work: IO[A]): IO[A] = work.adaptError {
    case e if !e.isInstanceOf[java.sql.SQLException] && !e.isInstanceOf[Incompatible] => Incompatible(reason,e)
  }

  private def fresh(c: Connection): IO[Boolean] =
    check("No version history. Open a copy with the matching release.")(SchemaHistoryTable.fresh(c))

  // Only global prerequisites live on the ordinary startup path.
  private def validate(c: Connection, local: Boolean, creating: Boolean): IO[Boolean] =
    val expected = if local then "e3d661fc74e82998274e18eff86147427735f996606af37c0d9df319aa69b050"
      else "21afd4507b0cd1328236f733f3bc398ad23c6311a04b16821a51b955ee3c5832"
    for
      hash <- SchemaHistoryTable.fingerprint(c)
      _ <- IO.raiseUnless(hash == expected)(Incompatible("The table layout differs. Check the matching release."))
      existing <- SchemaHistoryTable.applied(c)
      _ <- IO.raiseWhen(existing.exists(_._1 > 7))(Incompatible("This database needs a newer release."))
      upgrade = existing == inherited(local)
      _ <- IO.raiseUnless(creating || upgrade || current(local,existing))(
        Incompatible("Incomplete or changed schema history. Check the matching release."))
      _ <- check("Missing or invalid receipt cutoff.")(ReceiptCutoffTable.current(c))
      _ <- IO.unlessA(creating)(CatalogArchiveTable.populated(c).flatMap(ok =>
        IO.raiseUnless(ok)(Incompatible("Missing catalog archive. Restore it with the save."))))
    yield upgrade

  // Each page is fully materialized and its cursor closed before any further queries.
  private def scan[A](page: Option[A] => IO[Vector[A]])(inspect: A => IO[Unit]): IO[Long] =
    def loop(after: Option[A], count: Long): IO[Long] = page(after).flatMap { rows =>
      if rows.isEmpty then IO.pure(count)
      else rows.traverse_(inspect) *> IO.defer(loop(rows.lastOption,count + rows.size))
    }
    loop(None,0L)

  private def verify(c: Connection): IO[(Long,Long)] =
    for
      _ <- check("Check archived gameplay catalogs.")(CatalogArchiveTable.verify(c))
      _ <- check("Check command receipts.")(CommandReceiptTable.verify(c))
      careers <- scan[(UserId,CareerId)](after => CareerTable.inventory(c,after.map(_._2))) { (owner,id) =>
        check("Check the career, its participants and the current activity.")(ResumeCareerMessage(owner,CareerRequest(id)).plan(c).void)
      }
      _ <- check("Check race input formats.")(RaceInputChunkTable.verifyFormat(c))
      attempts <- scan[(CareerId,AttemptId)](after => RaceAttemptTable.inventory(c,after)) { (id,event) =>
        check("Check the race and its recorded inputs.") {
          RaceAttemptTable.find(c,id,event).flatMap {
            case None => IO.raiseError(Incompatible("Missing race."))
            case Some(a) => PinnedCatalogMessage(a.setup.version,verifyStored = true).plan(c).void
          }
        }
      }
    yield (careers,attempts)

  /** Stable, read-only snapshot of a stopped copy or isolated restore. Never call initialization here. */
  private[system] def audit(db: Database): IO[(Long,Long)] = db.audit { c =>
    for
      empty <- fresh(c)
      _ <- IO.raiseWhen(empty)(Incompatible("No save tables found."))
      _ <- validate(c,db.local,creating = false)
      totals <- verify(c)
    yield totals
  }

  def initialize(db: Database): IO[Unit] = db.migration(c => initializeInTransaction(c,db.local))

  private[system] def initializeInTransaction(c: Connection, local: Boolean): IO[Unit] =
    for
      _ <- SchemaHistoryTable.lock(c)
      creating <- fresh(c)
      _ <- IO.whenA(creating)(owners.traverse_(_.initialize(c)))
      upgrade <- validate(c,local,creating)
      _ <- IO.whenA(upgrade)(verify(c).void)
      _ <- check("Check the current gameplay catalog.")(CatalogArchiveTableInitializer.archiveCurrent(c))
      _ <- IO.whenA(creating || upgrade)(SchemaHistoryTable.record(c,7,baseline.head._2))
      _ <- IO.whenA(local)(SessionTable.expire(c,Long.MaxValue))
    yield ()

  def ready(db: Database): IO[Boolean] = db.snapshot { c =>
    for
      applied <- SchemaHistoryTable.applied(c)
      _ <- ReceiptCutoffTable.current(c)
      catalog <- CatalogArchiveTable.currentAvailable(c)
    yield catalog && current(db.local,applied)
  }
