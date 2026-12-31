## Tailored space between the chest and free cloth. Values are a rotation
## vector (radians, rest parent axes), displacement in mm and optional
## gathering fraction. The lower links retain their own wind and inertia.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const FIT := {
	"admire-vega": {
		&"Sp_So_Mantle0_BL_00": [Vector3(.08, .002, .287), Vector3(2.5, 3.2, -1.5), .008],
		&"Sp_So_Mantle0_FL_00": [Vector3(-.117, -.179, .033), Vector3(3.2, .2, .5), .011],
	},
	"agnes-digital": {
		&"Sp_So_frill_L_00": [Vector3(.041, -.035, .151), Vector3(5.3, .2, 3.7)],
		&"Sp_So_frill_R_00": [Vector3(-.096, -.068, -.051), Vector3(-8.3, 2.9, 9.0)],
	},
	"air-groove": {
		&"Sp_Ao_Sleeve0_L_00": [Vector3(.612, -.283, .707), Vector3(1.1, 2.4, -.6), .016],
		&"Sp_Ao_Sleeve0_R_00": [Vector3(.612, .283, -.707), Vector3(-1.1, 2.4, -.6), .016],
		&"Sp_Ao_Sleeve1_L_00": [Vector3(.612, -.283, .707), Vector3(1.1, 2.4, -.6), .016],
		&"Sp_Ao_Sleeve1_R_00": [Vector3(.612, .283, -.707), Vector3(-1.1, 2.4, -.6), .016],
		&"Sp_Ch_Mantle0_B_00": [Vector3(.14, -.133, -.069), Vector3(4.3, -3.1, -4.0)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.152, -.003, .002), Vector3(-.1, -.3, .6)],
	},
	"calstone-light-o": {
		&"Sp_Ao_Sleeve1_R_00": [Vector3(.034, -.251, -.374), Vector3(.2, 3.4, -4.4), .081],
	},
	"daiwa-scarlet": {
		&"Sp_Ch_Acc0_R_00": [Vector3(-.242, -.069, -.329), Vector3(-5.3, -4.9, 5.9)],
		&"Sp_Ch_Acc3_R_00": [Vector3(-.194, -.125, -.447), Vector3(-7.6, -4.2, 1.9)],
	},
	"darley-arabian": {
		&"Sp_So_Collar0_L_00": [Vector3(.116, -.092, .199), Vector3(2.0, -4.9, 5.7), .033],
	},
	"el-condor-pasa": {
		&"Sp_Ch_Collar0_L_00": [Vector3(-.126, -.193, .169), Vector3(-1.0, -.2, 0), .004],
		&"Sp_Ch_Collar0_R_00": [Vector3(-.073, .191, -.227), Vector3(.7, 0, -.2)],
		&"Sp_El_Sleeve0_L_00": [Vector3(.035, .015, .191), Vector3(.2, 8.7, -.5)],
		&"Sp_El_Sleeve0_R_00": [Vector3(-.039, -.145, -.345), Vector3(2.9, 5.9, -.1), .023],
		&"Sp_El_Sleeve1_R_00": [Vector3(.201, -.36, -.364), Vector3(0, 4.0, -4.1)],
	},
	"fuji-kiseki": {
		&"Sp_Ch_Collar0_L_00": [Vector3(-.163, -.308, .089), Vector3(-1.2, -.4, 5.1), .01],
		&"Sp_Ch_Collar0_R_00": [Vector3(-.141, .249, -.203), Vector3(-6.8, .1, 4.6), .031],
	},
	"grass-wonder": {
		&"Sp_Ch_Collar0_B_00": [Vector3(.21, .079, .043), Vector3(-2.1, -.1, -6.3), .017],
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.066, -.169, .137), Vector3(2.9, -.4, 1.4)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.096, .129, -.094), Vector3(-.9, 1.5, 3.9)],
		&"Sp_Ch_Ribbon1_L_00": [Vector3(-.206, -.117, .079), Vector3(.1, 6.5, 5.1), .01],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_BL_00": [Vector3(.28, .197, -.111), Vector3(-3.5, 1.9, -2.4), .021],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.104, .294, 0), Vector3(7.0, 3.6, 3.0), .014],
		&"Sp_Ch_Ribbon1_FL_00": [Vector3(-.239, -.239, .126), Vector3(-9.0, 2.4, 8.6)],
		&"Sp_El_Sleeve0_R_00": [Vector3(-.086, .064, -.394), Vector3(-3.3, 7.9, 2.9), .12],
	},
	"matikane-tanhauser": {
		&"Sp_Ao_Sleeve_R_00": [Vector3(.122, -.379, -.379), Vector3(1.0, 3.9, -2.5), .028],
		&"Sp_Ch_Mantle0_BL_00": [Vector3(.086, -.068, .177), Vector3(5.1, -1.5, -.2)],
		&"Sp_Ch_Mantle0_BR_00": [Vector3(-.003, -.104, -.128), Vector3(-.9, -1.0, -.3)],
	},
	"meisho-doto": {
		&"Sp_El_Sleeve0_L_00": [Vector3(-.146, .23, .038), Vector3(3.2, .2, -5.3)],
	},
	"mejiro-mcqueen": {
		&"Sp_So_Acc0_R_00": [Vector3(-.001, -.006, -.061), Vector3(-.2, -.3, .1), .004],
	},
	"narita-top-road": {
		&"Sp_Ao_Sleeve0_R_00": [Vector3(.01, -.088, -.233), Vector3(0, 1.5, .4), .02],
	},
	"seiun-sky": {
		&"Sp_Ch_Collar0_B_00": [Vector3(.209, -.03, -.045), Vector3(.5, -7.1, -4.9), .012],
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.025, -.003, -.021), Vector3(-.6, .7, .3)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.024, .004, .01), Vector3(.8, .6, 1.0)],
		&"Sp_El_Sleeve0_R_00": [Vector3(.166, -.139, -.262), Vector3(-.1, 2.9, 1.3), .052],
	},
	"special-week": {
		&"Sp_Ch_Jacket0_FL_00": [Vector3(-.044, .01, -.008), Vector3(.2, -.3, -.1)],
		&"Sp_Ch_Jacket0_FR_00": [Vector3(-.041, .001, .017), Vector3(-1.6, .6, 1.2), .005],
		&"Sp_Ch_Jacket0_L_00": [Vector3(.08, -.102, -.103), Vector3(-.4, .2, .2), .007],
		&"Sp_Ch_Jacket0_R_00": [Vector3(.019, .072, .124), Vector3(1.1, -.5, 0), .006],
		&"Sp_Ch_Mantle0_B_00": [Vector3(.285, -.099, -.197), Vector3(-6.6, 4.5, -1.1), .109],
	},
	"speed-symboli": {
		&"Sp_Ch_Acc0_F_00": [Vector3(-.013, -.013, .003), Vector3(.7, 3.0, -.2)],
	},
	"still-in-love": {
		&"Sp_So_Sleeve0_BL_00": [Vector3(.285, .311, .353), Vector3(8.3, 9.0, -6.5), .056],
		&"Sp_So_Sleeve0_BR_00": [Vector3(-.342, -.251, -.35), Vector3(-5.0, 8.6, -6.7), .017],
		&"Sp_So_Sleeve0_FL_00": [Vector3(.246, -.092, .373), Vector3(3.5, 9.0, -.2), .083],
		&"Sp_So_Sleeve0_FR_00": [Vector3(.268, .177, -.4), Vector3(-.4, 9.0, 1.6), .042],
	},
	"super-creek": {
		&"Sp_Ch_Acc0_B_00": [Vector3(.105, .352, -.229), Vector3(-4.0, -1.9, -1.2), .026],
		&"Sp_So_Sleeve0_L_00": [Vector3(.11, .052, .4), Vector3(8.9, 9.0, -1.9), .12],
		&"Sp_So_Sleeve0_R_00": [Vector3(-.106, .071, -.4), Vector3(-3.8, 8.8, 1.1), .115],
		&"Sp_So_Sleeve1_L_00": [Vector3(.035, -.018, .109), Vector3(.1, -.2, -1.2)],
		&"Sp_So_Sleeve1_R_00": [Vector3(.049, -.007, -.195), Vector3(0, .2, -.4), .018],
	},
	"symboli-rudolf": {
		&"Sp_Ch_Acc0_F_00": [Vector3(-.1, -.012, .345), Vector3(2.5, .1, 0)],
		&"Sp_Ch_Acc0_L_00": [Vector3(-.39, -.175, .167), Vector3(2.4, -1.6, 9.0), .014],
	},
	"taiki-shuttle": {
		&"Sp_So_Sleeve0_L_00": [Vector3(.232, .069, .371), Vector3(1.5, 9.0, -3.8), .101],
		&"Sp_So_Sleeve0_R_00": [Vector3(.338, -.131, -.47), Vector3(-7.9, 4.6, -8.4)],
	},
	"tamamo-cross": {
		&"Sp_Sh_Collar_L_00": [Vector3(.107, .343, -.02), Vector3(-4.7, -3.5, -4.8), .019],
		&"Sp_Sh_Collar_R_00": [Vector3(-.368, .462, -.112), Vector3(.9, 2.0, 4.0), .013],
	},
	"tm-opera-o": {
		&"Sp_Ch_Ribbon1_L_00": [Vector3(-.079, .025, .028), Vector3(.3, .1, .6), .008],
		&"Sp_Ch_Ribbon1_R_00": [Vector3(-.089, -.004, -.045), Vector3(0, .2, -.1), .004],
	},
	"tokai-teio": {
		&"Sp_Ch_Mantle1_BL_00": [Vector3(.132, .197, -.031), Vector3(-2.4, .6, -3.5), .009],
		&"Sp_Ch_Mantle1_BR_00": [Vector3(.063, -.075, .201), Vector3(.9, -.4, -1.3)],
		&"Sp_So_Mantle0_FR_00": [Vector3(0, .179, 0), Vector3(0, 1.4, 0)],
	},
	"twin-turbo": {
		&"Sp_Ch_Hood0_B_00": [Vector3(.324, -.079, -.136), Vector3(-2.1, 3.4, -6.9), .096],
		&"Sp_El_Sleeve0_L_00": [Vector3(.241, .4, .047), Vector3(-4.1, 3.1, -7.9), .071],
	},
	"vodka": {
		&"Sp_Ch_Shirt0_FL_00": [Vector3(-.351, .075, -.025), Vector3(-.1, -.2, 1.7)],
		&"Sp_Ch_Shirt0_FR_00": [Vector3(-.347, -.094, .019), Vector3(-.5, 2.0, 3.0)],
		&"Sp_El_Sleeve0_L_00": [Vector3(-.247, -.382, -.309), Vector3(-4.1, -3.7, -8.2)],
	},
}


