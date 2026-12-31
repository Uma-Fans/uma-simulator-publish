package services.system.utils

import cats.effect.IO
import java.util.concurrent.atomic.LongAdder
import scala.concurrent.duration.*

/** A round limits scheduling. Each admitted batch has its own transaction and drain ticket. */
private[system] final class Cleanup(label: String):
  private val size = 500
  private val rows = LongAdder()
  private val full = LongAdder()
  private val failures = LongAdder()
  private val timing = Latency()

  private[system] def metrics: Map[String,Long] =
    timing.report(label) ++ Map(label + "Rows" -> rows.sum(),label + "Full" -> full.sum(),
      label + "Failures" -> failures.sum())

  private[system] def run(drain: Drain)(batch: Int => IO[Int]): IO[Int] =
    IO.monotonic.flatMap { start =>
      def step(total: Int, left: Int): IO[Int] =
        val work = IO.defer(batch(size)).attempt.timed.flatMap { (elapsed,result) =>
          IO(timing.record(elapsed.toNanos)) *> IO.fromEither(result)
        }.onError { case _ => IO(failures.increment()) }
        drain.maintenance(work).flatMap {
          case None => IO.pure(total)
          case Some(count) =>
            rows.add(count)
            if count == size then full.increment()
            val done = total + count
            if count < size || left == 1 then IO.pure(done)
            else IO.cede *> IO.monotonic.flatMap { now =>
              if now - start >= 1.second then IO.pure(done) else step(done,left-1)
            }
        }
      step(0,10)
    }
