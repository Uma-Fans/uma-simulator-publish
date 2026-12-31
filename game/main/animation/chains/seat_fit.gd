## Extra room for the hands on the lap. Affected roots are chosen once
## per model, then sampled on top of the moving links while sitting.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")

# Mirrored XYZ rotations (rad), fraction of the free length gathered,
# and optional shift at the fastening (mm). Fit against weighted meshes
# during both the chair transfer and the chopstick cycle in Blender.
const LAP_FOLD := {
	"admire-vega": {"Sp_So_Mantle0": Vector4(-.1649, -.1347, -.1067, .2141)},
	"agnes-digital": {"Sp_He_Hair4": Vector4(.1202, .0062, -.0507, .0846)},
	"calstone-light-o": {"Sp_He_Acc": Vector4(-.0179, -.0032, -.0287, .0053)},
	"darley-arabian": {"Sp_Hi_Ribbon0": Vector4(-.1517, .0185, .216, 0)},
	"el-condor-pasa": {"Sp_He_Hair4": Vector4(.135, .0486, -.1066, 0)},
	"fuji-kiseki": {"Sp_Wa_Jacket0": Vector4(.114, -.053, -.0449, .1196)},
	"grass-wonder": {"Sp_Ch_Ribbon1": Vector4(.067, .0041, -.0525, .2),
		"Sp_He_Hair2": Vector4(0, 0, 0, .1461)},
	"hishi-akebono": {"Sp_He_Hair3": Vector4(.081, .013, -.0203, .0102),
		"Sp_Wa_Robbon1": Vector4(-.0167, .0007, -.0183, .0631),
		"Sp_Wa_Robbon2": Vector4(-.1053, .2979, -.045, .327)},
	"hishi-amazon": {"Sp_Ch_Ribbon0_BL": Vector4(-.0086, .0051, -.0274, .0082),
		"Sp_Ch_Ribbon0_FL": Vector4(.1277, -.024, -.1697, .055)},
	"maruzensky": {"Sp_Ch_Jacket0": Vector4(.0377, .0533, -.1828, .0882),
		"Sp_Hi_Ribbon0": Vector4(-.2161, .0943, .211, .1667),
		"Sp_Hi_Ribbon1": Vector4(-.0091, .0135, -.03, 0)},
	"matikane-tanhauser": {"Sp_Ch_Mantle0": Vector4(.1129, .2086, -.1597, .0107),
		"Sp_He_Hair2": Vector4(-.12, 0, 0, 0)},
	"mayano-top-gun-halloween": {"Sp_He_Hair4": Vector4(.0353, .0019, -.0539, 0)},
	"narita-brian": {"Sp_He_Hair2": Vector4(0, 0, 0, .2087)},
	"satono-diamond": {"Sp_Ch_Ribbon0_F": Vector4(.082, -.0075, -.0383, .1371),
		"Sp_He_Acc": Vector4(.1028, -.0038, -.1233, .0094)},
	"silence-suzuka": {"Sp_He_Hair2": Vector4(-.0037, 0, 0, .1394)},
	"speed-symboli": {"Sp_Si_Jacket0": Vector4(.2146, -.0345, -.0136, .0055)},
	"still-in-love": {"Sp_He_Hair4": Vector4(.0041, .0002, -.0234, 0)},
	"super-creek": {"Sp_Hi_Ribbon0": Vector4(-.3408, .2231, -.24, .327)},
	"super-creek-mummy": {"Sp_Hi_Ribbon0": Vector4(.2348, .2011, .2599, .1506)},
	"symboli-rudolf": {"Sp_Sh_Mantle0": Vector4(.2045, .138, -.1237, 0)},
	"tamamo-cross": {"Sp_Si_Jacket0": Vector4(.216, -.1086, -.228, 0)},
	"tm-opera-o": {"Sp_Ch_Mantle0": Vector4(.1373, .0677, .1937, .1467)},
	"tokai-teio": {"Sp_So_Mantle0_F": Vector4(-.0075, .062, .1559, .0502)},
	"twin-turbo": {"Sp_He_Hair2": Vector4(0, 0, 0, .142)},
	"vodka": {"Sp_Si_Jacket0": Vector4(-.2131, -.2251, -.2162, .2077)},
}
const LAP_OFFSET := {
	"admire-vega": {"Sp_So_Mantle0": Vector3(-12.0, 12.22, .42)},
	"darley-arabian": {"Sp_Hi_Ribbon0": Vector3(29.01, 2.62, 6.43)},
	"hishi-akebono": {"Sp_Wa_Robbon1": Vector3(-3.23, .71, -.64),
		"Sp_Wa_Robbon2": Vector3(-13.88, 19.53, -19.0)},
	"maruzensky": {"Sp_Hi_Ribbon0": Vector3(18.1, 13.8, -8.46),
		"Sp_Hi_Ribbon1": Vector3(-1.2, -1.5, -1.28)},
	"matikane-tanhauser": {"Sp_Ch_Mantle0": Vector3(-11.3, -3.35, -.2)},
	"speed-symboli": {"Sp_Si_Jacket0": Vector3(-2.7, -8.75, -3.97)},
	"super-creek": {"Sp_Hi_Ribbon0": Vector3(-13.85, 21.45, -18.35)},
	"super-creek-mummy": {"Sp_Hi_Ribbon0": Vector3(45.0, 21.15, -19.0)},
	"tamamo-cross": {"Sp_Si_Jacket0": Vector3(-16.0, -13.3, -14.5)},
	"tm-opera-o": {"Sp_Ch_Mantle0": Vector3(-6.49, 15.29, -.12)},
	"vodka": {"Sp_Si_Jacket0": Vector3(-15.94, 13.62, -4.02)},
}