# Fold the trailing cuffs clear of the ribs on the way to the table.
# The left palm and its cuff remain under the tabletop contact solver.
const DINING := {
	"el-condor-pasa": {
		&"Sp_El_Sleeve0_R_00": [Vector3(.014, -.009, -.009), Vector3(-3.3, -.1, -1.8)],
		&"Sp_El_Sleeve1_R_00": [Vector3(.014, -.009, -.009), Vector3(-2.9, -.1, -1.1)],
	},
	"seiun-sky": {
		&"Sp_El_Sleeve0_R_00": [Vector3(.482, -.236, -.29), Vector3(-4.2, 4.9, -5.8), .175],
	},
	"twin-turbo": {
		&"Sp_El_Sleeve0_R_00": [Vector3(.264, -.106, -.048), Vector3(-3.1, 6.7, -7.9), .121],
	},
}


# Residual clearance once both the shoulder and the swinging sleeve
# are known. It remains active in the starting gate, unlike the free
# folds above. The front bow has its own shoulder-reach position.
const CONTOUR := {
	"admire-vega": {
		&"Sp_So_Mantle0_FL_00": [Vector3(-.09, -.056, -.017), Vector3(2.5, -4.0, -.9), .022],
	},
	"agnes-digital": {
		&"Sp_So_frill_L_00": [Vector3(.009, .074, -.019), Vector3(2.3, 1.3, 3.9), .005],
		&"Sp_So_frill_R_00": [Vector3(-.174, -.01, -.246), Vector3(-8.9, 11.7, 13.0), .121],
	},
	"air-groove": {
		&"Sp_Ao_Sleeve0_L_00": [Vector3(.434, -.19, -.134), Vector3(5.2, -2.8, -3.9)],
		&"Sp_Ao_Sleeve0_R_00": [Vector3(.3, -.357, -.211), Vector3(-7.7, 6.5, -10.3), .012],
		&"Sp_Ao_Sleeve1_L_00": [Vector3(.129, -.017, .039), Vector3(-.3, .1, -1.2), .003],
		&"Sp_Ao_Sleeve1_R_00": [Vector3(.237, .058, .012), Vector3(.6, 1.0, 1.1), .019],
		&"Sp_Ch_Mantle0_B_00": [Vector3(.459, .139, -.018), Vector3(6.6, 3.0, -12.4)],
	},
	"daiwa-scarlet": {
		&"Sp_Ch_Acc0_R_00": [Vector3(-.129, -.095, -.205), Vector3(-10.0, -2.8, 1.1), .034],
		&"Sp_Ch_Acc3_R_00": [Vector3(-.123, -.005, -.113), Vector3(-6.0, -3.2, 5.4), .015],
	},
	"el-condor-pasa": {
		&"Sp_Ch_Collar0_L_00": [Vector3(.006, -.081, .089), Vector3(1.6, .7, 1.0)],
	},
	"fuji-kiseki": {
		&"Sp_Ch_Collar0_L_00": [Vector3(-.014, -.039, .045), Vector3(-4.9, 3.6, 7.1), .067],
		&"Sp_Ch_Collar0_R_00": [Vector3(.006, 0, -.326), Vector3(0, 1.1, 3.9), .026],
	},
	"grass-wonder": {
		&"Sp_Ch_Ribbon1_R_00": [Vector3(-.14, .171, -.141), Vector3(-.3, 9.7, 8.3), .085],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_BL_00": [Vector3(.072, .151, .039), Vector3(-3.3, -.1, -6.1), .014],
		&"Sp_Ch_Ribbon0_FL_00": [Vector3(-.247, .233, .355), Vector3(8.2, 2.7, 2.1), .055],
		&"Sp_Ch_Ribbon1_FL_00": [Vector3(-.119, -.127, .06), Vector3(-1.4, 4.1, 3.4)],
		&"Sp_El_Sleeve0_R_00": [Vector3(-.004, -.122, -.227), Vector3(-11.6, -4.5, -5.3), .023],
	},
	"maruzensky": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.205, 0, 0), Vector3(0, 4, 7), .34],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.205, 0, 0), Vector3(0, 4, 7), .34],
	},
	"oguri-cap": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.167, -.14, .084), Vector3(1.5, 1.3, 4.6), .003],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.182, .082, -.09), Vector3(.7, 4.3, 3.2)],
	},
	"seiun-sky": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.044, .061, .026), Vector3(1.0, -1.9, 2.5), .003],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.055, -.055, .046), Vector3(2.3, -.6, -.3)],
	},
	"silence-suzuka": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.117, .06, .031), Vector3(1.5, -2.1, -1.2), .011],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.08, .116, .16), Vector3(-4.1, -1.9, -.4), .029],
	},
	"special-week": {
		&"Sp_Ch_Mantle0_B_00": [Vector3(.12, -.056, -.083), Vector3(2.0, -.5, 1.4), .02],
	},
	"still-in-love": {
		&"Sp_So_Sleeve0_FL_00": [Vector3(-.264, -.192, -.071), Vector3(6.7, 5.1, 1.6), .021],
	},
	"super-creek": {
		&"Sp_So_Sleeve0_L_00": [Vector3(-.137, -.133, .197), Vector3(4.1, 9.6, .7), .074],
		&"Sp_So_Sleeve0_R_00": [Vector3(-.19, .015, -.215), Vector3(.7, 13.0, -3.2), .072],
	},
	"symboli-rudolf": {
		&"Sp_Ch_Acc0_F_00": [Vector3(-.175, -.022, -.146), Vector3(4.0, 6.4, -.1), .004],
		&"Sp_Ch_Acc0_L_00": [Vector3(.128, -.088, .079), Vector3(-4.2, 4.0, 7.3)],
	},
	"tamamo-cross": {
		&"Sp_Sh_Collar_L_00": [Vector3(.063, -.106, .091), Vector3(.7, -2.8, .6), .054],
		&"Sp_Sh_Collar_R_00": [Vector3(-.064, .307, -.092), Vector3(2.0, .3, 6.8), .027],
	},
	"tokai-teio": {
		&"Sp_Ch_Mantle1_BR_00": [Vector3(.086, -.022, -.031), Vector3(2.7, -.5, 2.2), .002],
	},
	"twin-turbo": {
		&"Sp_Ch_DollHead0_R_00": [Vector3(.122, .158, .15), Vector3(3.4, -.2, 6.5), .038],
		&"Sp_Ch_Hood0_B_00": [Vector3(-.032, -.044, .028), Vector3(-3.3, -7.7, -11.4), .023],
	},
	"vodka": {
		&"Sp_Ch_Shirt0_FL_00": [Vector3(-.053, .153, -.076), Vector3(1.8, 3.1, 2.7), .004],
		&"Sp_Ch_Shirt0_FR_00": [Vector3(-.158, -.125, .045), Vector3(3.5, .5, 4.4), .019],
		&"Sp_El_Sleeve0_R_00": [Vector3(-.091, .349, -.082), Vector3(1.8, .7, -1.7), .017],
	},
}

