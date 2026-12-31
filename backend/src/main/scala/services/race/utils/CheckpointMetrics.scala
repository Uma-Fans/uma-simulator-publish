package services.race.utils

import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.{AtomicLong,LongAdder}
import scala.jdk.CollectionConverters.*

/** Aggregate only. An active controller is removed when its stream releases the lease. */
private[race] final class CheckpointMetrics:
  private val latest = new ConcurrentHashMap[String,Long]()
  private val count = new LongAdder()
  private val longest = new AtomicLong()
  private val ticks = new LongAdder()
  private val applied = new LongAdder()
  private val failed = new LongAdder()

  private[race] def releaseFailed(error: Throwable): Unit =
    failed.increment()
    org.slf4j.LoggerFactory.getLogger(getClass).warn(s"Lease cleanup deferred to expiry (${error.getClass.getName})")

  private[race] def start(controller: String): Unit =
    latest.put(controller,System.nanoTime())
    ()

  private[race] def saved(controller: String, advanced: Int, inputs: Int): Unit =
    val now = System.nanoTime()
    latest.asScala.put(controller,now).foreach(prior => longest.accumulateAndGet(now - prior,math.max))
    count.increment()
    ticks.add(advanced)
    applied.add(inputs)

  private[race] def stop(controller: String): Unit =
    latest.remove(controller)
    ()

  private[race] def report: Map[String,Long] =
    val now = System.nanoTime()
    val age = latest.values().asScala.iterator.map(at => now - at).foldLeft(0L)(math.max)
    Map("leaseReleaseFailures" -> failed.sum(),"live" -> latest.size().toLong,"checkpoints" -> count.sum(),"checkpointTicks" -> ticks.sum(),
      "checkpointInputs" -> applied.sum(),"oldestCheckpointMs" -> age / 1000000L,
      "maxCheckpointIntervalMs" -> longest.get() / 1000000L)
