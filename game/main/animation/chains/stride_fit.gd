## Fitted at full arm swing against the deformed GLB triangles. Each entry
## gives a rotation in radians and an optional translation in millimetres
## in the rest parent axes. The sleeve, hair or knot keeps its own inertia.
## An optional third vector weights clearance for walk, run and full wind.
extends RefCounted

const FIT := {
	"admire-vega": {
		&"Sp_He_Hair4_C_00": [Vector3(.307, 0, 0), Vector3.ZERO, Vector3(.2, .2, .2)],
		&"Sp_So_Mantle0_FLL_00": [Vector3(.02, -.206, -.051), Vector3(-2.5, -.5, -.4)],
	},
	"agnes-digital": {
		&"Sp_He_Hair2_L_00": [Vector3(0, .009, .001)],
		&"Sp_He_Hair2_R_00": [Vector3(0, -.009, -.001)],
		&"Sp_He_Hair3_L_00": [Vector3(.123, -.005, .116), Vector3(0, .2, 0), Vector3(.2, .9, .2)],
		&"Sp_He_Hair3_R_00": [Vector3(.123, .005, -.116), Vector3(0, .2, 0), Vector3(.2, .9, .2)],
		&"Sp_He_Hair4_L_00": [Vector3(.075, .058, -.198), Vector3(-.1, -.2, -.2), Vector3(.9, .2, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.075, -.058, .198), Vector3(.1, -.2, -.2), Vector3(.9, .2, .2)],
	},
	"air-groove": {
		&"Sp_Ch_Mantle0_B_00": [Vector3(.004, .035, -.014), Vector3(-.7, .2, -.1)],
	},
	"calstone-light-o": {
		&"Sp_He_Hair2_L_00": [Vector3(-.148, .152, .162), Vector3(.4, 0, 0), Vector3(.2, 1, .3)],
		&"Sp_He_Hair2_R_00": [Vector3(-.148, -.152, -.162), Vector3(-.4, 0, 0), Vector3(.2, 1, .3)],
		&"Sp_He_Hair4_C_00": [Vector3(.343, 0, 0), Vector3(0, .3, -.2), Vector3(1, 1, .2)],
		&"Sp_He_Hair4_L_00": [Vector3(.41, .3, -.187), Vector3(-.2, .3, -.6), Vector3(.5, .5, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.41, -.3, .187), Vector3(.2, .3, -.6), Vector3(.5, .5, .2)],
	},
	"daiwa-scarlet": {
		&"Sp_He_Hair4_L_00": [Vector3(.345, .076, .132), Vector3(.1, .2, -.1), Vector3(.3, .5, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.345, -.076, -.132), Vector3(-.1, .2, -.1), Vector3(.3, .5, .2)],
	},
	"darley-arabian": {
		&"Sp_He_Hair2_L_00": [Vector3(-.005, -.101, -.157), Vector3(-.1, .1, 0), Vector3(.2, 1, 1)],
		&"Sp_He_Hair2_R_00": [Vector3(-.005, .101, .157), Vector3(.1, .1, 0), Vector3(.2, 1, 1)],
		&"Sp_He_Hair4_C_00": [Vector3(.206, 0, 0), Vector3(0, .3, 0), Vector3(.2, .2, 1)],
		&"Sp_He_Hair4_L_00": [Vector3(.006, .176, -.174), Vector3(-.3, 0, 0), Vector3(.2, 1, 1)],
		&"Sp_He_Hair4_R_00": [Vector3(.006, -.176, .174), Vector3(.3, 0, 0), Vector3(.2, 1, 1)],
		&"Sp_Hi_Ribbon0_L_00": [Vector3(0, 0, .033)],
		&"Sp_Hi_Ribbon0_R_00": [Vector3(0, 0, -.033)],
	},
	"el-condor-pasa": {
		&"Sp_He_Hair4_L_00": [Vector3(.034, .01, .015)],
		&"Sp_He_Hair4_R_00": [Vector3(.034, -.01, -.015)],
	},
	"fenomeno": {
		&"Sp_He_Hair2_L_00": [Vector3(-.063, .023, .105)],
		&"Sp_He_Hair2_R_00": [Vector3(-.063, -.023, -.105)],
		&"Sp_He_Hair4_L_00": [Vector3(.343, .055, .34), Vector3(0, .8, 0), Vector3(.2, .7, .5)],
		&"Sp_He_Hair4_R_00": [Vector3(.343, -.055, -.34), Vector3(0, .8, 0), Vector3(.2, .7, .5)],
		&"Sp_He_Hair5_L_00": [Vector3(.218, .177, -.152), Vector3(-.2, .1, -.2), Vector3(.2, .9, .9)],
		&"Sp_He_Hair5_R_00": [Vector3(.218, -.177, .152), Vector3(.2, .1, -.2), Vector3(.2, .9, .9)],
		&"Sp_Hi_Jacket0_FR_00": [Vector3(.076, -.122, -.22), Vector3(.9, 4.8, -1.5)],
		&"Sp_Hi_Jacket0_F_00": [Vector3(-.848, -.38, -.48), Vector3(-5.1, 14, -5.2)],
	},
	"fuji-kiseki": {
		&"Sp_Wa_Jacket0_BL_00": [Vector3(.077, .002, .018), Vector3(0, .3, -.3)],
		&"Sp_Wa_Jacket0_BR_00": [Vector3(.077, -.002, -.018), Vector3(0, .3, -.3)],
		&"Sp_Wa_Jacket0_FLL_00": [Vector3(-.025, 0, .057), Vector3(.3, .3, -.1)],
		&"Sp_Wa_Jacket0_FL_00": [Vector3(-.1886, -.1291, .3439), Vector3(.8, 3.1, 1.2)],
		&"Sp_Wa_Jacket0_FRR_00": [Vector3(-.025, 0, -.057), Vector3(-.3, .3, -.1)],
		&"Sp_Wa_Jacket0_FR_00": [Vector3(-.1886, .1291, -.3439), Vector3(-.8, 3.1, 1.2)],
	},
	"grass-wonder": {
		&"Sp_Ch_Ribbon1_L_00": [Vector3(.022, .106, .202), Vector3(.2, .2, -.2)],
		&"Sp_Ch_Ribbon1_R_00": [Vector3(.022, -.106, -.202), Vector3(-.2, .2, -.2)],
		&"Sp_He_Hair2_L_00": [Vector3(-.484, -.251, .422), Vector3(-.1, .8, .1), Vector3(.4, 1, .9)],
		&"Sp_He_Hair2_R_00": [Vector3(-.484, .251, -.422), Vector3(.1, .8, .1), Vector3(.4, 1, .9)],
		&"Sp_He_Hair4_C_00": [Vector3(.34, 0, 0), Vector3.ZERO, Vector3(.2, .2, .2)],
		&"Sp_He_Hair4_L_00": [Vector3(.106, -.053, .205), Vector3(0, -.1, -.1), Vector3(1, .2, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.106, .053, -.205), Vector3(0, -.1, -.1), Vector3(1, .2, .2)],
	},
	"hishi-akebono": {
		&"Sp_He_Hair3_L_00": [Vector3(.286, .117, -.026), Vector3(0, 0, -.2), Vector3(.2, .9, .2)],
		&"Sp_He_Hair3_R_00": [Vector3(.286, -.117, .026), Vector3(0, 0, -.2), Vector3(.2, .9, .2)],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_BL_00": [Vector3(.015, .021, -.075), Vector3(-.3, .1, 0)],
		&"Sp_Ch_Ribbon0_FL_00": [Vector3(.0291, .0209, -.088), Vector3(-.1, .1, -.1)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.177, .455, .164), Vector3(1.9, .9, -1.4)],
		&"Sp_Ch_Ribbon1_FL_00": [Vector3(-.039, -.142, -.003), Vector3(-.2, .1, 0)],
		&"Sp_He_Hair2_L_00": [Vector3(-.055, -.024, -.24), Vector3(-.4, .2, .1), Vector3(.2, 1, 1)],
		&"Sp_He_Hair2_R_00": [Vector3(-.055, .024, .24), Vector3(.4, .2, .1), Vector3(.2, 1, 1)],
		&"Sp_He_Hair4_L_00": [Vector3(.368, .335, -.32), Vector3(-.2, .3, .2), Vector3(.3, .6, .5)],
		&"Sp_He_Hair4_R_00": [Vector3(.368, -.335, .32), Vector3(.2, .3, .2), Vector3(.3, .6, .5)],
	},
	"maruzensky": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(.039, 0, 0), Vector3(0, 0, -.1)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(.039, 0, 0), Vector3(0, 0, -.1)],
		&"Sp_He_Hair2_L_00": [Vector3(.12, .012, .036), Vector3(.1, .1, -.2)],
		&"Sp_He_Hair2_R_00": [Vector3(.12, -.012, -.036), Vector3(-.1, .1, -.2)],
		&"Sp_He_Hair4_L_00": [Vector3(.41, .36, -.28), Vector3(-.9, 2.2, -.3), Vector3(.2, .2, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.41, -.36, .28), Vector3(.9, 2.2, -.3), Vector3(.2, .2, .2)],
		&"Sp_Hi_Ribbon1_L_00": [Vector3(-.012, .111, .059), Vector3(-.2, 0, 0)],
		&"Sp_Hi_Ribbon1_R_00": [Vector3(-.012, -.111, -.059), Vector3(.2, 0, 0)],
	},
	"matikane-tanhauser": {
		&"Sp_Ch_Mantle0_BL_00": [Vector3(.196, 0, -.001), Vector3(0, .2, 0)],
		&"Sp_Ch_Mantle0_BR_00": [Vector3(.196, 0, .001), Vector3(0, .2, 0)],
		&"Sp_He_Hair1_L_00": [Vector3(.12, -.39, .39), Vector3(-1.1, 3.3, 2.3), Vector3(.2, .3, 1)],
		&"Sp_He_Hair1_R_00": [Vector3(.12, .39, -.39), Vector3(1.1, 3.3, 2.3), Vector3(.2, .3, 1)],
		&"Sp_He_Hair2_L_00": [Vector3(-.288, .074, .129), Vector3(0, .4, -.1), Vector3(.2, 1, 1)],
		&"Sp_He_Hair2_R_00": [Vector3(-.288, -.074, -.129), Vector3(0, .4, -.1), Vector3(.2, 1, 1)],
		&"Sp_He_Hair4_C_00": [Vector3(.153, 0, 0), Vector3(0, .1, -.2)],
		&"Sp_He_Hair4_L_00": [Vector3(-.03, .265, -.296), Vector3(-.6, .4, .3)],
		&"Sp_He_Hair4_R_00": [Vector3(-.03, -.265, .296), Vector3(.6, .4, .3)],
		&"Sp_He_Ribbon0_L_00": [Vector3(.268, -.271, .059), Vector3(.3, .2, -.4)],
		&"Sp_He_Ribbon0_R_00": [Vector3(.268, -.271, .059), Vector3(.3, .2, -.4)],
	},
	"mayano-top-gun-halloween": {
		&"Sp_He_Hair2_L_00": [Vector3(-.157, .213, .196), Vector3(.3, .2, -.2), Vector3(.2, 1, .5)],
		&"Sp_He_Hair2_R_00": [Vector3(-.157, -.213, -.196), Vector3(-.3, .2, -.2), Vector3(.2, 1, .5)],
		&"Sp_He_Hair4_L_00": [Vector3(.231, .314, -.252), Vector3(-.1, -.2, 0), Vector3(.2, .2, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.231, -.314, .252), Vector3(.1, -.2, 0), Vector3(.2, .2, .2)],
	},
	"meisho-doto-halloween": {
		&"Sp_Wa_Ribbon1_L_00": [Vector3(-.061, .226, .052), Vector3(-.5, -.1, -.2)],
		&"Sp_Wa_Ribbon1_R_00": [Vector3(-.061, -.226, -.052), Vector3(.5, -.1, -.2)],
	},
	"meisho-doto": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.0209, -.0319, .0121), Vector3(-.1, .1, .1)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(.0038, .003, .008)],
	},
	"mejiro-mcqueen": {
		&"Sp_He_Hair2_L_00": [Vector3(-.31, -.107, .32), Vector3(.4, .7, .2), Vector3(.4, 1, .3)],
		&"Sp_He_Hair2_R_00": [Vector3(-.31, .107, -.32), Vector3(-.4, .7, .2), Vector3(.4, 1, .3)],
	},
	"narita-brian": {
		&"Sp_He_Hair2_L_00": [Vector3(-.41, .15, .39), Vector3(.3, 4.3, .8), Vector3(.4, .5, .4)],
		&"Sp_He_Hair2_R_00": [Vector3(-.41, -.15, -.39), Vector3(-.3, 4.3, .8), Vector3(.4, .5, .4)],
	},
	"narita-top-road": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(.002, -.011, -.007), Vector3(-.1, 0, 0)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(.002, .011, .007), Vector3(.1, 0, 0)],
		&"Sp_He_Hair4_L_00": [Vector3(-.017, .013, -.028)],
		&"Sp_He_Hair4_R_00": [Vector3(-.017, -.013, .028)],
	},
	"oguri-cap": {
		&"Sp_Ch_Mantle0_B_00": [Vector3(.37, 0, 0), Vector3(0, 6.2, -6.1)],
		&"Sp_Ch_Ribbon0_L_00": [Vector3(.031, .029, .06), Vector3(.1, 0, -.1)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(.031, -.029, -.06), Vector3(-.1, 0, -.1)],
		&"Sp_He_Hair2_L_00": [Vector3(.14, -.095, -.137), Vector3(-.1, .4, -.6), Vector3(.2, .2, 1)],
		&"Sp_He_Hair2_R_00": [Vector3(.14, .095, .137), Vector3(.1, .4, -.6), Vector3(.2, .2, 1)],
	},
	"rigantona": {
		&"Sp_He_Hair4_C_00": [Vector3(.385, 0, 0), Vector3(0, 0, -4.7), Vector3(.3, .4, .2)],
		&"Sp_He_Hair4_L_00": [Vector3(.269, .224, -.223), Vector3(-.3, .1, -.2), Vector3(.2, .8, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.269, -.224, .223), Vector3(.3, .1, -.2), Vector3(.2, .8, .2)],
	},
	"satono-diamond": {
		&"Sp_He_Hair4_L_00": [Vector3(.172, .049, -.04), Vector3(0, 0, -.1), Vector3(1, .2, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.172, -.049, .04), Vector3(0, 0, -.1), Vector3(1, .2, .2)],
	},
	"seiun-sky": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(.039, -.065, -.135), Vector3(-1.4, -.7, -.3)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(.039, .065, .135), Vector3(1.4, -.7, -.3)],
	},
	"silence-suzuka": {
		&"Sp_He_Hair2_L_00": [Vector3(-.368, -.046, .229), Vector3(-.1, .4, .1), Vector3(.2, .4, .2)],
		&"Sp_He_Hair2_R_00": [Vector3(-.368, .046, -.229), Vector3(.1, .4, .1), Vector3(.2, .4, .2)],
		&"Sp_He_Hair4_L_00": [Vector3(.073, .009, -.014), Vector3(0, .1, 0)],
		&"Sp_He_Hair4_R_00": [Vector3(.073, -.009, .014), Vector3(0, .1, 0)],
	},
	"special-week": {
		&"Sp_Ch_Jacket0_FL_00": [Vector3(.039, .114, -.093), Vector3(-2.4, 0, -1.2)],
		&"Sp_Ch_Jacket0_FR_00": [Vector3(.039, -.114, .093), Vector3(2.4, 0, -1.2)],
	},
	"speed-symboli": {
		&"Sp_He_Hair4_L_00": [Vector3(-.015, .097, -.149), Vector3.ZERO, Vector3(.9, .2, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(-.015, -.097, .149), Vector3.ZERO, Vector3(.9, .2, .2)],
		&"Sp_Si_Jacket0_FL_00": [Vector3(.175, -.02, -.104), Vector3(-.9, 1.9, -2.2)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(.175, .02, .104), Vector3(.9, 1.9, -2.2)],
	},
	"still-in-love": {
		&"Sp_He_Hair4_L_00": [Vector3(.41, .155, -.308), Vector3(-.2, 0, -.4), Vector3(.8, .2, .3)],
		&"Sp_He_Hair4_R_00": [Vector3(.41, -.155, .308), Vector3(.2, 0, -.4), Vector3(.8, .2, .3)],
	},
	"super-creek-mummy": {
		&"Sp_He_Hair4_C_00": [Vector3(.366, 0, 0), Vector3(0, .2, 0), Vector3(.2, 1, .2)],
	},
	"super-creek": {
		&"Sp_He_Hair4_C_00": [Vector3(.376, 0, 0), Vector3(0, .1, 0), Vector3(.2, 1, .2)],
	},
	"symboli-rudolf": {
		&"Sp_He_Hair4_L_00": [Vector3(.187, .109, .02), Vector3(0, -.1, -.1), Vector3(.2, .2, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.187, -.109, -.02), Vector3(0, -.1, -.1), Vector3(.2, .2, .2)],
		&"Sp_Sh_Mantle0_B_00": [Vector3(.129, .041, -.008), Vector3(-.3, .1, -.9)],
	},
	"tamamo-cross": {
		&"Sp_He_Hair4_L_00": [Vector3(.29, .16, -.024), Vector3(-.1, .5, 0), Vector3(.5, .8, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.29, -.16, .024), Vector3(.1, .5, 0), Vector3(.5, .8, .2)],
		&"Sp_He_Ribbon0_L_00": [Vector3(.095, -.079, .21), Vector3(.2, .3, 0)],
		&"Sp_He_Ribbon0_R_00": [Vector3(.095, .079, -.21), Vector3(-.2, .3, 0)],
		&"Sp_Si_Jacket0_BL_00": [Vector3(.216, -.016, -.199), Vector3(-1.1, -.1, -1.3)],
		&"Sp_Si_Jacket0_BR_00": [Vector3(.216, .016, .199), Vector3(1.1, -.1, -1.3)],
		&"Sp_Si_Jacket0_B_00": [Vector3(.013, 0, 0)],
		&"Sp_Si_Jacket0_FLL_00": [Vector3(.143, .126, .212), Vector3(-5.9, -6, -5.3)],
		&"Sp_Si_Jacket0_FL_00": [Vector3(0, .014, .017), Vector3(0, 0, -.1)],
		&"Sp_Si_Jacket0_FRR_00": [Vector3(.143, -.126, -.212), Vector3(5.9, -6, -5.3)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(0, -.014, -.017), Vector3(0, 0, -.1)],
		&"Sp_Si_Jacket0_L_00": [Vector3(.2492, .0552, .1889), Vector3(-8, -6.1, -5.8)],
		&"Sp_Si_Jacket0_R_00": [Vector3(.25, -.054, -.192), Vector3(8, -6, -5.9)],
	},
	"tm-opera-o": {
		&"Sp_Ch_Mantle0_L_00": [Vector3(.279, .017, .315), Vector3(.8, 10.7, -.5)],
		&"Sp_Ch_Mantle0_R_00": [Vector3(.279, -.017, -.315), Vector3(-.8, 10.7, -.5)],
		&"Sp_Ch_Ribbon1_L_00": [Vector3(.0147, -.068, -.152), Vector3(-1, -.2, .1)],
		&"Sp_Ch_Ribbon1_R_00": [Vector3(.0147, .068, .152), Vector3(1, -.2, .1)],
	},
	"tokai-teio": {
		&"Sp_Ch_Mantle1_BL_00": [Vector3(.011, .005, -.028), Vector3(-.2, 0, -.1)],
		&"Sp_Ch_Mantle1_BR_00": [Vector3(.011, -.005, .028), Vector3(.2, 0, -.1)],
	},
	"twin-turbo": {
		&"Sp_He_Hair2_L_00": [Vector3(-.464, -.025, .264), Vector3(.1, .5, .3), Vector3(.6, 1, .3)],
		&"Sp_He_Hair2_R_00": [Vector3(-.464, .025, -.264), Vector3(-.1, .5, .3), Vector3(.6, 1, .3)],
		&"Sp_He_Hair4_L_00": [Vector3(.385, .224, -.026), Vector3(0, .3, -.2), Vector3(.2, .4, .2)],
		&"Sp_He_Hair4_R_00": [Vector3(.385, -.224, .026), Vector3(0, .3, -.2), Vector3(.2, .4, .2)],
	},
	"vodka": {
		&"Sp_Si_Jacket0_FL_00": [Vector3(.02, .038, .099), Vector3(.3, 1.2, -.4)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(.02, -.038, -.099), Vector3(-.3, 1.2, -.4)],
	},
}