# Seated fit measured after backrest, lap and forearm constraints.
# The four corners of the cape share vertices across the shoulder.
# Correcting just the rear pair pulls the near edge into the ribs.
const AT_TABLE := {
	"air-groove": {
		&"Sp_Ch_Mantle0_B_00": [Vector3(-.01, -.03, -.233), Vector3(3.2, -13.0, -2.7), .001],
	},
	"darley-arabian": {
		&"Sp_El_Sleeve0_R_00": [Vector3(.126, -.234, -.397), Vector3(4.211, 15.91, -4.123), .185],
	},
	"el-condor-pasa": {
		&"Sp_El_Sleeve0_R_00": [Vector3(.114, -.086, -.008), Vector3(9.349, -1.752, .506), .12],
		&"Sp_El_Sleeve1_R_00": [Vector3(.148, -.059, -.112), Vector3(-.64, 2.56, -1.44), .048],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_BL_00": [Vector3(.234, .251, -.069), Vector3(.4, 1.9, -6.4), .003],
		&"Sp_Ch_Ribbon0_FL_00": [Vector3(.026, .047, .34), Vector3(.5, 2.2, -2.3)],
		&"Sp_El_Sleeve0_R_00": [Vector3(.174, .135, .427), Vector3(7.1, -10.4, -2.4), .002],
	},
	"matikane-tanhauser": {
		&"Sp_Ch_Mantle0_BL_00": [Vector3(.107, -.145, -.344), Vector3(-2.549, .903, -24.886), .02],
		&"Sp_Ch_Mantle0_BR_00": [Vector3(.089, .284, .354), Vector3(10.349, 2.242, -26.44), .011],
		&"Sp_Ch_Mantle0_L_00": [Vector3(.125, -.287, -.195), Vector3(11.894, -10.871, -26.994)],
		&"Sp_Ch_Mantle0_R_00": [Vector3(.181, .241, .139), Vector3(-8.138, -6.008, -24.001), .01],
	},
	"satono-diamond": {
		&"Sp_Ch_Ribbon0_F_00": [Vector3(-.1, -.024, -.014), Vector3(-2.1, 1.7, 0), .006],
	},
	"special-week": {
		&"Sp_Ch_Mantle0_B_00": [Vector3(.141, .083, .051), Vector3(2.5, -5.1, -4.0), .019],
	},
	"super-creek-mummy": {
		&"Sp_Ao_Ribbon0_L_00": [Vector3(.313, -.152, -.19), Vector3(-10.21, 4.746, 9.5), .13],
	},
	"tamamo-cross": {
		&"Sp_El_Sleeve0_R_00": [Vector3(-.029, -.313, -.197), Vector3(-4.4, .3, -1.4), .001],
	},
	"twin-turbo": {
		&"Sp_El_Sleeve0_R_00": [Vector3(-.077, -.021, -.008), Vector3(-14.579, 11.816, .377), .131],
		&"Sp_El_Sleeve0_L_00": [Vector3(.146, .181, .029), Vector3(14.959, 13.965, 2.927), .055],
	},
}