# Asymmetric reaches need independent left and right anchors.
const READING := {
	"admire-vega": {
		&"Sp_So_Mantle0_FLL_00": [Vector3(-0.1245, -0.0476, 0.1678)],
		&"Sp_So_Mantle0_FL_00": [Vector3(-0.1137, -0.1008, 0.1556), 0.0344, Vector3(-10.71, 5.01, 14.58)],
	},
	"agnes-digital": {
		&"Sp_Si_Jacket0_FL_00": [Vector3(0.1147, 0.0664, 0.0148)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(-0.3588, 0.3242, 0.3076), 0.4300, Vector3(16.93, -27.51, 30.00)],
	},
	"air-groove": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-0.0920, 0.0798, 0.2822), 0.2033, Vector3(-7.44, 15.34, -7.61)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(0.0239, -0.1523, -0.1524), 0.4900, Vector3(-0.16, 29.84, 26.55)],
	},
	"calstone-light-o": {
		&"Sp_Ch_Ribbon1_L_00": [Vector3(0.4517, 0.2866, 0.0315), 0.1365, Vector3(2.23, 16.01, -9.26)],
		&"Sp_Ch_Ribbon1_R_00": [Vector3(0.3617, 0.4232, 0.1668), 0.3925, Vector3(-10.93, 7.22, -4.44)],
		&"Sp_He_Hair2_L_00": [Vector3(0.2529, 0.0746, -0.0057)],
		&"Sp_He_Hair2_R_00": [Vector3(0.2939, 0.1236, -0.1073), 0.0889, Vector3(3.51, 1.96, -6.98)],
		&"Sp_He_Hair4_L_00": [Vector3(0.0964, 0.0844, -0.0505)],
	},
	"daiwa-scarlet": {
		&"Sp_He_Hair4_L_00": [Vector3(0.1265, 0.1069, 0.0187)],
	},
	"darley-arabian": {
		&"Sp_He_Hair2_L_00": [Vector3(0.0860, -0.0011, 0.1256)],
		&"Sp_He_Hair2_R_00": [Vector3(-0.2383, -0.0848, 0.1818), 0.0937, Vector3(-9.01, 2.28, -6.11)],
	},
	"el-condor-pasa": {
		&"Sp_He_Hair4_L_00": [Vector3(0.1032, -0.0063, -0.0927)],
	},
	"fenomeno": {
		&"Sp_Hi_Jacket0_FR_00": [Vector3(0.0359, -0.0133, 0.1992), 0.0018, Vector3(2.83, -10.41, 10.95)],
		&"Sp_Hi_Jacket0_R_00": [Vector3(0.2790, -0.1383, -0.2389)],
	},
	"fuji-kiseki": {
		&"Sp_Wa_Jacket0_FL_00": [Vector3(-0.2479, 0.0495, 0.1319), 0.0396, Vector3(0.35, 7.34, 0.19)],
		&"Sp_Wa_Jacket0_FRR_00": [Vector3(0.4086, 0.5407, 0.2423), 0.2915, Vector3(-9.06, -20.20, -6.00), Vector3(8.53, 32.24, -23.11)],
		&"Sp_Wa_Jacket0_FR_00": [Vector3(0.2453, 0.4911, 0.5232), 0.4900, Vector3(17.98, -25.00, 11.00), Vector3(14.87, 33.17, -25.81)],
		&"Sp_Wa_Jacket0_R_00": [Vector3(0.0884, 0.0010, -0.0257)],
	},
	"grass-wonder": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-0.2779, 0.1302, 0.3312), 0.1368, Vector3(22.71, 12.04, -28.07)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(0.2397, -0.1747, -0.3001), 0.4300, Vector3(28.54, -30.00, -11.54)],
		&"Sp_Ch_Ribbon1_L_00": [Vector3(0.4985, -0.2473, 0.4500), 0.1840, Vector3(23.43, -10.25, -23.83)],
		&"Sp_Ch_Ribbon1_R_00": [Vector3(-0.4659, -0.1942, 0.7200), 0.3958, Vector3(29.96, -30.00, -21.92)],
		&"Sp_He_Hair2_R_00": [Vector3(0.2390, -0.0695, 0.2482), 0.2244, Vector3(10.57, -2.75, 9.31)],
	},
	"hishi-akebono": {
		&"Sp_He_Hair3_L_00": [Vector3(0.1075, 0.0129, 0.0064)],
	},
	"hishi-amazon": {
		&"Sp_Ch_Ribbon0_FL_00": [Vector3(0.1825, 0.0161, -0.1900), 0.1183, Vector3(-7.75, -2.15, -5.52)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-0.4645, 0.0754, -0.2481), 0.1538, Vector3(6.47, 12.64, -8.99)],
		&"Sp_He_Hair2_R_00": [Vector3(0.0460, 0.0832, 0.0587)],
		&"Sp_He_Hair4_L_00": [Vector3(0.0184, 0.0027, 0.0623)],
	},
	"maruzensky": {
		&"Sp_Ch_Jacket0_R_00": [Vector3(0.1889, 0.0823, 0.2279), 0.2090, Vector3(8.00, 25.38, -25.96)],
		&"Sp_Ch_Ribbon0_F_00": [Vector3(0.0677, -0.1538, 0.1511), 0.3804, Vector3(-30.00, 16.05, -26.60)],
		&"Sp_Ch_Ribbon0_L_00": [Vector3(0.2281, 0.4448, 0.4693), 0.2146, Vector3(3.72, -14.96, -30.00)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-0.1211, -0.2151, -0.0499), 0.3281, Vector3(2.10, -29.87, 30.00)],
		&"Sp_He_Hair4_L_00": [Vector3(0.0983, 0.0757, -0.1161)],
	},
	"matikane-tanhauser": {
		&"Sp_Ch_Mantle0_BR_00": [Vector3(0.4624, -0.2455, -0.1311), 0.1742, Vector3(-4.95, -11.63, -13.41)],
		&"Sp_Ch_Mantle0_R_00": [Vector3(0.7254, 0.2730, 0.7400), 0.4061, Vector3(6.08, -34.79, -34.98)],
		&"Sp_Ch_Ribbon0_F_00": [Vector3(-0.1336, 0.1984, -0.0588)],
		&"Sp_He_Hair2_L_00": [Vector3(-0.1904, -0.0110, -0.1478), 0.1275, Vector3(-0.95, 0.68, 7.89)],
		&"Sp_He_Hair2_R_00": [Vector3(-0.2110, 0.1032, 0.2388), 0.1763, Vector3(5.89, 9.82, -0.39)],
	},
	"mayano-top-gun-halloween": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(0.2980, 0.4283, 0.3354), 0.1301, Vector3(7.31, 8.43, 7.78)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(0.3159, -0.1145, -0.3575), 0.2781, Vector3(17.57, 17.46, -14.38)],
		&"Sp_He_Hair2_L_00": [Vector3(0.0404, -0.0254, 0.2417)],
		&"Sp_He_Hair2_R_00": [Vector3(-0.0232, 0.1851, 0.1015), 0.1317, Vector3(6.13, 8.71, -10.80)],
	},
	"meisho-doto": {
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-0.2135, -0.0349, -0.0043), 0.0373, Vector3(5.20, 9.21, -4.61)],
	},
	"mejiro-mcqueen": {
		&"Sp_He_Hair2_R_00": [Vector3(0.1257, 0.0966, 0.0809)],
	},
	"narita-brian": {
		&"Sp_He_Hair2_R_00": [Vector3(0.1283, -0.0459, 0.1471), 0.1098, Vector3(7.02, 3.39, -5.86)],
	},
	"narita-top-road": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(-0.1268, 0.1601, 0.0505)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-0.3401, -0.0308, -0.1507), 0.1413, Vector3(-4.38, -1.48, 8.48)],
	},
	"oguri-cap": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(0.4534, -0.1997, 0.1668), 0.1932, Vector3(22.27, -27.76, -30.00)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(0.3117, -0.3718, 0.0273), 0.4900, Vector3(-11.35, -34.00, 5.87)],
	},
	"rigantona": {
		&"Sp_He_Hair4_C_00": [Vector3(-0.0708, -0.0268, -0.0902)],
	},
	"satono-diamond": {
		&"Sp_Ch_Ribbon0_F_00": [Vector3(0.0397, 0.0801, -0.0494), 0.4300, Vector3(-15.81, 30.00, -24.04)],
		&"Sp_He_Hair4_L_00": [Vector3(0.0741, 0.0585, 0.0029)],
	},
	"seiun-sky": {
		&"Sp_Ch_Ribbon0_R_00": [Vector3(-0.0095, -0.1055, 0.1046), 0.2160, Vector3(18.43, 19.74, -6.70)],
	},
	"silence-suzuka": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(0.0867, -0.0067, 0.2453), 0.0271, Vector3(-6.17, 5.84, -6.44)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(0.0258, 0.0395, 0.1683), 0.1678, Vector3(3.91, 9.78, -12.44)],
		&"Sp_He_Hair2_R_00": [Vector3(0.1313, -0.1124, -0.1092)],
	},
	"special-week": {
		&"Sp_Ch_Jacket0_FL_00": [Vector3(0.0962, -0.1358, -0.1756), 0.1450, Vector3(-5.54, 4.14, -10.87)],
		&"Sp_Ch_Jacket0_FRR_00": [Vector3(-0.0615, -0.3065, -0.2984), 0.2384, Vector3(-0.35, 12.18, -20.10)],
		&"Sp_Ch_Jacket0_FR_00": [Vector3(0.5903, -0.0335, -0.1426), 0.4300, Vector3(10.22, 18.86, -20.98)],
	},
	"speed-symboli": {
		&"Sp_He_Hair2_R_00": [Vector3(0.0712, -0.0991, 0.0162)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(-0.4310, -0.0268, 0.0098), 0.3498, Vector3(-3.70, -45.00, 31.00)],
		&"Sp_Si_Jacket0_R_00": [Vector3(0.3157, -0.0956, 0.1219), 0.0639, Vector3(8.77, -0.71, -10.59)],
	},
	"still-in-love": {
		&"Sp_He_Hair4_L_00": [Vector3(-0.0268, -0.0494, -0.1380)],
		&"Sp_Si_Ribbon0_FL_00": [Vector3(-0.0485, 0.0775, 0.3191), 0.0883, Vector3(8.48, 2.46, -8.66)],
		&"Sp_Si_Ribbon0_FR_00": [Vector3(-0.2609, 0.0748, 0.0095), 0.0687, Vector3(-4.78, -17.08, 19.26)],
	},
	"taiki-shuttle": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(0.0820, 0.4103, 0.3818), 0.3799, Vector3(13.62, 16.38, -18.13)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(0.1267, -0.2126, -0.2082), 0.4300, Vector3(-23.43, 30.00, -12.12)],
	},
	"tamamo-cross": {
		&"Sp_He_Hair4_L_00": [Vector3(0.0526, 0.0033, 0.0420)],
		&"Sp_Si_Jacket0_BR_00": [Vector3(-0.0286, 0, 0), 0.0728, Vector3(6.24, -3.38, -1.04)],
		&"Sp_Si_Jacket0_R_00": [Vector3(-0.077, 0, 0), 0.196, Vector3(16.8, -9.1, -2.8)],
		&"Sp_Si_Jacket0_FRR_00": [Vector3(-0.11, 0, 0), 0.28, Vector3(24, -13, -4)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(-0.0913, 0, 0), 0.2324, Vector3(19.92, -10.79, -3.32)],
		&"Sp_Si_Jacket0_FL_00": [Vector3(-0.0495, 0, 0), 0.126, Vector3(10.8, -5.85, -1.8)],
		&"Sp_Si_Jacket0_FLL_00": [Vector3(.0, .025, -.022), .075, Vector3(-5, -5, 2)],
	},
	"tm-opera-o": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(0.0968, 0.1865, 0.3014), 0.1472, Vector3(1.73, 10.79, 1.18)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(0.4284, -0.2557, 0.2275), 0.2625, Vector3(7.24, 9.34, -11.00)],
		&"Sp_Ch_Ribbon1_L_00": [Vector3(-0.0503, 0.1117, -0.1287), 0.0438, Vector3(-4.74, -6.18, -8.15)],
		&"Sp_Ch_Ribbon1_R_00": [Vector3(0.3119, -0.2306, -0.0424), 0.2402, Vector3(-12.29, 16.26, -13.83)],
	},
	"tokai-teio": {
		&"Sp_Ch_Ribbon0_F_00": [Vector3(-0.3444, -0.2734, -0.0525), 0.2039, Vector3(-10.78, -8.80, -13.80)],
		&"Sp_So_Mantle0_FR_00": [Vector3(-0.1347, 0.0139, -0.0231), 0.0885, Vector3(-2.20, 9.61, -5.97)],
	},
	"twin-turbo": {
		&"Sp_He_Hair2_L_00": [Vector3(0.0287, -0.0109, 0.1416), 0.1424, Vector3(-1.61, -6.49, -7.65)],
		&"Sp_He_Hair2_R_00": [Vector3(0.1401, 0.1647, 0.1986), 0.0441, Vector3(-3.76, 2.91, -8.30)],
		&"Sp_He_Hair4_L_00": [Vector3(0.0410, 0.0233, -0.1048)],
		&"Sp_Hi_MSkirt0_FRR_00": [Vector3(0.0000, 0.0000, 0.0000), 0.0000, Vector3(10.00, -5.00, 4.00)],
	},
	"vodka": {
		&"Sp_Ch_Ribbon0_L_00": [Vector3(0.2567, 0.2746, 0.1041), 0.1339, Vector3(-7.00, 7.83, -4.85)],
		&"Sp_Ch_Ribbon0_R_00": [Vector3(0.1660, 0.0851, 0.1527), 0.1071, Vector3(1.89, 2.36, -6.84)],
		&"Sp_Si_Jacket0_FL_00": [Vector3(-0.0790, -0.0092, 0.2468), 0.0252, Vector3(6.11, 4.95, 1.18)],
		&"Sp_Si_Jacket0_FR_00": [Vector3(0.4674, 0.3150, -0.0083), 0.4300, Vector3(15.32, -30.00, -30.00)],
		&"Sp_Si_Jacket0_R_00": [Vector3(0.1507, -0.0872, -0.1457)],
	},
}

