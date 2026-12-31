## Per-outfit root clearance for reaching, turning and jumping.
## Each entry uses the rest-parent rotation (rad) and optional offset (mm).
extends RefCounted

# A high reach next to the head while the jacket is hanging still.
const RAISE := {
	"calstone-light-o": {
		&"Sp_He_Hair4_L_00": [Vector3(.003, -.006, .028)],
	},
	"daiwa-scarlet": {
		&"Sp_He_Hair0_L_00": [Vector3(.023, .01, -.021)],
		&"Sp_He_Hair0_R_00": [Vector3(.023, -.01, .021)],
		&"Sp_He_Hair4_L_00": [Vector3(.06, .006, .042)],
		&"Sp_He_Hair4_R_00": [Vector3(.06, -.006, -.042)],
	},
	"fuji-kiseki": {
		&"Sp_Wa_Jacket0_FL_00": [Vector3(-.033, -.011, .051), Vector3(.1, .2, .2)],
		&"Sp_Wa_Jacket0_FR_00": [Vector3(-.033, .011, -.051), Vector3(-.1, .2, .2)],
	},
	"hishi-akebono": {
		&"Sp_He_Hair3_L_00": [Vector3(.037, .001, .025)],
		&"Sp_He_Hair3_R_00": [Vector3(.037, -.001, -.025)],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_FL_00": [Vector3(-.142, -.034, -.16), Vector3(-.9, .1, 1.1)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(.17, .3, .219), Vector3(1.5, .5, -2.3)],
		&"Sp_He_Hair2_R_00": [Vector3(.031, .006, .02), Vector3(0, 0, -.1)],
	},
	"maruzensky": {
		&"Sp_He_Hair4_L_00": [Vector3(.123, .035, .105), Vector3(0, 0, -.2)],
		&"Sp_He_Hair4_R_00": [Vector3(.075, -.024, -.054), Vector3(0, 0, -.1)],
	},
	"matikane-tanhauser": {
		&"Sp_He_Hair0_C_00": [Vector3(.018, -.037, .006), Vector3(0, 0, -.1)],
		&"Sp_He_Hair2_L_00": [Vector3(.31, -.243, -.228), Vector3(1.2, -2, -4.2)],
		&"Sp_He_Hair2_R_00": [Vector3(.471, .2, .223), Vector3(-1.6, -2.1, -4.9)],
		&"Sp_He_Hair4_C_00": [Vector3(-.031, 0, 0), Vector3(0, 0, .1)],
	},
	"meisho-doto-halloween": {
		&"Sp_He_Hair1_L_00": [Vector3(.094, .009, -.03), Vector3(-.1, 0, -.1)],
		&"Sp_He_Hair1_R_00": [Vector3(.122, -.005, .08), Vector3(.2, -.1, -.2)],
	},
	"mejiro-mcqueen": {
		&"Sp_He_Hair2_L_00": [Vector3(-.005, -.005, -.064)],
	},
	"narita-brian": {
		&"Sp_He_Hair2_L_00": [Vector3(-.051, -.001, -.054)],
		&"Sp_He_Hair2_R_00": [Vector3(-.051, .001, .054)],
	},
	"rigantona": {
		&"Sp_He_Hair4_C_00": [Vector3(.076, 0, 0)],
	},
	"silence-suzuka": {
		&"Sp_He_Hair2_L_00": [Vector3(-.014, -.002, -.018)],
		&"Sp_He_Hair4_L_00": [Vector3(.055, .015, -.08)],
		&"Sp_He_Hair4_R_00": [Vector3(.055, -.015, .08)],
	},
	"still-in-love": {
		&"Sp_He_Hair4_L_00": [Vector3(.023, .042, .101)],
		&"Sp_He_Hair4_R_00": [Vector3(-.01, -.015, -.074)],
	},
	"tamamo-cross": {
		&"Sp_He_Hair4_L_00": [Vector3(.091, .037, .205), Vector3(.1, .1, 0)],
		&"Sp_He_Hair4_R_00": [Vector3(.042, -.015, -.139), Vector3(-.1, .1, 0)],
		&"Sp_Si_Jacket0_FL_00": [Vector3(-.018, 0, .006), Vector3(0, .1, .2)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(-.018, 0, -.006), Vector3(0, .1, .2)],
	},
	"twin-turbo": {
		&"Sp_He_Hair0_C_00": [Vector3(-.048, 0, -.059), Vector3(0, .1, 0)],
		&"Sp_He_Hair2_L_00": [Vector3(.022, -.036, -.13), Vector3(0, -.1, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(.027, .026, .181), Vector3(-.8, -.2, .1)],
		&"Sp_He_Hair4_L_00": [Vector3(.08, .002, .035), Vector3(0, 0, -.1)],
		&"Sp_He_Hair4_R_00": [Vector3(.016, -.002, -.005)],
	},
}

# Room for the last elbow drop and a side glance at rest.
const RELAX := {
	"fenomeno": {
		&"Sp_Hi_Jacket0_R_00": [Vector3(0, 0, .022), Vector3(2.4, 0, 0)],
	},
	"maruzensky": {
		&"Sp_He_Hair4_L_00": [Vector3(.004, .007, .005)],
		&"Sp_He_Hair4_R_00": [Vector3(.004, -.007, -.005)],
	},
	"narita-brian": {
		&"Sp_He_Hair2_L_00": [Vector3(-.029, -.004, -.007)],
		&"Sp_He_Hair2_R_00": [Vector3(-.029, .004, .007)],
	},
	"silence-suzuka": {
		&"Sp_He_Hair2_L_00": [Vector3(-.004, .001, -.005), Vector3(0, 0, -.1)],
		&"Sp_He_Hair2_R_00": [Vector3(-.004, -.001, .005), Vector3(0, 0, -.1)],
		&"Sp_He_Hair2_R_02": [Vector3(-.035, -.007, .039)],
	},
	"tamamo-cross": {
		&"Sp_He_Hair4_L_00": [Vector3(.016, .004, .018)],
		&"Sp_He_Hair4_R_00": [Vector3(.016, -.004, -.018)],
		&"Sp_Si_Jacket0_L_00": [Vector3(.013, .003, -.008), Vector3(0, 0, -.26)],
		&"Sp_Si_Jacket0_R_00": [Vector3(.013, -.003, .008), Vector3(0, 0, -.26)],
	},
	"vodka": {
		&"Sp_Si_Jacket0_L_00": [Vector3(.002, .002, -.001), Vector3(0, .1, -.2)],
		&"Sp_Si_Jacket0_R_00": [Vector3(.002, -.002, .001), Vector3(0, .1, -.2)],
	},
}

# Locks and lapels during a reach or a look across the shoulder.
const TURN := {
	"calstone-light-o": {
		&"Sp_He_Hair2_L_00": [Vector3(.093, -.186, -.261), Vector3(-.3, 0, -.2)],
		&"Sp_He_Hair2_R_00": [Vector3(.093, .186, .261), Vector3(.3, 0, -.2)],
	},
	"daiwa-scarlet": {
		&"Sp_He_Hair4_L_00": [Vector3(.007, 0, .011)],
		&"Sp_He_Hair4_R_00": [Vector3(.007, 0, -.011)],
	},
	"fenomeno": {
		&"Sp_He_Hair2_L_00": [Vector3(-.011, -.017, -.035), Vector3(0, .1, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(-.011, .017, .035), Vector3(0, .1, 0)],
	},
	"grass-wonder": {
		&"Sp_He_Hair2_L_00": [Vector3(.068, -.199, -.272), Vector3(-.2, -.2, -.1)],
		&"Sp_He_Hair2_R_00": [Vector3(.068, .199, .272), Vector3(.2, -.2, -.1)],
		&"Sp_He_Hair4_L_00": [Vector3(.006, .004, .006)],
		&"Sp_He_Hair4_R_00": [Vector3(.006, -.004, -.006)],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_FL_00": [Vector3(-.36, -.171, -.395), Vector3(-4.0, -.7, 2.3)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.074, .415, .229), Vector3(2.3, .2, .1)],
		&"Sp_Ch_Ribbon1_FL_00": [Vector3(.09, -.003, -.038), Vector3(-.1, -.1, -.4)],
	},
	"maruzensky": {
		&"Sp_He_Hair4_L_00": [Vector3(.039, 0, .028), Vector3(0, 0, -.1)],
		&"Sp_He_Hair4_R_00": [Vector3(.039, 0, -.028), Vector3(0, 0, -.1)],
	},
	"matikane-tanhauser": {
		&"Sp_Ch_Ribbon0_F_00": [Vector3(.202, 0, 0), Vector3(0, -.2, -.2)],
		&"Sp_He_Hair0_C_00": [Vector3(.018, -.037, .006), Vector3(0, 0, -.1)],
		&"Sp_He_Hair2_L_00": [Vector3(.143, -.184, .02), Vector3(0, 0, -.4)],
		&"Sp_He_Hair2_L_01": [Vector3(-.17, -.26, -.43)],
		&"Sp_He_Hair2_R_00": [Vector3(.143, .184, -.02), Vector3(0, 0, -.4)],
		&"Sp_He_Hair2_R_01": [Vector3(-.17, .26, .43)],
		&"Sp_He_Hair4_C_00": [Vector3(-.031, 0, 0), Vector3(0, 0, .1)],
	},
	"mayano-top-gun-halloween": {
		&"Sp_He_Hair2_L_00": [Vector3(.025, -.111, -.126), Vector3(-.1, 0, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(.025, .111, .126), Vector3(.1, 0, 0)],
	},
	"mejiro-mcqueen": {
		&"Sp_He_Hair2_L_00": [Vector3(.27, .504, .252), Vector3(-.1, .3, -.6)],
		&"Sp_He_Hair2_R_00": [Vector3(.27, -.504, -.252), Vector3(.1, .3, -.6)],
	},
	"narita-brian": {
		&"Sp_He_Hair2_L_00": [Vector3(.041, .513, .033), Vector3(0, .3, -.5)],
		&"Sp_He_Hair2_R_00": [Vector3(.056, -.515, -.036), Vector3(0, .3, -.5)],
	},
	"rigantona": {
		&"Sp_He_Hair4_C_00": [Vector3(.137, 0, 0)],
	},
	"silence-suzuka": {
		&"Sp_He_Hair2_L_00": [Vector3(.014, -.407, -.2), Vector3(1.7, -.8, -.1)],
		&"Sp_He_Hair2_R_00": [Vector3(.014, .407, .2), Vector3(-1.7, -.8, -.1)],
		&"Sp_He_Hair4_L_00": [Vector3(.013, 0, .025)],
		&"Sp_He_Hair4_R_00": [Vector3(.013, 0, -.025)],
	},
	"still-in-love": {
		&"Sp_He_Hair4_L_00": [Vector3(.065, .025, -.001)],
		&"Sp_He_Hair4_R_00": [Vector3(.065, -.025, .001)],
	},
	"tamamo-cross": {
		&"Sp_He_Hair4_L_00": [Vector3(.033, .01, .056)],
		&"Sp_He_Hair4_R_00": [Vector3(.033, -.01, -.056)],
		&"Sp_Si_Jacket0_FL_00": [Vector3(-.058, 0, .015), Vector3(0, 0, .2)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(-.076, 0, -.015), Vector3(0, 0, .2)],
	},
	"tm-opera-o": {
		&"Sp_Ch_Ribbon1_R_00": [Vector3.ZERO, Vector3(1, 0, 0)],
	},
	"tokai-teio": {
		&"Sp_So_Mantle0_R_00": [Vector3(-.14, 0, 0)],
		&"Sp_So_Mantle0_FR_00": [Vector3(-.19, -.31, -.244), Vector3(1.8, 1.6, -3.9)],
	},
	"twin-turbo": {
		&"Sp_He_Hair2_L_00": [Vector3(.092, -.196, -.128), Vector3(2.3, -1.4, 1.4)],
		&"Sp_He_Hair2_R_00": [Vector3(.092, .196, .128), Vector3(-2.3, -1.4, 1.4)],
	},
}

# Crouch, arm sweep and shock absorption on a two-foot jump.
const JUMP := {
	"fuji-kiseki": {
		&"Sp_Wa_Jacket0_FL_00": [Vector3(-.003, 0, .006)],
		&"Sp_Wa_Jacket0_FR_00": [Vector3(-.003, 0, -.006)],
	},
	"hishi-akebono": {
		&"Sp_He_Hair3_L_00": [Vector3(.083, .022, -.012), Vector3(-.1, 0, 0)],
		&"Sp_He_Hair3_R_00": [Vector3(.083, -.022, .012), Vector3(.1, 0, 0)],
	},
	"tamamo-cross": {
		&"Sp_Si_Jacket0_L_00": [Vector3(-.006, .003, -.052), Vector3(-1, -2.2, .1)],
		&"Sp_Si_Jacket0_R_00": [Vector3(-.006, -.003, .052), Vector3(1, -2.2, .1)],
	},
}

# At the apex, the temple pieces and the chest bow clear the raised sleeves.
const OVERHEAD := {
	"calstone-light-o": {
		&"Sp_He_Hair2_L_00": [Vector3(.004, -.007, -.031)],
		&"Sp_He_Hair2_R_00": [Vector3(.004, .007, .031)],
	},
	"daiwa-scarlet": {
		&"Sp_He_Hair0_L_00": [Vector3(.016, 0, -.084), Vector3(-.1, 0, 0)],
		&"Sp_He_Hair0_R_00": [Vector3(.016, 0, .084), Vector3(.1, 0, 0)],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.123, -.299, -.236), Vector3(.6, 2.1, -3.9)],
		&"Sp_He_Hair2_L_00": [Vector3(.008, .004, -.02)],
		&"Sp_He_Hair2_R_00": [Vector3(.008, -.004, .02)],
	},
	"matikane-tanhauser": {
		&"Sp_He_Hair2_L_00": [Vector3(.765, -.07, -.156), Vector3(-.2, .1, -.3)],
		&"Sp_He_Hair2_R_00": [Vector3(.765, .07, .156), Vector3(.2, .1, -.3)],
	},
	"meisho-doto-halloween": {
		&"Sp_He_Hair1_L_00": [Vector3(.14, .027, -.082), Vector3(-.2, .1, -.4)],
		&"Sp_He_Hair1_R_00": [Vector3(.14, -.027, .082), Vector3(.2, .1, -.4)],
	},
	"narita-top-road": {
		&"Sp_He_Hair2_L_00": [Vector3(.006, -.003, -.012)],
		&"Sp_He_Hair2_R_00": [Vector3(.006, .003, .012)],
	},
	"twin-turbo": {
		&"Sp_He_Hair2_L_00": [Vector3(.303, .046, -.13), Vector3(-.5, .1, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(.303, -.046, .13), Vector3(.5, .1, 0)],
	},
}

# The forward elbow passes beside the temple in a running bound.
const LEAP := {
	"calstone-light-o": {
		&"Sp_He_Hair2_L_00": [Vector3(-.038, .035, .035), Vector3(0, .1, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(-.038, -.035, -.035), Vector3(0, .1, 0)],
	},
	"fenomeno": {
		&"Sp_He_Hair2_L_00": [Vector3(-.024, .022, .075), Vector3(0, .1, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(-.024, -.022, -.075), Vector3(0, .1, 0)],
	},
	"happy-meek": {
		&"Sp_He_Hair2_L_00": [Vector3(.001, .001, .005)],
		&"Sp_He_Hair2_R_00": [Vector3(.001, -.001, -.005)],
	},
	"hishi-amazon": {
		&"Sp_He_Hair2_L_00": [Vector3(-.025, 0, -.05), Vector3(-.1, 0, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(-.025, 0, .05), Vector3(.1, 0, 0)],
	},
	"maruzensky": {
		&"Sp_He_Hair2_L_00": [Vector3(-.029, -.017, -.031)],
		&"Sp_He_Hair2_R_00": [Vector3(-.029, .017, .031)],
	},
	"mayano-top-gun-halloween": {
		&"Sp_He_Hair2_L_00": [Vector3(-.016, .045, .034), Vector3(0, .1, -.1)],
		&"Sp_He_Hair2_R_00": [Vector3(-.016, -.045, -.034), Vector3(0, .1, -.1)],
	},
}

# The recovering hand passes the loose panels during the first
# stride back on the ground. The clearance follows the landing,
# independently of the airborne hair and gait wind weights.
const LAND := {
	"grass-wonder": {&"Sp_Ch_Ribbon1_L_00": [Vector3(0, 0, -.123)]},
	"matikane-tanhauser": {&"Sp_Ch_Mantle0_BL_00": [Vector3(0, .021, 0)]},
	"seiun-sky": {&"Sp_Ch_Ribbon0_L_00": [Vector3(.104, 0, 0)]},
	"special-week": {&"Sp_Ch_Jacket0_FR_00": [Vector3(0, -.047, 0)]},
	"tm-opera-o": {&"Sp_Ch_Ribbon1_L_00": [Vector3(.245, 0, 0)]},
}

# The right thigh closes against the jacket as the left arm balances the kick.
const KICK := {
	"calstone-light-o": {
		&"Sp_He_Hair4_R_00": [Vector3(.062, -.042, .066), Vector3(.1, 0, -.1)],
	},
	"darley-arabian": {
		&"Sp_Hi_Ribbon0_R_00": [Vector3(.052, -.126, -.124), Vector3(-1, .4, -.7)],
	},
	"fenomeno": {
		&"Sp_Hi_Jacket0_FR_00": [Vector3(-.155, .072, -.012), Vector3(.1, 1.9, .6)],
	},
	"fuji-kiseki": {
		&"Sp_Wa_Jacket0_FRR_00": [Vector3(-.013, 0, -.079), Vector3(-.2, .6, .2)],
		&"Sp_Wa_Jacket0_FR_00": [Vector3(-.013, 0, -.079), Vector3(-.2, .6, .2)],
		&"Sp_Wa_Jacket0_R_00": [Vector3(-.013, 0, -.079), Vector3(-.2, .6, .2)],
	},
	"hishi-amazon": {
		&"Sp_He_Hair4_R_00": [Vector3(.165, -.085, 0), Vector3(0, .1, -.1)],
	},
	"matikane-tanhauser": {
		&"Sp_He_Hair2_L_00": [Vector3(-.028, -.014, -.041), Vector3(-.1, .1, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(.079, .052, .146), Vector3(.1, 0, -.2)],
		&"Sp_He_Hair4_R_00": [Vector3(.001, -.002, .013)],
	},
	"still-in-love": {
		&"Sp_He_Hair4_R_00": [Vector3(.017, -.013, .019), Vector3(0, 0, -.1)],
	},
	"tamamo-cross": {
		&"Sp_He_Hair4_R_00": [Vector3(.027, -.011, .019)],
		&"Sp_Si_Jacket0_FRR_00": [Vector3(-.039, -.095, -.151), Vector3(-.6, .5, .2)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(-.039, -.095, -.151), Vector3(-.6, .5, .2)],
		&"Sp_Si_Jacket0_L_00": [Vector3(.013, -.05, -.068), Vector3(-1.8, -3, 1.3)],
		&"Sp_Si_Jacket0_R_00": [Vector3(-.039, -.095, -.151), Vector3(-.6, .5, .2)],
	},
	"twin-turbo": {
		&"Sp_He_Hair2_R_00": [Vector3(-.079, .023, .056), Vector3(0, -.1, .1)],
		&"Sp_He_Hair4_R_00": [Vector3(.005, -.002, .002)],
	},
}
