package services.system.utils

/** One lifetime histogram and six ten-second buckets. Bounds are in microseconds. */
private[system] final class Latency(clock: () => Long = () => System.nanoTime()):
  private val upper = Array.tabulate(241)(i => if i < 8 then i.toLong else (8L + i % 8) << (i / 8 - 1))
  private class Sample:
    val counts = new Array[Long](upper.length)
    var maximum = 0L
    var epoch = Long.MinValue
  private val all = Sample()
  private val recent = Array.fill(6)(Sample())
  private def epoch = Math.floorDiv(clock(),10000000000L)

  private[system] def record(nanos: Long): Unit = synchronized {
    val us = math.max(0L,(nanos + 999) / 1000)
    val i = java.util.Arrays.binarySearch(upper,us)
    val index = if i >= 0 then i else math.min(upper.length - 1,-i - 1)
    val now = epoch
    val bucket = recent(Math.floorMod(now,recent.length))
    if bucket.epoch != now then
      java.util.Arrays.fill(bucket.counts,0L)
      bucket.maximum = 0L
      bucket.epoch = now
    all.counts(index) += 1
    all.maximum = all.maximum.max(us)
    bucket.counts(index) += 1
    bucket.maximum = bucket.maximum.max(us)
  }

  private[system] def report(prefix: String): Map[String,Long] = synchronized {
    def stats(key: String, sample: Sample) =
      val cumulative = sample.counts.scanLeft(0L)(_ + _).tail
      val total = cumulative.last
      def percentile(n: Int) = upper(cumulative.indexWhere(_ >= (total * n + 99) / 100))
      Map(key + "Count" -> total,key + "P50us" -> percentile(50),key + "P95us" -> percentile(95),
        key + "P99us" -> percentile(99),key + "MaxUs" -> sample.maximum)
    val now = epoch
    val window = Sample()
    for bucket <- recent if bucket.epoch > now - recent.length do
      window.maximum = window.maximum.max(bucket.maximum)
      for i <- upper.indices do window.counts(i) += bucket.counts(i)
    stats(prefix,all) ++ stats(prefix + "Recent",window)
  }