const LYING := {
	"admire-vega": {
		&"Sp_He_Hair4_C_00": [Vector3(0.1479, 0.1631, -0.1229), 0.1415, Vector3(0.12, 0.30, -5.58)],
		&"Sp_So_Mantle0_FLL_00": [Vector3(-0.1077, -0.4546, 0.5871), 0.1394, Vector3(0.27, 17.05, 9.26)],
		&"Sp_So_Mantle0_L_00": [Vector3(-0.3120, 0.2642, -0.7200), 0.4300, Vector3(-30.00, -19.11, -19.79)],
	},
	"agnes-digital": {
		&"Sp_He_Hair3_R_00": [Vector3(0.1145, -0.0304, 0.0563)],
	},
	"calstone-light-o": {
		&"Sp_He_Hair4_C_00": [Vector3(-0.0123, -0.0529, 0.1481)],
		&"Sp_He_Hair4_L_00": [Vector3(0.1254, -0.0647, -0.0567)],
		&"Sp_He_Hair4_R_00": [Vector3(0.0357, -0.1246, 0.1675)],
	},
	"darley-arabian": {
		&"Sp_Hi_Ribbon0_L_00": [Vector3(-0.1124, 0.0264, -0.1118)],
		&"Sp_Hi_Ribbon0_R_00": [Vector3(0.1330, -0.1539, -0.2219), 0.1598, Vector3(-7.35, 5.99, -2.00)],
	},
	"fenomeno": {
		&"Sp_He_Hair4_R_00": [Vector3(-0.0636, -0.0460, -0.1859)],
		&"Sp_He_Hair5_R_00": [Vector3(-0.0233, -0.0289, 0.1226)],
	},
	"fuji-kiseki": {
		&"Sp_Wa_Jacket0_FR_00": [Vector3.ZERO, 0, Vector3(.92, .36, -1.06)],
	},
	"grass-wonder": {
		&"Sp_Ch_Ribbon1_L_00": [Vector3(0.4047, -0.1510, -0.1252), 0.0017, Vector3(-3.91, 6.26, -16.15)],
		&"Sp_Ch_Ribbon1_R_00": [Vector3(0.3046, -0.0942, -0.2311), 0.1692, Vector3(-12.15, 1.87, -5.73)],
	},
	"hishi-akebono": {
		&"Sp_Wa_Robbon2_L_00": [Vector3(0.1168, 0.1007, -0.1145)],
	},
	"hishi-amazon": {
		&"Sp_He_Hair4_R_00": [Vector3(0.0352, -0.1285, 0.2027), 0.0123, Vector3(8.58, 1.82, -7.94)],
	},
	"matikane-tanhauser": {
		&"Sp_He_Hair4_R_00": [Vector3(0.0903, -0.0918, 0.1987), 0, Vector3(.92, .36, -1.06)],
		&"Sp_He_Ribbon0_L_00": [Vector3(-0.0749, -0.0271, 0.0701)],
		&"Sp_He_Ribbon0_R_00": [Vector3(0.1144, -0.0257, 0.1065)],
	},
	"oguri-cap": {
		&"Sp_He_Hair4_L_00": [Vector3(-0.0237, -0.0838, 0.1253), 0, Vector3(11.48, 7.23, -10.41)],
		&"Sp_He_Hair4_R_00": [Vector3(0.0557, -0.0274, 0.1432)],
	},
	"satono-diamond": {
		&"Sp_He_Hair4_C_00": [Vector3(0.1164, 0.0455, 0.0546)],
		&"Sp_He_Hair4_L_00": [Vector3(0.0736, 0.0781, 0.0881)],
		&"Sp_He_Hair4_R_00": [Vector3(0.0788, -0.1795, 0.2141)],
	},
	"speed-symboli": {
		&"Sp_He_Hair4_C_00": [Vector3(0.1371, -0.0043, 0.0724)],
		&"Sp_He_Hair4_L_00": [Vector3(0.0732, -0.0092, 0.1510), 0, Vector3(-.66, .67, -.47)],
	},
	"super-creek": {
		&"Sp_Hi_Ribbon0_L_00": [Vector3(0.1677, -0.0076, 0.3545), 0.1111, Vector3(4.04, -3.67, 14.03)],
		&"Sp_Hi_Ribbon0_R_00": [Vector3(0.2091, 0.1996, -0.1893), 0.1667, Vector3(-6.80, 10.86, -11.62)],
	},
	"super-creek-mummy": {
		&"Sp_Hi_Ribbon0_BL_00": [Vector3(0.1375, 0.0973, -0.1035), 0.1201, Vector3(5.62, 6.44, 8.72)],
	},
	"symboli-rudolf": {
		&"Sp_He_Hair4_L_00": [Vector3(0.0797, 0.0706, -0.0608)],
		&"Sp_He_Hair4_R_00": [Vector3(0.1061, -0.1708, -0.0231)],
	},
	"tamamo-cross": {
		&"Sp_He_Hair4_L_00": [Vector3(0.0328, 0.0330, 0.0908), 0, Vector3(-.66, .67, -.47)],
		&"Sp_He_Ribbon0_L_00": [Vector3(0.0948, 0.0613, 0.0871)],
		&"Sp_He_Ribbon0_R_00": [Vector3(-0.0142, 0.0472, 0.1043)],
	},
	"tm-opera-o": {
		&"Sp_Ch_Mantle0_L_00": [Vector3(0.0937, -0.0597, -0.0919)],
		&"Sp_Ch_Mantle0_R_00": [Vector3(-0.0225, -0.0667, 0.0515)],
	},
	"twin-turbo": {
		&"Sp_He_Hair4_L_00": [Vector3(0.0919, -0.0270, -0.0594)],
		&"Sp_He_Hair4_R_00": [Vector3(0.0481, 0.0170, 0.0464)],
	},
}

