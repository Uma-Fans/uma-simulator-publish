## Per-outfit garment, reach, and contact calibration.
extends RefCounted

# Additional front lift, side opening and hand clearance (radians).
# Fitted against the roster's skinned surfaces. Unknown outfits use the
# general solution, which follows the live bones without requiring a slug.
const FIT := {
	"agnes-digital": Vector3(0, 0, .31),
	"air-groove": Vector3(.09, .06, .08),
	"daiwa-scarlet": Vector3(.08, .30, .39),
	"fenomeno": Vector3(0, .20, .14),
	"gold-ship": Vector3(.30, .32, .28),
	"grass-wonder": Vector3(.095, .47, .37),
	"hishi-akebono": Vector3(0, 0, .21),
	"hishi-amazon": Vector3(.22, .37, .32),
	"maruzensky": Vector3(.16, .12, .135),
	"matikane-tanhauser": Vector3(.22, .17, .38),
	"mayano-top-gun-halloween": Vector3(.045, -.05, .12),
	"meisho-doto": Vector3(.09, .06, .08),
	"meisho-doto-halloween": Vector3(.1, .1, .08),
	"mejiro-mcqueen": Vector3(.22, .17, .405),
	"oguri-cap": Vector3(.16, .12, .135),
	"rigantona": Vector3(.16, .12, .135),
	"satono-diamond": Vector3(.09, .06, .125),
	"seiun-sky": Vector3(.045, -.05, .12),
	"silence-suzuka": Vector3(-.035, .11, .17),
	"still-in-love": Vector3(.045, -.05, .12),
	"super-creek": Vector3(.30, .32, .20),
	"super-creek-mummy": Vector3(.14, .27, .40),
	"symboli-rudolf": Vector3(.16, .12, .135),
	"taiki-shuttle": Vector3(.45, .47, .33),
	"tm-opera-o": Vector3(0, 0, .10),
	"tokai-teio": Vector3(.025, .035, .04),
	"twin-turbo": Vector3(0, -.09, .365),
}

# Height above the standard palm anchor and setback for longer cuffs.
const TABLE_REST := {
	"happy-meek": Vector2(.002, 0),
	"satono-diamond": Vector2(.017, .022),
	"seiun-sky": Vector2(0, .025),
	"twin-turbo": Vector2(0, .042),
	"tamamo-cross": Vector2(0, .024),
}

# Extra clearance when hanging at the side. Walking sleeve trim is
# measured at the forward extreme and would hold a resting arm out.
const CUFF_REST := {
	"admire-vega": Vector4(0.208, 0.208, 0.195, 0.71),
	"agnes-digital": Vector4(0.408, 0.408, 0.28, 0.78),
	"air-groove": Vector4(0.309, 0.293, 0.135, 0.55),
	"daiwa-scarlet": Vector4(0.5, 0.44, 0.02, 0.423),
	"darley-arabian": Vector4(0.15, 0.15, 0.09, 0.49),
	"fenomeno": Vector4(0.335, 0.27, 0.13, 0.63),
	"fuji-kiseki": Vector4(0.184, 0.184, 0.09, 0.49),
	"gold-ship": Vector4(0.281, 0.281, 0.35, 0.91),
	"grass-wonder": Vector4(0.405, 0.325, 0.35, 0.91),
	"hishi-akebono": Vector4(0.269, 0.409, 0.28, 0.78),
	"hishi-amazon": Vector4(0.249, 0.389, 0.195, 0.71),
	"maruzensky": Vector4(0.355, 0.33, -0.04, 0.296),
	"matikane-tanhauser": Vector4(0.691, 0.508, 0.29, 0.671),
	"mayano-top-gun-halloween": Vector4(0.323, 0.323, 0.195, 0.71),
	"meisho-doto": Vector4(0.208, 0.208, 0.195, 0.71),
	"meisho-doto-halloween": Vector4(0.212, 0.352, 0.195, 0.71),
	"mejiro-mcqueen": Vector4(0.275, 0.275, 0.38, 1.065),
	"narita-brian": Vector4(0.326, 0.219, -0.178, 0.282),
	"rigantona": Vector4(0.208, 0.208, 0.01, 0.435),
	"satono-diamond": Vector4(0.225, 0.225, 0.35, 0.91),
	"seiun-sky": Vector4(0.433, 0.353, 0.01, 0.435),
	"silence-suzuka": Vector4(0.283, 0.283, 0.13, 0.63),
	"special-week": Vector4(0.37, 0.376, 0.09, 0.392),
	"speed-symboli": Vector4(0.326, 0.292, -0.04, 0.296),
	"super-creek": Vector4(0.282, 0.282, 0.28, 0.78),
	"super-creek-mummy": Vector4(0.47, 0.518, 0.065, 0.445),
	"taiki-shuttle": Vector4(0.355, 0.4, 0.02, 0.423),
	"tamamo-cross": Vector4(0.61, 0.03, 0.02, 0.414),
	"tm-opera-o": Vector4(0.245, 0.245, 0.28, 0.78),
	"twin-turbo": Vector4(0.563, 0.266, -0.12, 0.35),
	"vodka": Vector4(0.335, 0.175, 0.09, 0.49),
}
# Let the fingers fall beside the flounce as the shoulder drops.
# Trim the wrist separately so the elbow stays clear of the hair.
const PALM_REST := {
	"air-groove": 0.084,
	"daiwa-scarlet": 0.137,
	"fenomeno": 0.12,
	"grass-wonder": 0.216,
	"hishi-akebono": 0.135,
	"maruzensky": 0.109,
	"special-week": 0.124,
	"taiki-shuttle": 0.101,
}
const SIDE_REST := {
	"admire-vega": 0.11,
	"air-groove": 0.11,
	"daiwa-scarlet": 0.28,
	"gold-ship": 0.11,
	"hishi-amazon": 0.2,
	"maruzensky": 0.28,
	"meisho-doto-halloween": 0.2,
	"narita-top-road": 0.11,
	"super-creek": 0.2,
	"super-creek-mummy": 0.129,
	"taiki-shuttle": 0.39,
	"twin-turbo": 0.202,
}