# Wind resists a brief turn of the head in either direction. These roots
# share the same yaw sign even on opposite sides of a parting.
const RIVAL := {
	"darley-arabian": {
		&"Sp_He_Hair4_C_00": [Vector3(0, -.212, .028)],
		&"Sp_He_Hair4_L_00": [Vector3(0, -.334, .045)],
		&"Sp_He_Hair4_R_00": [Vector3(0, -.334, .045)],
	},
	"fenomeno": {
		&"Sp_He_Hair5_L_00": [Vector3(0, -.115, .015)],
		&"Sp_He_Hair5_R_00": [Vector3(0, -.115, .015)],
	},
	"matikane-tanhauser": {
		&"Sp_He_Hair4_C_00": [Vector3(0, -.135, .018)],
	},
	"oguri-cap": {
		&"Sp_He_Hair2_L_00": [Vector3(0, 0, .057)],
		&"Sp_He_Hair2_R_00": [Vector3(0, 0, .057)],
	},
	"rigantona": {
		&"Sp_He_Hair4_C_00": [Vector3(0, 0, -.055)],
	},
	"satono-diamond": {
		&"Sp_He_Hair4_C_00": [Vector3(0, -.118, .016)],
	},
	"tamamo-cross": {
		&"Sp_He_Hair4_R_00": [Vector3(0, -.11, 0)],
	},
}


# A chest bow rolls away from the forearm as the runner leans into a pass.
const DRIVE := {
	"hishi-amazon": {
		&"Sp_Ch_Ribbon1_FL_00": [Vector3(-.002, -.006, .001), Vector3(-.1, 0, 0)],
	},
	"meisho-doto": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.036, -.034, .017), Vector3(-.1, .1, .1)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(.0232, -.051, .010), Vector3(-.1, 0, -.2)],
	},
}


# The chest rolls back when checking speed. Keep the long ends of the
# neck bow in their original wind direction above the rising knee.
const HOLD := {
	"maruzensky": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(.085, 0, 0)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(.085, 0, 0)],
	},
}


# When the shoulders lower at the tape the elbow passes closer to
# the side locks. Lift the roots slightly and let their tips follow.
const DIP := {
	"maruzensky": {
		&"Sp_He_Hair2_L_00": [Vector3(.014, 0, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(.014, 0, 0)],
	},
	"oguri-cap": {
		&"Sp_He_Hair2_L_00": [Vector3(.020, 0, 0)],
		&"Sp_He_Hair2_R_00": [Vector3(.020, 0, 0)],
	},
}