const BEDSIDE := {
	"admire-vega": {
		&"Sp_So_Mantle0_FLL_00": [Vector3(-0.0715, -0.1000, 0.0941)],
		&"Sp_So_Mantle0_L_00": [Vector3(0.2212, 0.1455, 0.3174), 0.2022, Vector3(9.27, 9.70, 14.06)],
	},
	"darley-arabian": {
		&"Sp_Hi_Ribbon0_L_00": [Vector3(-0.0719, 0.1233, -0.0908), 0.1076, Vector3(-3.75, 0.05, -9.63)],
		&"Sp_Hi_Ribbon0_R_00": [Vector3(-0.0835, -0.1228, 0.1978), 0.0384, Vector3(4.81, -6.48, -7.66)],
	},
	"fenomeno": {
		&"Sp_Hi_Jacket0_BR_00": [Vector3(0.1496, -0.1330, 0.1928), 0.0764, Vector3(4.15, -1.54, -8.08)],
		&"Sp_Hi_Jacket0_FR_00": [Vector3(-0.1009, 0.1916, 0.0368)],
		&"Sp_Hi_Jacket0_R_00": [Vector3(0.3348, -0.0191, 0.3762), 0.0914, Vector3(12.44, -11.89, -7.31)],
		&"Sp_Hi_Jacket1_BL_00": [Vector3(-0.0163, -0.0416, -0.0603)],
		&"Sp_Hi_Jacket1_L_00": [Vector3(0.0282, -0.0666, -0.1256), 0.0971, Vector3(-4.66, -5.90, -4.27)],
	},
	"maruzensky": {
		&"Sp_Hi_Ribbon1_L_00": [Vector3(0.1130, 0.0871, -0.0991)],
		&"Sp_Hi_Ribbon1_R_00": [Vector3(-0.0256, -0.0129, -0.0829), 0.1025, Vector3(5.22, -4.42, -2.03)],
	},
	"speed-symboli": {
		&"Sp_Si_Jacket0_L_00": [Vector3(-0.1091, 0.0518, -0.1403), 0.1466, Vector3(-3.50, -7.24, 7.76)],
		&"Sp_Si_Jacket0_R_00": [Vector3(-0.1553, 0.1432, 0.2132), 0.0333, Vector3(2.79, -2.96, 6.61)],
	},
	"vodka": {
		&"Sp_Si_Jacket0_BL_00": [Vector3(0.0276, 0.0341, 0.0550), 0.0795, Vector3(-4.48, 0.66, -5.84)],
		&"Sp_Si_Jacket0_BR_00": [Vector3(0.1166, -0.0765, 0.0584), 0.0957, Vector3(2.64, 3.40, -4.01)],
		&"Sp_Si_Jacket0_L_00": [Vector3(-0.2777, -0.0858, -0.2086), 0.0916, Vector3(-5.97, -0.51, 11.48)],
		&"Sp_Si_Jacket0_R_00": [Vector3(-0.0519, 0.1619, 0.1627), 0.1372, Vector3(8.86, 10.84, .22)],
	},
}