# Express the contact normal in the rest space of each panel's parent.
# Drive each correction from the upper arm relative to the chest. The
# same outfit can carry a ribbon under load and two cuffs at a table.
enum Load { GATE, SALUTE, FINISH, EASE, PUMP, BACKSWING, TABLE, FOLD, SEATED }

const RELIEF := {
	"admire-vega": {
		&"Sp_So_Mantle0_BL_00": [Vector3(.233, -.12, .40), Vector3(8.95, 9.3, 0), 0, Load.SEATED],
	},
	"matikane-tanhauser": {
		&"Sp_Ao_Sleeve_R_00": [Vector3(0, 0, -.4), Vector3.ZERO, 0, Load.SEATED],
		&"Sp_Ch_Mantle0_L_00": [Vector3(.052, .031, .048), Vector3(.96, -2.53, -6.15), 0, Load.SEATED],
	},
	"narita-top-road": {
		&"Sp_Ao_Sleeve0_R_00": [Vector3(0, 0, -.4), Vector3.ZERO, 0, Load.SEATED],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_FL_00": [Vector3(-.174, .044, .125), Vector3(.4, .6, .1), 0, Load.SALUTE],
	},
	"maruzensky": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-.23, -.014, .081), Vector3(-.8, 1, .7), .048, Load.FINISH],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-.210, .1255, .1042), Vector3(-4.68, 5.95, 8.55), 0, Load.FINISH],
	},
	"oguri-cap": {
		&"Sp_Ar_Sleeve0_R_00": [Vector3(.006, .009, -.221), Vector3(.2, .1, .1), 0, Load.TABLE],
	},
	"seiun-sky": {
		&"Sp_Ch_Collar0_B_00": [Vector3(-.0173, .0029, .0339), Vector3(-.42, .48, .57), 0, Load.BACKSWING],
		&"Sp_Ao_Acc0_R_00": [Vector3(.008, -.041, .005), Vector3(-9.8, 3.1, -8.6), 0, Load.TABLE],
	},
	"taiki-shuttle": {
		&"Sp_So_Sleeve0_L_00": [Vector3(.111, .022, .062), Vector3(1.1, 3.2, -.8), 0, Load.EASE],
	},
	"tamamo-cross": {
		&"Sp_Sh_Collar_L_00": [Vector3(-.005, -.002, -.01), Vector3(-1.1, -.9, 0), 0, Load.EASE],
	},
	"tm-opera-o": {
		&"Sp_Ch_Ribbon1_L_00": [Vector3(-.006, .001, .067), Vector3(.24, -.24, .25), 0, Load.GATE],
		&"Sp_Ch_Ribbon1_R_00": [Vector3(-.117, 0, 0), Vector3(0, -.13, 0), 0, Load.GATE],
	},
	"twin-turbo": {
		&"Sp_Ch_DollLeg0_L_00": [Vector3(-.011, .017, -.029), Vector3(.54, -1.98, 1.68), 0, Load.PUMP],
		&"Sp_El_Sleeve0_L_00": [Vector3(.17, .033, .171), Vector3(-19, 10.4, -14.5), .145, Load.FOLD],
		&"Sp_El_Sleeve0_R_00": [Vector3(.393, -.301, -.395), Vector3(21, 21, 21), .32, Load.FOLD],
	},
}


