package services.race.utils

import services.race.objects.{RaceInput, RaceState}

/** Per-connection input coalescing. Keep at most one original pedal press
  * ahead of the latest release. Only consumed inputs enter the replay log.
  */
private[race] final case class TickInputs(latest: Option[RaceInput] = None, tap: Option[RaceInput] = None):
  private def aligned(a: RaceInput, b: RaceInput): Boolean =
    // On a bend even a fixed mouse bearing changes the track-relative axes.
    // Allow one degree of drift, independent of the vector magnitude.
    val dot = a.pace * b.pace + a.steering * b.steering
    val cross = a.pace * b.steering - a.steering * b.pace
    dot > 0 && math.abs(cross) <= dot * math.tan(math.Pi / 180)

  // Leave ample room for P3 float round-off after rotating a unit vector.
  // A v6 brake cancels a queued push. Only a release to neutral can latch
  // a short pedal press. Never turn a zero direction into a new command.
  private def easing(x: Double, y: Double): Boolean =
    val r2 = x*x + y*y
    r2 > 1e-12 && r2 < .81

  private[race] def offer(input: RaceInput, campus: Boolean, formation: Boolean = false): TickInputs =
    if latest.exists(_.sequence >= input.sequence) then this
    else
      val press = if campus && input.effort == 0 && !(formation && easing(input.pace,input.steering)) then
        tap.orElse(latest.filter(i => i.effort > 0 || (formation && easing(i.pace,i.steering)))).filter(aligned(_,input))
      else None
      TickInputs(Some(input),press)

  private[race] def consume(state: RaceState): (TickInputs,Option[RaceInput]) =
    // A held key's refresh followed by release must not buy an extra tick.
    val held = if tap.exists(_.effort == 0) then
      state.control.effort == 0 && easing(state.control.pace,state.control.steering)
    else state.control.effort > 0 && (state.control.pace != 0 || state.control.steering != 0)
    if !held && tap.exists(_.sequence > state.accepted) then (TickInputs(latest),tap)
    else (TickInputs(),latest.filter(_.sequence > state.accepted))