# When stepping between the table and chair, roll the inner sleeve
# out of the ribs. Release before extending the palm over the tray.
const TRANSFERS := {
	"air-groove": {
		&"Sp_Ao_Sleeve1_L_00": [Vector3(.113, -.041, -.032), .025, Vector3(.05, .11, .33)],
	},
}

# Only the free panels move. Angles, gather fraction and parent-space
# offsets (mm) were measured on the garment against the moving chair,
# tabletop, tray and the wearer's own chest in the same take.
const CHAIR_FOLD := {
	"satono-diamond": {
		&"Sp_El_Sleeve0_L_00": [Vector3(0.234, 0.174, 1.141), 0, Vector3(-8.0, 3.5, -4.5)],
		&"Sp_El_Sleeve0_R_00": [Vector3(0.494, 0.800, -0.952), 0.66, Vector3(104.2, 49.1, 26.5)],
	},
	"el-condor-pasa": {
		&"Sp_El_Sleeve0_R_00": [Vector3(-0.303, -0.299, -0.350), 0.380, Vector3(22.0, 22.0, -17.9)],
		&"Sp_El_Sleeve1_R_00": [Vector3(0.142, -0.062, -0.168), 0.366, Vector3(-6.7, 22.0, -11.6)],
		&"Sp_El_Sleeve0_L_00": [Vector3(0.349, 0.220, -0.350), 0.18, Vector3(-3.0, -4.1, -3.4)],
		&"Sp_El_Sleeve1_L_00": [Vector3(0.167, 0.166, -0.048), 0.12, Vector3(2, -11.6, -8.6)],
	},
	"oguri-cap": {
		&"Sp_Ar_Sleeve0_R_00": [Vector3.ZERO, .42, Vector3(7, 0, 0)],
		&"Sp_Ar_Sleeve0_L_00": [Vector3.ZERO, .53, Vector3(-11, 0, 0)],
	},
	"seiun-sky": {
		&"Sp_El_Sleeve0_R_00": [Vector3.ZERO, .39, Vector3(15, 0, 0)],
		&"Sp_El_Sleeve1_R_00": [Vector3.ZERO, .39, Vector3(15, 0, 0)],
	},
	"matikane-tanhauser": {
		&"Sp_Ch_Mantle0_L_00": [Vector3.ZERO, .0, Vector3(26.0, 10.0, 12.0)],
		&"Sp_Ch_Mantle0_BR_00": [Vector3(.14, 0, 0), .08, Vector3.ZERO],
		&"Sp_Ch_Mantle0_R_00": [Vector3(.14, 0, 0), .08, Vector3.ZERO],
	},
}
const SHOULDER_PANELS := {
	&"Sp_Ao_Sleeve0_L_00": [Vector3(-0.377, -0.628, -0.248), 0.017, Vector3(-0.6, -0.5, 0.1)],
	&"Sp_Ao_Sleeve0_R_00": [Vector3(0.090, 0.589, 0.077), 0.281, Vector3(-11.4, 15.0, -2.9)],
	&"Sp_Ao_Sleeve1_L_00": [Vector3(0.279, 0.329, 0.421), 0, Vector3(1.6, 0.4, -2.5)],
	&"Sp_Ao_Sleeve1_R_00": [Vector3(-0.069, 0.386, 0.072), .60, Vector3(2.8, 8.0, 2.7)],
}
const BOOTH_CAPE := {
	&"Sp_Ch_Mantle0_B_00": [Vector3(0.331, 0.302, -0.072), 0.007, Vector3(-18.0, -18.0, -8.7)],
}