class Fold:
	var bone: StringName
	var rotation: Quaternion
	var shift: Vector3
	var gather := .0
	var seated := false
	var passive := false
	var gesture := false
	var supported := false
	var load := -1
	var left := false


var _contact := preload("res://game/main/animation/chains/torso_contact.gd").new()
var _folds: Array[Fold] = []
var _dining: Array[Fold] = []
var _contour: Array[Fold] = []
var _table: Array[Fold] = []
var _relief: Array[Fold] = []
var _standing := 1.0
var _reach := .0
var _free := 1.0
var _upper := 1.0


func bind(p: Pose, slug: String) -> void:
	_contact.bind(p, slug)
	_folds.clear()
	_dining.clear()
	_contour.clear()
	_table.clear()
	_relief.clear()
	if RELIEF.has(slug):
		_bind(p, RELIEF[slug], _relief)
	if CONTOUR.has(slug):
		_bind(p, CONTOUR[slug], _contour)
	if AT_TABLE.has(slug):
		_bind(p, AT_TABLE[slug], _table)
	if FIT.has(slug):
		_bind(p, FIT[slug], _folds)
	if DINING.has(slug):
		_bind(p, DINING[slug], _dining)
	for fold in _contour:
		fold.supported = fold.passive or (FIT.has(slug) and FIT[slug].has(fold.bone))


