package services.race.objects

import services.system.objects.Wire

/** Inclusive limits shared by the control decoder, stored trace and Godot exporter. */
object RaceLimits:
  val TickRate = 15
  val MaxTicks = 400 * TickRate
  val MaxRunners = 9
  val Sequence = Wire.Bounds(0, Int.MaxValue - 1)
  val Axis = Wire.Bounds(-1, 1)
  val Effort = Wire.Bounds(0, 1)
  val Controls = Map("sequence" -> Sequence, "pace" -> Axis, "steering" -> Axis, "effort" -> Effort)