# Additional space in metres for a half turn beside the pool ladder.
# Fit the whole turn envelope, including loose hair crossing the bent rail.
const RAIL_SPACE := {
	"admire-vega": .12, "daiwa-scarlet": .34, "hishi-amazon": .32,
	"maruzensky": .49, "matikane-tanhauser": .36, "rigantona": .47,
	"satono-diamond": .19, "super-creek-mummy": .20, "tamamo-cross": .30,
	"tm-opera-o": .17, "twin-turbo": .075,
}

# Longer back panels need clearance even at walking speed.
const BACK_LIFT := {"fenomeno": .055, "gold-ship": .06, "satono-diamond": .12, "rigantona": .14}
# At high knee drive, adjust panel pitch and opening (rad), then allow
# for a stiffer waistband with slight thigh pitch relief (rad) and inset (m).
const KNEE_FIT := {
	"daiwa-scarlet": Vector4(0, .19, 0, 0),
	"grass-wonder": Vector4(.17, .34, .105, 0),
	"hishi-amazon": Vector4(0, .14, 0, 0),
	"mayano-top-gun-halloween": Vector4(-.25, .25, .035, 0),
	"mejiro-mcqueen": Vector4(0, -.12, 0, 0),
	"super-creek-mummy": Vector4(0, .14, .105, .02),
	"taiki-shuttle": Vector4(.22, .25, .035, 0),
}
const CUFF_FIT := {
	"agnes-digital": Vector2(.16, -.07),
	"daiwa-scarlet": Vector2(.08, 0),
	"grass-wonder": Vector2(.23, -.13),
	"matikane-tanhauser": Vector2(.22, -.14),
}
# Wide cuffs and full hems meet lower on the body during the walk cycle.
const WALK_ROOM := {"satono-diamond": .082, "grass-wonder": .24, "matikane-tanhauser": .345, "mejiro-mcqueen": .21, "twin-turbo": .28}

# Measured high-flexion allowances in radians for stiff panels and
# asymmetric trim. Pitch, yaw, lateral opening and gathered fraction.
const HIGH_STEP := {
	"daiwa-scarlet": Vector4(0, .06, -.06, 0),
	"grass-wonder": Vector4(-.06, 0, 0, 0),
	"hishi-akebono": Vector4(0, -.1, 0, .045),
	"matikane-tanhauser": Vector4(-.166, -.154, .09, .092),
	"mayano-top-gun-halloween": Vector4(-.12, .12, 0, 0),
	"meisho-doto": Vector4(0, 0, 0, .12),
	"meisho-doto-halloween": Vector4(0, 0, 0, .16),
	"satono-diamond": Vector4(0, 0, 0, .24),
	"special-week": Vector4(0, 0, .24, 0),
	"taiki-shuttle": Vector4(0, 0, .30, 0),
	"tm-opera-o": Vector4(0, -.12, .18, 0),
}
const SADDLE := {
	"grass-wonder": Vector4(0, 0, -.12, 0),
	"matikane-tanhauser": Vector4(0, 0, .24, 0),
	"rigantona": Vector4(0, -.06, 0, 0),
	"satono-diamond": Vector4(0, 0, -.06, 0),
	"super-creek": Vector4(0, 0, -.06, 0),
}
# The fixed trainer has a different saddle, boarding arc and crank phase.
const TRAINER := {
	"grass-wonder": Vector4(.16, 0, -.197, .228),
	"matikane-tanhauser": Vector4(-.115, 0, .032, 0),
	"meisho-doto-halloween": Vector4(-.018, 0, 0, 0),
	"super-creek": Vector4(.013, 0, 0, 0),
	"super-creek-mummy": Vector4(0, 0, -.109, 0),
}
const BOUND := {
	"maruzensky": Vector4(.07, 0, 0, 0),
	"super-creek": Vector4(.026, -.12, 0, 0),
}

