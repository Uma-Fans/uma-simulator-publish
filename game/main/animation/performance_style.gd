## Bind once per model. Signed cues for energy, poise and the preferred
## weight-bearing side, independent of the gate number and costume.
extends RefCounted

const CUES := {
	"admire-vega": Vector3(-.81, .22, -.37),
	"agnes-digital": Vector3(.84, -.31, .27),
	"air-groove": Vector3(-.33, .83, .63),
	"calstone-light-o": Vector3(.73, .04, -.66),
	"daiwa-scarlet": Vector3(.62, .67, -.25),
	"darley-arabian": Vector3(-.39, .71, .14),
	"el-condor-pasa": Vector3(.87, .13, .81),
	"fenomeno": Vector3(-.55, .79, -.24),
	"fuji-kiseki": Vector3(.16, .88, -.70),
	"gold-ship": Vector3(.59, -.93, -.97),
	"grass-wonder": Vector3(-.43, .66, -.42),
	"happy-meek": Vector3(-.37, -.17, .82),
	"hishi-akebono": Vector3(.29, -.34, -.42),
	"hishi-amazon": Vector3(.43, -.52, .28),
	"maruzensky": Vector3(.35, .39, -.84),
	"matikane-tanhauser": Vector3(.48, -.38, -.28),
	"mayano-top-gun-halloween": Vector3(.83, -.46, -.88),
	"meisho-doto": Vector3(-.69, -.65, -.38),
	"meisho-doto-halloween": Vector3(-.69, -.65, -.38),
	"mejiro-mcqueen": Vector3(-.66, 1., .82),
	"narita-brian": Vector3(-.59, -.27, -.67),
	"narita-top-road": Vector3(.41, .21, .15),
	"oguri-cap": Vector3(-.82, -.13, .25),
	"rigantona": Vector3(-.35, .28, -.72),
	"satono-diamond": Vector3(-.19, .93, -.54),
	"seiun-sky": Vector3(-.96, -.91, .73),
	"silence-suzuka": Vector3(-.88, .52, -.19),
	"special-week": Vector3(.68, -.24, .45),
	"speed-symboli": Vector3(-.58, .72, -.45),
	"still-in-love": Vector3(-.71, .42, .27),
	"super-creek": Vector3(-.62, -.44, .57),
	"super-creek-mummy": Vector3(-.62, -.44, .57),
	"symboli-rudolf": Vector3(-.25, .96, .51),
	"taiki-shuttle": Vector3(.88, -.58, .62),
	"tamamo-cross": Vector3(.79, -.67, -.43),
	"tm-opera-o": Vector3(.72, .96, .86),
	"tokai-teio": Vector3(.95, .23, -.57),
	"twin-turbo": Vector3(.99, -.84, .41),
	"vodka": Vector3(.53, -.49, -.18),
}

var energy := 0.0
var poise := 0.0
var balance := 0.0
var breath_period := 2.8
var gate_rate := 3.7


func bind(slug: String) -> void:
	var cue: Vector3 = CUES.get(slug, Vector3.ZERO)
	energy = cue.x
	poise = cue.y
	balance = cue.z
	breath_period = 2.8 - .31 * energy + .09 * poise
	gate_rate = 3.7 + .36 * energy - .08 * poise