var _transfer: Dictionary
var _support_fit: Dictionary
var _slug := ""
var _folds: Dictionary[StringName, Vector4] = {}
var _moves: Dictionary[StringName, Vector3] = {}
var _books: Dictionary
var _bed: Dictionary
var _bedside: Dictionary


func bind(p: Pose, slug: String) -> void:
	_support_fit = CHAIR_FOLD.get(slug, {})
	_slug = slug
	_transfer = TRANSFERS.get(slug, {})
	_books = READING.get(slug, {})
	_bed = LYING.get(slug, {})
	_bedside = BEDSIDE.get(slug, {})
	_folds.clear()
	_moves.clear()
	if not LAP_FOLD.has(slug):
		return
	var folds: Dictionary = LAP_FOLD[slug]
	var shifts: Dictionary = LAP_OFFSET.get(slug, {})
	for name in p.rest:
		if not name.ends_with("_00"):
			continue
		for prefix in folds:
			if not name.begins_with(prefix):
				continue
			var side := 1.0 if p.rest[name].x >= 0 else -1.0
			var v: Vector4 = folds[prefix]
			_folds[name] = Vector4(v.x, side * v.y, side * v.z, v.w)
			if shifts.has(prefix):
				_moves[name] = shifts[prefix] * Vector3(side, 1, 1) * .001
			break