func _bind(p: Pose, fit: Dictionary, destination: Array[Fold]) -> void:
	for bone: StringName in fit:
		if not p.rest.has(bone):
			continue
		var row: Array = fit[bone]
		var fold := Fold.new()
		fold.bone = bone
		fold.gesture = bone == &"Sp_Ch_Ribbon0_FL_00"
		var arc: Vector3 = row[0]
		fold.rotation = Quaternion(arc.normalized(), arc.length()) if not arc.is_zero_approx() else Quaternion.IDENTITY
		fold.shift = row[1] * .001
		# Keep lap and desk contacts under the support and cuff solvers.
		fold.passive = "Mantle" in bone or "Ribbon" in bone or "Jacket" in bone
		fold.seated = not fold.passive and not bone.begins_with("Sp_El_") and not bone.begins_with("Sp_Ar_")
		if row.size() > 2:
			fold.gather = row[2]
		if row.size() > 3:
			fold.load = row[3]
			fold.left = bone.ends_with("L_00")
		destination.append(fold)


func apply(p: Pose, flow := .0, delta := 1.0 / 60.0, first := false) -> void:
	if _folds.is_empty() and _dining.is_empty() and _contour.is_empty() and _relief.is_empty() and not _contact.active:
		return
	# A dive or leap can take ownership of the body in a single tick.
	# Let the long sleeve tips settle over the next six physics ticks.
	var release := 1.0 if first or delta <= 0 else 10.0 * delta
	_free = move_toward(_free, 1.0 - p.mix, release)
	_upper = move_toward(_upper, 1.0 if p.motion == Pose.Motion.EAT else 1.0 - p.mix, release)
	# Leave the resting lengths untouched when the wind drops. A seated
	# meal keeps the upper panels lightly gathered as the arms rise.
	var gather := smoothstep(.0, .13, flow)
	if p.motion == Pose.Motion.EAT:
		gather = maxf(gather, p.mix)
	var departing := p.motion == Pose.Motion.JUMP or p.motion == Pose.Motion.LEAP or p.motion == Pose.Motion.SWIM
	for fold in _folds:
		var weight := _upper if fold.seated else _free
		var bone := fold.bone
		if weight <= 0:
			# A rider can bind mid-activity. Keep passive channels in
			# the initial palette, without replacing a contact pose.
			if not p.turns.has(bone):
				p.turns[bone] = Quaternion.IDENTITY
			continue
		var turn := fold.rotation
		if weight < 1.0:
			turn = Quaternion.IDENTITY.slerp(turn, weight)
		# A takeoff snapshot already includes the fitted cuffs. Preserve
		# authored hand contacts only where a fresh cuff pose is supplied.
		if fold.passive or (bone in Pose.CUFFS and not departing):
			turn = turn * p.turns.get(bone, Quaternion.IDENTITY)
		p.turns[bone] = turn
		if not fold.shift.is_zero_approx():
			p.offsets[bone] = p.offsets.get(bone, Vector3.ZERO) + fold.shift * weight
		if fold.gather > 0.0 and gather > 0.0:
			p.gathers[bone] = p.gathers.get(bone, 1.0) * (1.0 - fold.gather * weight * gather)
	if not _contour.is_empty():
		var set_pose := p.motion == Pose.Motion.SET
		_standing = move_toward(_standing, 1.0 if set_pose else 1.0 - p.mix, release)
		# Let the front bow hang loose when the waving arm lifts.
		# At a handle the working arm crosses it at chest height.
		var slack := p.gesture_sweep
		if p.handle_reach or set_pose:
			slack = .0
		_reach = move_toward(_reach, slack, release)
		for fold in _contour:
			var weight := _standing * _reach if fold.gesture else _standing
			if weight > .0:
				# Takeoff snapshots already contain the standing fit. Only
				# a newly animated root has a fresh base rotation to layer on.
				if departing and not fold.supported:
					p.turns[fold.bone] = Quaternion.IDENTITY
				_layer(p, fold, weight, gather)
			elif not p.turns.has(fold.bone):
				p.turns[fold.bone] = Quaternion.IDENTITY
	if not _relief.is_empty():
		for fold in _relief:
			if not p.turns.has(fold.bone):
				p.turns[fold.bone] = Quaternion.IDENTITY
			if fold.load < Load.TABLE:
				var pressure := _load(p, fold, flow)
				if pressure > .0:
					_layer(p, fold, pressure)
	if _contact.active:
		_contact.apply(p, flow)
	if p.motion == Pose.Motion.EAT and not _dining.is_empty():
		var pressure := p.mix * smoothstep(.02, .78, p.effort)
		if pressure <= 0.0:
			return
		for fold in _dining:
			_layer(p, fold, pressure)


