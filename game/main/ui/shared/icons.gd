extends RefCounted

const Style := preload("res://game/main/ui/shared/style.gd")
const CREST := preload("res://art/ui/icons/academy.svg")
const HOME := preload("res://art/ui/icons/overview.svg")
const SKILLS := preload("res://art/ui/icons/skills.svg")
const RUNNERS := preload("res://art/ui/icons/runners.svg")
const CUP := preload("res://art/ui/icons/races.svg")
const BOOK := preload("res://art/ui/icons/records.svg")
const SHOE := preload("res://art/ui/icons/sprint.svg")
const SPORTS := {
	"Sprint": SHOE,
	"Swimming": preload("res://art/ui/icons/swimming.svg"),
	"Cycling": preload("res://art/ui/icons/cycling.svg"),
	"Football": preload("res://art/ui/icons/football.svg"),
	"Study": preload("res://art/ui/icons/study.svg"),
}

const RAIN_CLOUD := '<path d="M16 37C1 37 0 17 15 16C20-1 45 0 49 18C64 18 64 37 49 37Z" fill="#abddff" stroke="#447dbf" stroke-width="4"/><path d="M22 18Q25 11 33 11" fill="none" stroke="white" stroke-width="4" stroke-linecap="round"/>'
const MARKS := {
	"cloudy": '<g transform="translate(0 9)">' + RAIN_CLOUD + '</g>',
	"rain": RAIN_CLOUD + '<path d="M20 44L14 55M35 45L28 59M50 44L44 55" stroke="#178bde" stroke-width="6" stroke-linecap="round"/>',
	"snow": '<path d="M32 5V59M9 19L55 45M9 45L55 19M23 10L32 18L41 10M23 54L32 46L41 54M9 29L20 25L17 14M9 35L20 39L17 50M55 29L44 25L47 14M55 35L44 39L47 50" stroke="#319dda" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/><circle cx="32" cy="32" r="7" fill="#cffaff" stroke="#5887cc" stroke-width="3"/>',
	"dining": '<g fill="none" stroke="#ed8124" stroke-width="7" stroke-linecap="round"><path d="M9 7V23Q19 34 29 23V7M19 7V57M49 30V57"/></g><ellipse cx="49" cy="19" rx="11" ry="16" fill="#ff8147"/>',
	"glint": '<path d="M32 2Q35 27 61 32Q35 36 32 62Q27 36 3 32Q27 27 32 2Z" fill="#ffe349" stroke="white" stroke-width="4" stroke-linejoin="round"/>',
	"petal": '<path d="M12 9Q16 7 24 15L27 4C50 12 59 36 45 59C23 56 2 36 12 9Z" fill="#ffa4c8" stroke="#fff0f6" stroke-width="3"/><path d="M15 15Q13 34 35 47Q23 34 15 15Z" fill="white" opacity=".65"/>',
	"quit": '<g fill="none" stroke-linecap="round"><path d="M18 12A24 24 0 1 0 46 12M32 5V30" stroke="#bb2354" stroke-width="12"/><path d="M18 12A24 24 0 1 0 46 12M32 5V30" stroke="#ff6890" stroke-width="6"/></g>',
	"guide": '<path d="M32 60C19 45 9 33 9 24A23 23 0 0 1 55 24C55 36 43 49 32 60Z" stroke="#207eb3" fill="#55cafa" stroke-width="4"/><path d="M32 9L47 31L32 26L17 31Z" fill="white" stroke="#237bab" stroke-width="2.5" stroke-linejoin="round"/>',
	"controls": '<g stroke="#b56310" stroke-width="4"><rect x="2" y="10" width="60" height="44" rx="9" fill="#ffd951"/><path d="M11 20H53M11 30H53" stroke-dasharray="5 5" stroke-width="6"/><rect x="15" y="39" width="34" height="7" rx="3" fill="white" stroke-width="2"/></g>',
	"jump": '<path d="M32 4L59 33H45V49H19V33H5Z" fill="#6ed7ff" stroke="#1f86d2" stroke-width="4" stroke-linejoin="round"/><path d="M20 27L32 15L44 27" stroke="white" stroke-width="5" fill="none"/><path d="M12 57H52" stroke="#208ad8" stroke-linecap="round" stroke-width="5"/>',
	"climb": '<g transform="rotate(14 32 32)" stroke="#be6c0a" stroke-width="4" stroke-linejoin="round"><path d="M14 11H50V18H14ZM14 28H50V35H14ZM14 45H50V52H14Z" fill="#fff38a"/><rect x="11" y="4" width="8" height="56" rx="4" fill="#ffba30"/><rect x="45" y="4" width="8" height="56" rx="4" fill="#ffba30"/></g>',
	"chat": '<path d="M15 45C-6 28 9 6 32 6C67 6 71 48 31 50L12 59Z" fill="#ff86b3" stroke="#c6306e" stroke-width="4" stroke-linejoin="round"/><path d="M16 27H53" stroke="white" stroke-dasharray="6 8" stroke-width="7"/>',
	"use": '<g stroke="#9e5518" stroke-width="4" stroke-linejoin="round"><path d="M9 58V9L43 4L54 10V57Z" fill="#ffce56"/><path d="M9 9L39 16V61L9 57Z" fill="#ffac51"/></g><circle cx="29" cy="37" r="5" fill="white"/>',
	"chair": '<path d="M11 33V13Q11 7 18 7H46Q53 7 53 13V33Z" fill="#ffa959" stroke="#aa5812" stroke-width="4"/><path d="M13 40V57M51 40V57" stroke="#894526" stroke-width="7"/><rect x="5" y="32" width="54" height="13" rx="6" fill="#ffcf55" stroke="#aa5812" stroke-width="4"/>',
	"sun": '<g stroke="#eb8b11" stroke-width="4.5" stroke-linecap="round"><path d="M32 3V9M32 55V61M3 32H9M55 32H61M11 11L16 16M48 48L53 53M11 53L16 48M48 16L53 11"/><circle cx="32" cy="32" r="16" fill="#ffdb38"/></g><path d="M23 29Q25 23 31 23" stroke="#fff9cc" stroke-width="4" fill="none" stroke-linecap="round"/>',
	"twilight": '<path d="M33 6V13M10 16L16 22M55 16L49 22M4 33H10M55 33H61" stroke="#ed7954" stroke-width="4" stroke-linecap="round"/><path d="M14 41A18 18 0 0 1 50 41Z" fill="#ffbf39" stroke="#e9694a" stroke-width="4"/><path d="M5 42H59M13 50H51M25 58H39" stroke="#bd6586" stroke-width="4" stroke-linecap="round"/>',
	"moon": '<path d="M34 5A27 27 0 1 0 59 40A23 23 0 0 1 34 5Z" fill="#ffe486" stroke="#7052ad" stroke-width="4" stroke-linejoin="round"/><path d="M48 5L51 14L60 17L51 20L48 29L45 20L36 17L45 14Z" fill="#9271d9"/>',
	"settings": '<g stroke="#63439c" stroke-width="3.5" stroke-linejoin="round"><path fill="#b79bf7" d="M25 4H39L41 12L47 15L55 13L61 25L54 31V35L60 41L53 52L45 49L40 52L38 60H25L23 52L17 49L10 52L3 41L10 35V29L3 23L10 12L18 15L23 12Z"/><circle cx="32" cy="32" r="11" fill="white"/></g><path d="M17 27Q20 19 29 17" fill="none" stroke="#f1ebff" stroke-width="4" stroke-linecap="round"/>',
	"mouse": '<g transform="rotate(20 32 32)" stroke="#b83266" stroke-width="3.5"><rect x="13" y="4" width="38" height="56" rx="19" fill="#ff88af"/><path d="M13 27H51M32 4V27"/><rect x="28" y="10" width="8" height="13" rx="4" fill="white"/></g><path d="M15 34Q13 41 18 47" stroke="white" stroke-linecap="round" stroke-width="4" fill="none"/>',
	"display": '<g stroke="#286995" stroke-width="3.5" stroke-linejoin="round"><path d="M26 41L23 54H15V58H49V54H41L38 41Z" fill="#b0e2ff"/><rect x="3" y="7" width="58" height="38" rx="6" fill="#64cbff"/></g><path d="M13 24L22 15M14 34L33 15" stroke="white" stroke-linecap="round" stroke-width="5"/>',
	"reset": '<path d="M12 23A22 22 0 1 1 12 42M11 8V25H28" fill="none" stroke="#795746" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>',
	"heart": '<path d="M32 56Q-8 29 9 13Q20 3 32 17Q44 3 55 13Q72 29 32 56Z" fill="#ff748a" stroke="#ce3858" stroke-width="4"/><path d="M14 23Q14 14 23 16" stroke="white" fill="none" stroke-linecap="round" stroke-width="5"/><path d="M14 33H24L30 24L36 41L40 33H50" fill="none" stroke="white" stroke-width="4" stroke-linejoin="round"/>',
	"weight": '<g transform="rotate(-35 32 32)" stroke="#ad561a" stroke-width="3.5"><rect x="4" y="27" width="56" height="10" rx="4" fill="#ffdf62"/><rect x="10" y="14" width="13" height="36" rx="5" fill="#ff9c22"/><rect x="41" y="14" width="13" height="36" rx="5" fill="#ff9c22"/><path d="M16 21V27M47 21V27" stroke="#fff9a4" stroke-linecap="round"/></g>',
	"fire": '<path d="M30 58Q3 54 11 26Q13 31 19 32Q14 19 32 4Q31 17 43 24L47 15Q70 48 36 58Z" stroke="#bd386b" stroke-width="4" fill="#ff5e91"/><path d="M30 56Q19 50 27 36Q31 44 35 29Q49 46 36 56Z" fill="#fff458"/>',
	"check": '<circle cx="32" cy="32" r="29" fill="#69bb17" stroke="#fff" stroke-width="4"/><path d="M17 31L28 42L47 21" stroke="#fff" stroke-width="8" fill="none" stroke-linecap="round" stroke-linejoin="round"/>',
	"plus": '<path d="M32 13V51M13 32H51" stroke="#fff" stroke-width="12" stroke-linecap="round"/>',
	"back": '<path d="M41 11L19 32L41 53" stroke="#735043" stroke-width="10" stroke-linecap="round" stroke-linejoin="round" fill="none"/>',
	"play": '<path d="M20 10L53 32L20 54Z" fill="#fff" stroke="#fff" stroke-width="5" stroke-linejoin="round"/>',
	"star": '<path d="M32 4L40 22L60 25L45 39L49 59L32 49L15 59L19 39L4 25L24 22Z" fill="#ffdd3d" stroke="#e88d1d" stroke-width="4" stroke-linejoin="round"/><path d="M14 28L28 26L32 15" stroke="#fffbc0" stroke-width="5" fill="none" stroke-linecap="round"/>',
	"clock": '<circle cx="32" cy="32" r="27" stroke="#d2781d" stroke-width="4" fill="#ffd63c"/><circle cx="32" cy="32" r="21" fill="#fffee9"/><path d="M32 17V33L42 39" stroke="#995039" stroke-width="5" stroke-linecap="round" fill="none"/>',
	"search": '<circle cx="26" cy="26" r="17" stroke="#916f61" stroke-width="7" fill="none"/><path d="M39 40L54 55" stroke="#916f61" stroke-width="9" stroke-linecap="round"/>',
	"flag": '<path d="M14 8Q31 19 54 7V36Q29 48 14 35Z" fill="#fff" stroke="#67475a" stroke-width="3"/><path d="M15 12L27 15V27L15 24ZM27 27H40V40L27 39ZM40 14L53 10V22L40 26Z" fill="#67475a"/><path d="M12 6V57" stroke="#dc7223" stroke-width="6" stroke-linecap="round"/>',
	"local": '<g stroke="#36649b" stroke-width="3.5" stroke-linejoin="round"><rect x="9" y="10" width="46" height="34" rx="5" fill="#79daff"/><path d="M9 45H55L62 53L57 56H7L2 53Z" fill="#d8f4ff"/><path d="M21 33L32 20L43 33" fill="none" stroke="white" stroke-width="5"/></g>',
	"cloud": '<path d="M18 49C0 49 -2 27 14 25C15 5 44 4 48 25C65 25 66 49 49 49Z" fill="#9ae7ff" stroke="#2d8ccd" stroke-width="4"/><path d="M20 25Q22 16 31 16" stroke="#fff" stroke-linecap="round" stroke-width="5" fill="none"/><path d="M24 39L31 32L38 39M31 35V54" stroke="#3c88d3" stroke-linecap="round" stroke-width="5" fill="none"/>',
}

