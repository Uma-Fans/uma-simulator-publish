## Secondary channels are evaluated on the activity pose, before crossfade.
## Positive X rotates a hanging segment toward the back of the character.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const Outfit := preload("res://game/main/animation/outfits/outfit_motion.gd")
const Motion := Pose.Motion


static func sample(p: Pose, outfit: Outfit) -> void:
	var beat := TAU * p.progress
	var slow := p.clock * 2.35
	var sway := .045 * sin(slow)
	var pitch := .14
	var bank := .0
	var wave := .042
	var pin := .13
	var wind := .07
	var rear := .03
	var drag := .68
	var effort := p.effort
	var shock := p.impact
	match p.motion:
		Motion.JUMP, Motion.LEAP:
			_flight(p, effort, shock)
			wind = .26 + .66 * effort
			pitch = .16 + .61 * effort + .19 * sin(beat - 1.1) + .31 * shock
			sway = .14 * sin(beat) * p.lateral
			wave = .085 + .038 * effort
			pin = .12 + .55 * effort + .25 * shock
			rear = .12 + .32 * effort + .1 * shock
		Motion.SET:
			beat = slow
			pitch = .39 + .35 * effort
			wind = .13 + .6 * effort
			pin = -.09 + .56 * effort
			rear = .12
		Motion.SWIM:
			# The hips are already horizontal. Water carries the tip to the
			# surface and attenuates the six-beat kick along the tail.
			pitch = .32 + 1.17 * effort
			wind = lerpf(.07, .26 + .74 * smoothstep(0.0, 2.1, p.water_speed), p.immersion)
			pin = .38 + .52 * effort
			sway = .22 * sin(beat - 1.0)
			wave = .075
			drag = 1.03
			rear = .13 + .085 * effort
		Motion.CLIMB:
			beat += .28 * sin(slow)
			pitch = .08 + .1 * effort
			pin = .18 + .09 * effort
			bank = .11 * p.lateral
			wind = .13
			rear = .075
		Motion.BIKE:
			beat += .18 * sin(slow)
			pitch = 1.04 + .33 * effort
			pin = .21 + .5 * effort
			wind = .28 + .62 * effort
			sway = -.76 * p.lateral + .08 * sin(beat) + .41 * (1.0 - effort)
			rear = .68 + .11 * effort
		Motion.KICK:
			sway = .38 * sin(beat - .7) * effort
			bank = -.27 * effort * sin(beat - 1.3)
			pitch = .2 + .23 * effort
			wave = .05 + .11 * effort
			pin = .15 + .35 * effort
			wind = .10 + .32 * effort
			rear = .46 * effort
		Motion.SIT, Motion.EAT:
			beat = slow
			# Route the root around the open side of the chair. Distribute
			# the return toward gravity across the five successive links.
			bank = p.lateral * 1.56 * effort
			pitch = -.34 * effort
			pin = .08
			wind = .055
			wave = .029
			rear = .09 + .18 * effort
		Motion.READ:
			beat = slow
			pitch = .12 + .24 * effort
			pin = .075 + .08 * effort
			sway += .062 * sin(beat * .52)
		Motion.REST:
			beat = slow * .69
			pitch = lerpf(-.32, -1.94, effort)
			bank = p.lateral * lerpf(1.45, 1.27, effort)
			sway += p.lateral * .60 * effort
			pin = .41 + .28 * effort
			wind = .045
			wave = .023
			rear = lerpf(.28, .09, effort)
		_:
			beat = slow
	var world := Quaternion(Vector3.BACK, bank) * Quaternion.from_euler(Vector3(pitch, sway, .03 * sin(beat)))
	p.turns.Tail_Ctrl = p.turns.Hip.inverse() * world
	for i in 5:
		var name := "Sp_Hi_Tail0_B_%02d" % i
		if not p.rest.has(name):
			continue
		var delay := beat - i * drag
		var roll: float = -bank * [.04, .18, .33, .30, .12][i] if p.motion in [Motion.SIT, Motion.EAT, Motion.REST] else 0.0
		var ripple := wave * (.68 + .21 * i) * sin(2 * beat - drag * i - .6)
		var sag := -.009 * (i+1) if p.motion == Motion.BIKE else -.025 * wind
		p.turns[name] = Quaternion.from_euler(Vector3(sag + ripple, wave * sin(delay), roll + wave * .57 * sin(delay)))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		for i in 3:
			var bone := "Ear_0%d_%s" % [i+1, side]
			if not p.rest.has(bone):
				continue
			var tip := sin(2 * beat - .61 * i + .33 * s)
			var bounce := (.018 + .022 * wind) * (1 + .49 * i) * tip
			var swivel := .027 * sin(slow * 1.21 + s - i * .42)
			p.turns[bone] = Quaternion.from_euler(Vector3(-pin * (.82 if i == 0 else .19) + bounce + p.perk * (.16 - .04 * i),
					s * swivel, .027 * s + swivel * .5))
		if not p.turns.has("Toe_" + side):
			p.turns["Toe_" + side] = Quaternion(Vector3.LEFT, .025 + .014 * sin(beat + s))
	outfit.activity(beat, wind, rear, sway)


# Rest the gaze on the landing before the body takes the load. Only
# adjust joints above the waist, leaving foot pins and the launch intact.
static func _flight(p: Pose, drive: float, shock: float) -> void:
	var t := p.progress
	var settle := smoothstep(.60, .75, t) * (1.0 - smoothstep(.75, .83, t))
	var ease := 1.0 - drive
	var load := (.046 + .018 * drive) * settle * (1.0 - shock)
	if ease > .0:
		# Round off the reversal from backswing into the overhead reach.
		var coil := smoothstep(.02, .085, t) * (1.0 - smoothstep(.085, .155, t))
		var rise := smoothstep(.105, .158, t) * (1.0 - smoothstep(.158, .245, t))
		var trail := (.073 * rise - .087 * coil) * ease
		p.turns.Arm_L = Quaternion(Vector3.RIGHT, trail) * p.turns.Arm_L
		p.turns.Arm_R = Quaternion(Vector3.RIGHT, trail) * p.turns.Arm_R
		load += (.055 * rise - .075 * coil) * ease
	p.turns.Spine *= Quaternion(Vector3.RIGHT, load)
	p.turns.Neck = Quaternion(Vector3.LEFT, load * .75) * p.turns.Neck
	var land := smoothstep(.39, .70, t) * (1.0 - smoothstep(.78, .96, t))
	p.attend(.035 * p.lateral, -.28, land * p.mix)
	p.jaw += .13 * shock * p.mix
