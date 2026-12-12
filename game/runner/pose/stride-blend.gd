extends RefCounted

# Left support starts at phase zero on the controller clock. These offsets
# belong to the reference take windows, independent of rig size and pace.
const PHASE := {&"walk": -0.15, &"jog": 0.18, &"run": 0.18, &"sprint": 0.93}
const LENGTH_SHARE := 0.80

var run_length := 0.0
var sprint_length := 0.0
var base_speed := 0.0
var sprint_mix := 0.0
var effort := 0.0


func configure(speed: float, period: float, fast_speed: float, fast_period: float) -> void:
	base_speed = speed
	run_length = speed * period
	sprint_length = fast_speed * fast_period


# Spend the extra speed on reach first, up to the available sprint stride.
# Distance / length supplies the remaining cadence, even during a race.
func advance(speed: float, cap: float, delta: float) -> float:
	var gain := maxf(0.0, speed - base_speed)
	var available := sprint_length - run_length
	var extra := minf(maxf(available, 0.0), LENGTH_SHARE * gain * run_length / base_speed)
	sprint_mix = extra / available if available > 0.001 else 0.0
	effort = smoothstep(base_speed, maxf(cap, base_speed + 0.1), speed)
	return speed * delta / (run_length + extra)
