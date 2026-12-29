# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A short reply, independent of language, dialogue state and the world's RNG.
## Positions are Unicode codepoints in the same plain string the panel reveals.

enum { SILENT, LETTER, COMMA, REST }
enum { ROUND, TAP, CURL, CHUCKLE, HUM, TIP, WONDER }
# Source offsets within each of the six voices in quay.wav, in milliseconds.
const EDGES := [0, 190, 322, 547, 815, 1039, 1189, 1435]
const LIMIT := 320
const BREATH := [.048, .073, .087, .064, .032, .097]
const COLOUR := [
	[ROUND, TIP, CURL], [TAP, ROUND, HUM], [CURL, ROUND, TIP],
	[ROUND, HUM, TAP], [TIP, TAP, CURL], [HUM, CURL, ROUND],
]
# Species is a casting key, never the display name or the manifest role.
# Favoured openings, first breath, second/first breath ratio, letter stride.
const SPECIES := {
	"Citizen": [],
	"Bunny": [[TIP, ROUND, TAP], .037, 2.1, 2],
	"Yeti": [[HUM, CURL, ROUND], .108, .84, 4],
	"Frog": [[TAP, CURL, ROUND], .084, .40, 3],
	"Dino": [[CURL, TAP, HUM], .053, 2.90, 3],
	"Birb": [[TIP, TAP, CURL], .026, 1.65, 2],
	"Lumi": [[ROUND, HUM, TIP], .092, 1.36, 3],
}
# Ignore directions, formatting, interpolation fields and currency as units.
# A base letter counts once. Combining marks, digits, emoji, punctuation,
# whitespace and control characters cannot become an attack.
const TOKENS := (
	r"(?i:\[img[^\]]*\][\s\S]*?\[/img\])|\[[^\]]*\]|<[^>]*>|\{[^}]*\}|\*[^*\n]+\*"
	+ r"|\([^)]*\)|（[^）]*）|&[a-zA-Z]+;|(?<!\p{L})[CcСсＣｃ]{2}(?!\p{L})"
	+ r"|%[-+0-9.]*[sdfxXv]|(?=([\p{Lu}\p{Ll}\p{Lt}\p{Lo}])(?![\x{FE0F}\x{20E3}]))\X"
	+ r"|([,，、—–])|([.。…!?！？;；:\n])"
)

var marks := PackedByteArray()
var species := "Citizen"
var family := 0
var motions: Array = []
var aperture := 1.
var pitch := 1.
var spacing := .0
var weight := 1.
var stride := 2
var _beat := 0
var _shift := .0
var _second_breath := 1.


func score(words: RegEx, identity: String, text: String, emotion: String, role: int, turn: int,
		kind: String = "Citizen") -> void:
	if not SPECIES.has(kind):
		return
	species = kind
	var body := text.left(LIMIT)
	marks.resize(body.length())
	marks.fill(SILENT)
	var count := 0
	for hit: RegExMatch in words.search_all(body):
		var at := hit.get_start()
		if hit.get_start(1) >= 0:
			# Fire only once the whole cluster (e.g. e + acute) is visible.
			marks[hit.get_end() - 1] = LETTER
			count += 1
		elif hit.get_start(2) >= 0:
			marks[at] = COMMA
		elif hit.get_start(3) >= 0 or hit.get_string() in ["[pause]", "[br]"]:
			marks[at] = REST
	if count == 0:
		return

	var colour := (identity + "/murmur").hash()
	family = role if role >= 0 and role < COLOUR.size() else colour % COLOUR.size()
	var line := (body.hash() + turn + (colour >> 5)) % 6
	var palette: Array = COLOUR[family]
	spacing = BREATH[family]
	stride = 2 + (colour >> 2) % 3
	if species != "Citizen":
		var delivery: Array = SPECIES[species]
		aperture = .87 + .26 * ((colour >> 17) % 101) / 100.
		palette = delivery[0]
		spacing = delivery[1]
		_second_breath = delivery[2]
		stride = int(delivery[3]) + ((colour >> 2) & 1)
	var first: int = palette[(colour >> 12) % 3]
	var middle: int = TAP if (colour + line) % 2 == 0 else TIP
	var end: int = HUM if line % 3 else CURL
	var accent := first
	pitch = .928 + .144 * ((colour >> 8) % 101) / 100.
	spacing *= .8 + (colour % 9)*.05
	_shift = (line - 2.5)*.009
	if emotion in ["", "neutral"]:
		var ending := body.strip_edges().right(1)
		if ending in ["?", "？"]:
			emotion = "curious"
		elif ending in ["!", "！"]:
			emotion = "pleased"
	match emotion:
		"warm":
			accent = ROUND if line % 2 else CURL
			first = accent
			end = HUM
			weight = .95
		"curious":
			accent = WONDER
			end = WONDER
			pitch *= 1.026
			spacing *= 1.18
		"pleased":
			accent = CHUCKLE if line % 2 else TIP
			first = accent
			end = CURL
			pitch *= 1.048
			spacing *= .82
		"worried":
			accent = HUM
			first = HUM
			end = TAP
			spacing *= 1.48
			weight = .86
			pitch *= .966
		"quiet":
			accent = HUM
			weight = .68
			pitch *= .951
			spacing *= 1.46
	if first == end:
		end = ROUND if first == HUM else HUM
	# Choose the inner consonant after the mood has moved both endpoints.
	if middle == first or middle == end:
		for option: int in [TAP, TIP, ROUND]:
			if option != first and option != end:
				middle = option
				break
	if count <= 3 or emotion == "quiet":
		motions = [accent]
	elif count < 13 or first == CHUCKLE:
		motions = [first, end]
	else:
		motions = [first, middle, end]


func done() -> bool:
	return _beat >= motions.size()


func next() -> int:
	var take: int = motions[_beat]
	_beat += 1
	return take


func speed() -> float:
	return clampf(pitch + _shift + [.0, .037, -.021][_beat-1], .84, 1.19)


func breath() -> float:
	return spacing * (_second_breath if _beat == 2 else 1.)


func strength() -> float:
	return weight * [1., .83, .93][_beat-1]