# Compose with the solved contact axes. Never replace the backrest
# offset or reset the scale already used to clear the tabletop.
func seated(p: Pose) -> void:
	if _table.is_empty() and _relief.is_empty():
		return
	var pressure := p.mix * smoothstep(.0, .60, p.effort)
	if pressure > .0:
		for fold in _table:
			_layer(p, fold, pressure)
	for fold in _relief:
		if fold.load >= Load.TABLE:
			var press := _load(p, fold, .0)
			if press > .0:
				_layer(p, fold, press)


static func _load(p: Pose, fold: Fold, flow: float) -> float:
	var weight := .0
	match fold.load:
		Load.GATE:
			weight = p.mix if p.motion == Pose.Motion.SET else .0
		Load.FINISH:
			weight = smoothstep(.02, .6, p.tape_dip)
		Load.SALUTE:
			weight = smoothstep(.0144, .396, p.arm_sweep)
		Load.EASE:
			weight = (1. - smoothstep(.01, .16, flow)) * (1. - p.mix)
		Load.PUMP, Load.BACKSWING:
			weight = smoothstep(.42, .76, flow) * (1. - p.mix)
		Load.SEATED:
			weight = smoothstep(.01, .65, p.mix)
		Load.TABLE, Load.FOLD:
			weight = p.mix * smoothstep(.03, .38, p.effort)
	# A wind-only sample has no active arm pose to press on the panel.
	if weight <= .0 or not p.turns.has(&"Arm_L" if fold.left else &"Arm_R"):
		return .0
	var arm: Vector3
	if fold.left:
		arm = p.turns.Shoulder_L * p.turns.Arm_L * Vector3.RIGHT
	else:
		arm = p.turns.Shoulder_R * p.turns.Arm_R * Vector3.LEFT
	match fold.load:
		Load.GATE:
			return weight * smoothstep(.15, .42, absf(arm.z))
		Load.SALUTE:
			return weight * smoothstep(.62, .86, -arm.y)
		Load.FINISH:
			return weight * (.92 + .08 * absf(arm.z))
		Load.EASE:
			return weight * smoothstep(.36, .73, -arm.y)
		Load.PUMP:
			return weight * smoothstep(.42, .84, absf(arm.z))
		Load.BACKSWING:
			return weight * smoothstep(.10, .32, -arm.z)
		Load.SEATED:
			return weight * (.8 + .2 * smoothstep(.05, .44, -arm.y))
		Load.FOLD:
			return weight * smoothstep(.23, .45, -arm.y)
	return weight * smoothstep(.45, .84, -arm.y)


func _layer(p: Pose, fold: Fold, weight: float, gather := 1.0) -> void:
	var bone := fold.bone
	var turn := fold.rotation
	if weight < 1.0:
		turn = Quaternion.IDENTITY.slerp(turn, weight)
	p.turns[bone] = turn * p.turns.get(bone, Quaternion.IDENTITY)
	p.offsets[bone] = p.offsets.get(bone, Vector3.ZERO) + fold.shift * weight
	if fold.gather > .0 and gather > .0:
		p.gathers[bone] = p.gathers.get(bone, 1.0) * (1.0 - fold.gather * weight * gather)