# Extra gathering under sustained airflow and clearance for a folded
# trailing heel. Same units as HIGH_STEP. The continuous bend below
# distributes the correction between the stride and the airborne fit.
const WIND := {
	"daiwa-scarlet": Vector4(0, 0, 0, .12),
	"fenomeno": Vector4(0, 0, .08, .10),
	"grass-wonder": Vector4(0, 0, .06, .23),
	"hishi-akebono": Vector4(-.06, 0, 0, 0),
	"matikane-tanhauser": Vector4(0, -.04, .10, .09),
	"mayano-top-gun-halloween": Vector4(0, 0, -.06, 0),
	"mejiro-mcqueen": Vector4(0, 0, -.06, 0),
	"meisho-doto": Vector4(-.04, 0, .12, 0),
	"meisho-doto-halloween": Vector4(0, 0, .12, .12),
	"rigantona": Vector4(-.05, -.12, .08, .15),
	"satono-diamond": Vector4(-.12, 0, 0, 0),
	"silence-suzuka": Vector4(0, 0, .06, 0),
	"special-week": Vector4(0, .08, 0, 0),
	"super-creek": Vector4(0, 0, .06, 0),
	"super-creek-mummy": Vector4(0, .12, 0, .12),
}
# Inside cuff and outside knee share the narrowest part of the hem
# when a bank reverses at race pace. Same channels as WIND.
const TURN := {
	"hishi-akebono": Vector4(0, 0, 0, .06),
	"matikane-tanhauser": Vector4(0, .06, 0, 0),
	"mayano-top-gun-halloween": Vector4(0, .06, 0, 0),
	"meisho-doto": Vector4(-.065, .157, 0, 0),
	"meisho-doto-halloween": Vector4(0, 0, 0, .12),
	"mejiro-mcqueen": Vector4(0, -.04, 0, 0),
	"satono-diamond": Vector4(-.06, 0, 0, 0),
	"super-creek-mummy": Vector4(0, 0, .06, 0),
	"symboli-rudolf": Vector4(-.05, 0, 0, 0),
	"tokai-teio": Vector4(0, 0, .06, 0),
}
const AIRBORNE := {
	"matikane-tanhauser": Vector4(.07, .07, .22, .23),
	"mayano-top-gun-halloween": Vector4(0, 0, -.06, 0),
	"super-creek": Vector4(0, 0, .06, 0),
	"super-creek-mummy": Vector4(0, .205, 0, 0),
}

# Palm height relative to the pelvis, in units of rig size. Seated
# drape and dining use different front folds under the hand.
const LAP := {
	"admire-vega": Vector2(.133, .130),
	"agnes-digital": Vector2(.206, .194),
	"air-groove": Vector2(.148, .145),
	"daiwa-scarlet": Vector2(.207, .189),
	"fenomeno": Vector2(.151, .142),
	"gold-ship": Vector2(.162, .150),
	"grass-wonder": Vector2(.179, .161),
	"hishi-akebono": Vector2(.206, .142),
	"hishi-amazon": Vector2(.143, .139),
	"maruzensky": Vector2(.123, .117),
	"matikane-tanhauser": Vector2(.157, .168),
	"mayano-top-gun-halloween": Vector2(.145, .149),
	"meisho-doto": Vector2(.146, .140),
	"meisho-doto-halloween": Vector2(.179, .165),
	"mejiro-mcqueen": Vector2(.175, .155),
	"narita-top-road": Vector2(.205, .202),
	"oguri-cap": Vector2(.158, .151),
	"rigantona": Vector2(.132, .126),
	"satono-diamond": Vector2(.142, .143),
	"seiun-sky": Vector2(.180, .175),
	"silence-suzuka": Vector2(.179, .173),
	"special-week": Vector2(.146, .144),
	"speed-symboli": Vector2(.146, .141),
	"still-in-love": Vector2(.198, .177),
	"super-creek": Vector2(.177, .172),
	"super-creek-mummy": Vector2(.160, .128),
	"symboli-rudolf": Vector2(.155, .147),
	"taiki-shuttle": Vector2(.192, .143),
	"tm-opera-o": Vector2(.138, .140),
	"tokai-teio": Vector2(.141, .141),
	"twin-turbo": Vector2(.179, .167),
}
