package services.race.utils

import services.race.objects.{AppliedInput,RaceInput,RaceLimits}
import services.system.api.RuleViolation

private[race] object RaceTrace:
  // Manual runs can stand still indefinitely. Settle unfinished entries as DNF at 6:40.
  private[race] val MaxTicks = RaceLimits.MaxTicks

  private[race] def valid(i: RaceInput): Boolean =
    RaceLimits.Sequence.contains(i.sequence) && RaceLimits.Axis.contains(i.pace) &&
      RaceLimits.Axis.contains(i.steering) && RaceLimits.Effort.contains(i.effort)

  private[race] def check(ok: Boolean): Unit =
    if !ok then throw RuleViolation.incompatible("the race trace and tick limit")

  private[race] def validate(from: Int, until: Int, last: Int, log: Vector[AppliedInput]): Int =
    check(from >= 0 && until >= from && until <= MaxTicks && log.size <= until - from)
    var priorTick = from - 1
    var priorSeq = last
    log.foreach { event =>
      check(event.tick > priorTick && event.tick < until && event.input.sequence > priorSeq && valid(event.input))
      if event.hardStop.contains(true) then check(event.input == RaceInput(event.input.sequence,0,0,0))
      priorTick = event.tick
      priorSeq = event.input.sequence
    }
    priorSeq