func apply(p: Pose, near: float) -> void:
	if not _transfer.is_empty():
		_fold(p, _transfer, smoothstep(.0, .58, p.mix) * (1.0 - smoothstep(.0, .28, p.effort)))
	if _slug == "air-groove":
		# Roll the free ends as the shoulders drop. Only a tall booth
		# intercepts the centre cape above the usual backrest rail.
		var lower_arm := near * smoothstep(.03, .36, p.effort)
		_fold(p, SHOULDER_PANELS, lower_arm)
		_fold(p, BOOTH_CAPE, lower_arm * smoothstep(1.2, 1.6, p.seat_back.x))
	elif not _support_fit.is_empty():
		_chair(p, near)
	if _folds.is_empty():
		return
	var prepare := smoothstep(.0, .245, p.effort)
	var lower := smoothstep(.04, .61, p.effort)
	# Belt ribbons have to clear the stepping thigh on the way in.
	var close := smoothstep(.24, .82, near)
	var walking := close * (1.0 - p.effort)
	for name in _folds:
		if not p.turns.has(name):
			continue
		var amount := prepare if _moves.has(name) else lower
		if name.begins_with("Sp_Hi_Ribbon1"):
			amount = close
		elif name.begins_with("Sp_Hi_Ribbon0") or name.begins_with("Sp_Wa_Robbon"):
			amount = walking
		if amount <= 0:
			continue
		var v := _folds[name] * amount
		if v.w > 0:
			p.gathers[name] = p.gathers.get(name, 1.0) * (1.0 - v.w)
		if _moves.has(name):
			p.offsets[name] = p.offsets.get(name, Vector3.ZERO) + _moves[name] * amount
		p.turns[name] = Quaternion.from_euler(Vector3(v.x, v.y, v.z)) * p.turns[name]


