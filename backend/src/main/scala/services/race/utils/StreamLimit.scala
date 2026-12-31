package services.race.utils

import cats.effect.{IO,Resource}
import scala.collection.mutable
import services.account.objects.UserId
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

/** Process-local capacity separate from the persistent controller lease. Only active owners occupy memory. */
private[race] final class StreamLimit(label: String, total: Int, perOwner: Int):
  require(total > 0 && perOwner > 0)
  private val owners = mutable.Map.empty[UserId,Int]
  private var active = 0
  private var refused = 0L
  private[race] def metrics: Map[String,Long] = synchronized {
    Map(label + "Streams" -> active.toLong,label + "Refused" -> refused)
  }
  private[race] def permit(user: UserId): Resource[IO,Unit] =
    Resource.make(IO(synchronized {
      val n = owners.getOrElse(user,0)
      if active >= total || n >= perOwner then
        refused += 1
        throw RuleViolation(ErrorCode.Busy,"Stream capacity reached. Try again shortly.")
      owners.update(user,n+1)
      active += 1
    }))(_ => IO(synchronized {
      if owners(user) == 1 then owners -= user else owners.update(user,owners(user)-1)
      active -= 1
    }))
