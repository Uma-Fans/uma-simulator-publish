package services.system.objects

/** HTTP and streams change together. Database, catalog and game rule versions are independent. */
object Protocol:
  val Version = 3
  val Path = s"v$Version"
  val RetryDays = 7
  val MillisPerDay = 86400000L

  def utcDay(millis: Long): Int = Math.toIntExact(Math.floorDiv(millis,MillisPerDay))
  def firstOpenDay(millis: Long): Int = utcDay(millis) - RetryDays