func _chair(p: Pose, near: float) -> void:
	match _slug:
		"satono-diamond":
			var seated := smoothstep(.34, .81, p.effort)
			_fold(p, _support_fit, near * (1.0 - seated))
			if seated > 0 and p.motion == Pose.Motion.EAT:
				_closed_cuffs(p, seated)
		"oguri-cap", "matikane-tanhauser":
			# Let go before the seated lap fit takes over.
			_fold(p, _support_fit, near * (1.0 - smoothstep(.20, .58, p.effort)))
		"seiun-sky":
			var counter := smoothstep(.52, .65, p.support_height)
			_fold(p, _support_fit, counter * smoothstep(.43, .78, p.effort))
		_:
			_fold(p, _support_fit, near)


# The closed frill is the visible hand on this rig. Keep its face over
# the grip instead of pulling it behind the wrist to clear the sticks.
# All offsets are in elbow space. The grip and the arm IK stay fixed.
func _closed_cuffs(p: Pose, seated: float) -> void:
	var left := &"Sp_El_Sleeve0_L_00"
	if p.turns.has(left):
		p.offsets[left] = p.offsets.get(left, Vector3.ZERO) + Vector3(-.048, .005, 0) * seated
	var sleeve := &"Sp_El_Sleeve0_R_00"
	if not p.turns.has(sleeve):
		return
	var grip := p.rest.Wrist_R - p.rest[sleeve] + p.turns.Wrist_R * (p.rest.Hand_Attach_R - p.rest.Wrist_R)
	var chest := p.turns.Hip * p.turns.Waist * p.turns.Spine * p.turns.Chest
	var shoulder := chest * p.turns.Shoulder_R
	var arm := shoulder * p.turns.Arm_R
	var elbow := arm * p.turns.Elbow_R
	var reach := chest * (p.rest.Shoulder_R - p.rest.Chest) + shoulder * (p.rest.Arm_R - p.rest.Shoulder_R)
	reach += arm * (p.rest.Elbow_R - p.rest.Arm_R) + elbow * (p.rest.Wrist_R - p.rest.Elbow_R)
	# Brush the outside edge past the ribs, then settle on the grip.
	var inward := 1.0 - smoothstep(.11, .15, reach.z)
	var shift := grip + Vector3(.083, .030, .006) + elbow.inverse() * Vector3(-.024 * inward, .016, 0)
	p.gathers[sleeve] = p.gathers.get(sleeve, 1.0) * (1.0 - .652 * seated)
	p.offsets[sleeve] = p.offsets.get(sleeve, Vector3.ZERO) + shift * seated


# In a narrow reach the forearm can cross the bow before the book clears
# its shelf. Fit only the affected roots after wind or mattress draping.
# Rotation in parent rest axes, fraction gathered, optional shift in mm.
func reading(p: Pose) -> void:
	_fold(p, _books, minf(1.0, 1.6 * p.mix))


func bed(p: Pose, near: float) -> void:
	# The bolster already displaces the coat during the last steps
	# to the bed, before the seated pose starts blending in.
	var approach := smoothstep(0, .44, near) * (1.0 - smoothstep(.19, .57, p.mix))
	_fold(p, _bedside, approach)
	_fold(p, _bed, minf(1.0, 1.6 * p.mix))


func _fold(p: Pose, fit: Dictionary, amount: float) -> void:
	if amount <= 0:
		return
	for bone: StringName in fit:
		if not p.turns.has(bone):
			continue
		var row: Array = fit[bone]
		var turn: Vector3 = row[0]
		p.turns[bone] = Quaternion.from_euler(turn * amount) * p.turns[bone]
		if row.size() > 1:
			p.gathers[bone] = p.gathers.get(bone, 1.0) * (1.0 - row[1] * amount)
			var offset: Vector3 = row[2] * amount
			if row.size() > 3:
				# Sweep a low front corner over the leading thigh while
				# the jacket is still gathering, with zero end velocity.
				var u := clampf(p.mix / .51, 0, 1)
				var arc := 4.0 * u * (1.0 - u)
				offset += row[3] * (arc * arc)
			p.offsets[bone] = p.offsets.get(bone, Vector3.ZERO) + offset * .001