static var _cache := {}


static func mark(key: String) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = Style.vector(MARKS[key])
	return _cache[key]


static func stat(index: int) -> Texture2D:
	match index:
		0: return SHOE
		1: return mark("heart")
		2: return mark("weight")
		3: return mark("fire")
		_: return SPORTS.Study


static func medal(place: int) -> Texture2D:
	if not _cache.has(place):
		var metal: String = ["ffd744", "c9e3f4", "f8a470"][place - 1]
		var rim: String = ["c07904", "667f9d", "ae5d36"][place - 1]
		var numeral: String = ["M27 23L33 18V38", "M25 22C26 14 39 16 38 23Q38 26 25 38H39",
				"M26 19Q33 14 38 20Q42 27 31 28Q42 27 39 35Q36 42 25 37"][place - 1]
		_cache[place] = Style.vector("""<path d="M13 38L6 61L19 56L26 62L32 41L39 62L46 56L58 61L50 37"
				fill="#f84f85" stroke="#c43563" stroke-width="3" stroke-linejoin="round"/>
			<circle cx="32" cy="28" r="25" fill="#%s" stroke="#%s" stroke-width="3"/>
			<circle cx="32" cy="28" r="20" stroke="#fff" stroke-width="2" fill="none"/>
			<path d="%s" stroke="#%s" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"
				fill="none"/><path d="M10 13L14 4L17 13L26 16L17 19L14 28L10 19L2 16Z" fill="white"/>""" %
				[metal, rim, numeral, rim])
	return _cache[place]
