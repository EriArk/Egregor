# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Immutable family rules in game metres, seconds and degrees. No scene, ownership,
## permission, collision query or inventory mutation. Each call returns fresh data.
const Copy = preload("copy.gd")
const Catch = preload("../shore_catch.gd")
const IDS := [
	"sword", "sabre", "rapier", "katana", "greatsword", "hammer", "axe", "twins",
	"daggers", "gauntlets", "spear", "halberd", "glaive", "staff", "scythe", "whip",
	"chain", "chakram", "shield", "bracers", "hands", "pistol", "revolver", "smg",
	"carbine", "rifle", "shotgun", "lmg", "marksman", "sniper", "bow", "crossbow",
	"pulse", "prism", "needle", "ion", "gravity", "beam", "plasma", "rail", "experimental"
]
const TOOLS := ["scanner", "rod", "wand"]
const STARTERS := ["scanner", "rod", "pulse", "prism"]
const MODS := ["balance", "guard", "sight", "sink", "lens", "line"]
const MELEE_ACTIONS := [
	"light", "heavy", "charge", "lunge", "dash", "launch", "air", "plunge", "riposte", "finish"
]
const DEFENSE := ["block", "parry", "dodge"]


class Profile:
	var sku: String
	var family := "melee"
	var primary: String
	var alt: String
	var mode := "sweep"
	var near := 0.0
	var reach := 0.0
	var arc := 0.0
	var windup := 0.0
	var active := 0.0
	var recovery := 0.0
	var power := 0.0
	var stagger := 0.0
	var guard := 0.0
	var parry := 0.0
	var capacity := 0
	var reload := 0.0
	var heat := 0.0
	var cooling := 14.0
	var recoil := 0.0
	var spread := 0.0
	var zoom := 1.0
	var armor := 1.0
	var shield := 1.0
	var speed := 0.0
	var gravity := 0.0
	var cost := 0
	var price := 0
	var maker := "forge"
	var compatible: Array = []

	func view() -> Dictionary:
		return {
			"sku":sku, "family":family, "primary":primary, "alt":alt, "mode":mode,
			"near":near, "reach":reach, "arc":arc, "windup":windup, "active":active,
			"recovery":recovery, "power":power, "stagger":stagger, "guard":guard,
			"parry":parry, "capacity":capacity, "reload":reload, "heat":heat,
			"cooling":cooling, "recoil":recoil, "spread":spread, "zoom":zoom,
			"armor":armor, "shield":shield, "speed":speed, "gravity":gravity,
			"cost":cost, "price":price, "maker":maker, "compatible":compatible.duplicate()
		}


static func _blade(sku: String, strike: String, other: String, near: float, reach: float,
		arc: float, windup: float, active: float, recovery: float, power: float,
		stagger: float, guard: float, parry: float, price: int) -> Profile:
	var p := Profile.new()
	p.sku = sku
	p.primary = strike
	p.alt = other
	p.near = near
	p.reach = reach
	p.arc = arc
	p.windup = windup
	p.active = active
	p.recovery = recovery
	p.power = power
	p.stagger = stagger
	p.guard = guard
	p.parry = parry
	p.price = price
	p.compatible = [] if sku == "hands" else ["balance", "guard"]
	p.armor = clampf(1.16 - stagger * 0.009, 0.48, 1.12)
	p.shield = 0.86 + minf(0.35, stagger * 0.006)
	if sku in ["rapier", "spear", "katana", "daggers"]:
		p.armor *= 0.72
	if sku in ["staff", "whip", "chain", "chakram", "scythe"]:
		p.maker = "loom"
	elif sku in ["shield", "bracers", "gauntlets"]:
		p.maker = "yard"
	elif sku == "hands":
		p.maker = "self"
		p.armor = 1.0
		p.shield = 1.0
	return p


static func _shot(sku: String, strike: String, other: String, mode: String, reach: float,
		delay: float, cycle: float, power: float, capacity: int, reload: float,
		heat: float, recoil: float, spread: float, price: int, speed := 0.0,
		gravity := 0.0) -> Profile:
	var p := Profile.new()
	p.sku = sku
	p.family = "ranged"
	p.primary = strike
	p.alt = other
	p.mode = mode
	p.reach = reach
	p.windup = delay
	p.active = 0.025
	p.recovery = cycle - delay - p.active
	p.power = power
	p.capacity = capacity
	p.cost = 1 if capacity > 0 else 0
	p.reload = reload
	p.heat = heat
	p.recoil = recoil
	p.spread = spread
	p.stagger = power * 0.55
	p.zoom = 1.4
	p.price = price
	p.speed = speed
	p.gravity = gravity
	p.maker = "yard"
	p.compatible = ["sight", "balance"]
	if heat > 0.0:
		p.compatible.append("sink")
	match sku:
		"marksman", "sniper", "rail":
			p.zoom = 4.5 if sku == "sniper" else 2.5
			p.armor = 0.5
			p.shield = 0.8
		"shotgun":
			p.stagger = 9.0
			p.armor = 1.35
		"bow", "crossbow", "experimental":
			p.maker = "loom"
			p.armor = 0.72
			p.shield = 0.72
		"pulse", "prism", "ion", "gravity", "needle", "beam", "plasma":
			p.maker = "light"
			if sku in ["prism", "pulse"]:
				p.compatible = ["sight", "lens"]
			else:
				p.shield = 1.55 if sku == "ion" else 1.2
				p.armor = 1.22
	return p


static func _base(sku: String) -> Profile:
	# Contact band, sweep, three phase durations, impact, posture, guard, parry, price.
	match sku:
		"sword": return _blade(sku,"cut","cross",0.08,2.1,94,0.11,0.12,0.17,24,18,0.68,0.16,76)
		"sabre": return _blade(sku,"slice","stride",0.18,2.3,135,0.13,0.16,0.19,23,16,0.52,0.11,82)
		"rapier": return _blade(sku,"thrust","fleche",0.26,2.65,23,0.09,0.08,0.20,25,11,0.44,0.15,94)
		"katana": return _blade(sku,"draw","sheathe",0.20,2.4,108,0.21,0.09,0.24,31,21,0.54,0.13,112)
		"greatsword": return _blade(sku,"hew","wheel",0.42,2.95,156,0.34,0.25,0.42,43,43,0.72,0.09,156)
		"hammer": return _blade(sku,"pound","fracture",0.38,2.18,68,0.38,0.18,0.52,47,72,0.58,0.07,128)
		"axe": return _blade(sku,"chop","cleave",0.30,2.34,77,0.26,0.16,0.39,38,48,0.50,0.08,105)
		"twins": return _blade(sku,"weave","scissor",0.10,1.85,112,0.08,0.12,0.12,19,12,0.56,0.12,115)
		"daggers": return _blade(sku,"jab","withdraw",0.0,1.46,65,0.06,0.08,0.13,17,9,0.36,0.10,65)
		"gauntlets": return _blade(sku,"hook","uppercut",0.0,1.52,88,0.09,0.10,0.13,21,25,0.62,0.14,102)
		"spear": return _blade(sku,"pierce","brace",0.68,3.65,26,0.16,0.12,0.26,29,23,0.51,0.12,88)
		"halberd": return _blade(sku,"bill","intercept",0.91,3.45,116,0.24,0.19,0.34,35,39,0.59,0.10,124)
		"glaive": return _blade(sku,"reap","orbit",0.86,3.35,169,0.21,0.25,0.28,30,28,0.55,0.11,131)
		"staff": return _blade(sku,"turn","shove",0.12,2.78,150,0.12,0.21,0.18,16,36,0.76,0.14,57)
		"scythe": return _blade(sku,"harvest","gather",0.72,3.15,174,0.29,0.22,0.31,31,34,0.45,0.08,122)
		"whip": return _blade(sku,"snap","latch",1.08,4.75,39,0.17,0.09,0.25,18,17,0.25,0.07,78)
		"chain": return _blade(sku,"cast","anchor",1.32,5.4,88,0.25,0.21,0.36,27,32,0.39,0.08,132)
		"chakram": return _blade(sku,"rim","return",0.20,1.98,123,0.10,0.15,0.18,21,14,0.42,0.11,108)
		"shield": return _blade(sku,"bash","reflect",0.0,1.65,102,0.17,0.16,0.23,18,52,0.93,0.17,96)
		"bracers": return _blade(sku,"elbow","deflect",0.0,1.32,80,0.10,0.09,0.14,18,22,0.82,0.19,87)
		"hands": return _blade(sku,"crescent","breaker",0.0,2.2,125,0.07,0.09,0.13,22,12,0.36,0.09,0)

	# Reach, preparation, full cycle, impact, magazine, refill, heat, kick, spread,
	# local price and (for travelling shots) visual speed and local gravity.
	match sku:
		"pistol": return _shot(sku,"tap","double","ray",23,0.04,0.26,17,10,0.86,0,1.2,1.4,82)
		"revolver": return _shot(sku,"knock","hammer_fall","ray",31,0.10,0.55,37,6,1.48,0,3.5,1.1,132)
		"smg": return _shot(sku,"spray","triple","auto",19,0.04,0.10,10,24,1.12,4,0.9,3.2,145)
		"carbine": return _shot(sku,"pair","single","burst",38,0.08,0.41,16,18,1.05,3,1.4,1.2,164)
		"rifle": return _shot(sku,"stream","burst","auto",44,0.07,0.16,16,28,1.31,4,1.6,1.7,196)
		"shotgun": return _shot(sku,"fan","slug","fan",13,0.10,0.72,8,5,1.62,0,4.3,8.0,158)
		"lmg": return _shot(sku,"spin","suppress","auto",41,0.36,0.59,15,54,2.4,6,2.4,2.9,244)
		"marksman": return _shot(sku,"follow","focus","ray",62,0.13,0.46,32,9,1.34,0,2.7,0.78,232)
		"sniper": return _shot(sku,"settle","deep_focus","ray",96,0.43,1.06,66,4,1.95,0,5.6,0.55,296)
		"bow": return _shot(sku,"draw_arrow","thread","projectile",36,0.38,0.66,27,1,0.39,0,0.4,1.2,93,26,9.8)
		"crossbow": return _shot(sku,"bolt","beacon","projectile",42,0.10,0.54,38,1,1.16,0,1.6,0.8,126,34,6.2)
		"pulse": return _shot(sku,"pulse","surge","ray",18,0.05,0.34,18,12,0.8,0,1.0,0.52,116)
		"prism": return _shot(sku,"prism","trace","ray",18,0.04,0.28,14,0,0,0,0.2,0.38,145)
		"needle": return _shot(sku,"pin","tag","projectile",27,0.08,0.33,14,12,0.92,2,0.5,0.62,140,45,1.2)
		"ion": return _shot(sku,"disrupt","bridge","ray",24,0.12,0.38,19,14,1.25,10,1.1,0.88,208)
		"gravity": return _shot(sku,"repel","lift","ray",12,0.21,0.68,16,8,1.4,18,1.8,1.6,243)
		"beam": return _shot(sku,"track","weld","beam",35,0.08,0.21,9,32,1.38,8,0.22,0.12,260)
		"plasma": return _shot(sku,"orb","flare","projectile",32,0.30,0.72,38,10,1.55,23,2.9,1.5,252,18,2.2)
		"rail": return _shot(sku,"rail","overdrive","ray",76,0.54,1.02,62,5,1.92,32,4.8,0.44,318)
		"experimental": return _shot(sku,"echo","seed","return",21,0.23,0.69,21,7,1.53,12,1.7,1.0,282,23,0.0)
		"scanner", "rod", "wand":
			var p := Profile.new()
			p.sku = sku
			p.family = "tool"
			p.maker = "loom" if sku == "rod" else "light"
			p.compatible = ["line"] if sku == "rod" else ["lens"]
			p.reach = Catch.CAST_MAX if sku == "rod" else (6.0 if sku == "scanner" else 12.0)
			return p
	return null


static func profile(sku: String, mods: Array = []) -> Profile:
	var p := _base(sku)
	if p == null or mods.size() > p.compatible.size():
		return null
	for i in mods.size():
		var part: Variant = mods[i]
		if not part is String or part not in p.compatible or mods.find(part) != i:
			return null
		match part:
			"balance":
				p.recovery *= 0.87
				p.recoil *= 0.80
			"guard":
				p.guard = minf(0.96, p.guard + 0.08)
				p.parry += 0.025
			"sight":
				p.zoom *= 1.35
				p.spread *= 0.80
			"sink": p.cooling *= 1.65
			"lens": p.reach *= 1.16
			"line": p.reach += Catch.LINE_GAIN
	return p


static func stats(sku: String, mods: Array = []) -> Dictionary:
	var p := profile(sku, mods)
	return {} if p == null else p.view()


static func card(sku: String) -> Dictionary:
	var p := profile(sku)
	if p == null and sku not in MODS:
		return {}
	return Copy.card(sku, p.maker if p != null else "yard")

static func move(sku: String, command: String, step := 1, charge := 0.0, mods: Array = []) -> Dictionary:
	var p := profile(sku, mods)
	if p == null or not is_finite(charge) or charge < 0.0 or charge > 1.0 or step < 1 or step > 3:
		return {}
	var m := p.view()
	m.merge({
		"command":command, "effect":p.primary, "energy":0, "step":step, "charge":charge,
		"stride":0.0, "lift":0.0, "pellets":1, "rounds":1, "interval":0.0,
		"height":0.94, "side":-1 if step == 2 else 1, "hold":0.0, "marks":false,
		"discharge":false, "push":0.0, "status_time":0.0, "hand":"right"
	})
	if command == "reload":
		if p.capacity == 0:
			return {}
		m.mode = "reload"
		m.effect = "refill"
		m.windup = p.reload
		m.active = 0.0
		m.recovery = 0.0
		m.cost = 0
		m.power = 0.0
		m.heat = 0.0
	elif command in DEFENSE:
		if p.family != "melee" and command != "dodge":
			return {}
		m.mode = command
		m.effect = command
		m.cost = 0
		m.heat = 0.0
		m.power = 0.0
		m.windup = 0.025 if command == "parry" else 0.05
		m.active = p.parry if command == "parry" else (0.27 if command == "dodge" else 0.72)
		m.recovery = 0.21 if command == "parry" else 0.12
		m.arc = 158.0 if sku == "shield" else 110.0
		if command == "dodge":
			m.stride = 2.5
	elif p.family == "melee" and (command in ["primary", "alt"] or command in MELEE_ACTIONS):
		_melee(m, p, command, step, charge)
	elif p.family == "ranged" and command in ["primary", "alt", "charge"]:
		if command == "charge" and sku not in ["bow", "rail", "plasma"]:
			return {}
		_ranged(m, p, command, charge)
	else:
		return {}
	var end: float = m.windup + m.active
	m.duration = end + m.recovery
	m.buffer_at = maxf(m.windup, m.duration - 0.19)
	m.cancel_at = end + m.recovery * (0.8 if p.stagger >= 40.0 else 0.42)
	m.sweet = m.near + (m.reach - m.near) * (0.68 if m.mode == "sweep" else 0.48)
	return m


static func _melee(m: Dictionary, p: Profile, command: String, step: int, charge: float) -> void:
	if p.sku in ["twins", "daggers", "gauntlets", "hands", "bracers"]:
		m.hand = "left" if step == 2 else "right"
	if command == "alt":
		m.effect = p.alt
		m.windup *= 1.2
		m.recovery *= 1.22
		m.power *= 1.15
		match p.alt:
			"cross", "reflect", "deflect", "brace", "intercept":
				m.guard = maxf(p.guard, 0.75)
				m.parry = p.parry * 1.15
				m.stagger *= 1.35
			"stride", "scissor":
				m.stride = 1.25
				m.arc += 32.0
			"fleche":
				m.reach += 0.65
				m.stride = 0.9
				m.arc = 16.0
			"sheathe":
				m.windup = 0.32
				m.active = 0.085
				m.power *= 1.36
			"wheel", "orbit", "gather":
				m.arc = 330.0 if p.alt == "orbit" else 256.0
				m.active += 0.15
				m.push = -1.5 if p.alt == "gather" else 1.4
			"fracture", "cleave":
				m.stagger *= 1.6
				m.armor *= 0.6
				m.recovery += 0.12
				m.discharge = true
			"withdraw": m.stride = -1.3
			"uppercut": m.lift = 1.6
			"shove": m.push = 2.6
			"anchor", "latch":
				m.arc = 22.0
				m.push = -1.2
				m.status_time = 0.65
			"return":
				m.mode = "return"
				m.reach = 12.0
				m.speed = 19.0
				m.near = 0.0
				m.recovery = 1.19
			"breaker": _heavy(m, p, 0.0)
	elif command in ["heavy", "charge"]:
		_heavy(m, p, charge)
		m.hold = 0.86 if command == "charge" else 0.0
	elif command in ["light", "primary"]:
		if step == 3:
			m.power *= 1.75
			m.recovery += 0.17
			m.arc = minf(300.0, p.arc * 1.22)
	elif command in ["dash", "lunge", "riposte"]:
		m.effect = command
		m.arc = minf(34.0, p.arc)
		m.stride = 1.8 if command == "dash" else 0.85
		m.reach += 0.4
		m.windup *= 0.42 if command == "riposte" else 0.86
		m.power *= (1.95 if p.sku == "rapier" else 1.55) if command == "riposte" else 1.14
	elif command == "launch":
		m.effect = "launch"
		m.lift = 1.8
		m.windup *= 1.3
		m.energy = 6
	elif command == "air":
		m.effect = "air"
		m.height = 1.55
		m.recovery *= 0.8
		m.power *= 1.0 + 0.14 * step
	elif command == "plunge":
		m.effect = "fall"
		m.power = 38.0 if p.sku == "hands" else p.power * 1.6
		m.energy = 8
		m.height = 2.6
		m.arc = 230.0
		m.recovery += 0.2
		m.discharge = true
	elif command == "finish":
		m.effect = "finish"
		m.power *= 1.9
		m.recovery += 0.24
		m.energy = 7


static func _heavy(m: Dictionary, p: Profile, charge: float) -> void:
	m.effect = "breaker"
	m.discharge = true
	m.energy = 9
	m.windup = 0.21 if p.sku == "hands" else p.windup * 1.55
	m.active = 0.14 if p.sku == "hands" else p.active * 1.18
	m.recovery = 0.24 if p.sku == "hands" else p.recovery * 1.48
	m.power = (42.0 if p.sku == "hands" else p.power * 1.56) * (1.0 + 0.48 * charge)
	m.stagger *= 1.7 + charge
	m.arc = minf(270.0, p.arc * 1.2)


static func _ranged(m: Dictionary, p: Profile, command: String, charge: float) -> void:
	var alt := command == "alt"
	m.effect = p.alt if alt else p.primary
	if p.sku in ["rail", "bow", "plasma"]:
		m.hold = 1.05 if p.sku == "rail" else 0.8
		m.power *= 1.0 + 0.5 * charge
		m.speed *= 1.0 + 0.35 * charge
		m.heat *= 1.0 + 0.35 * charge
	match p.sku:
		"pulse":
			if alt:
				m.cost = 3
				m.power = 46.0
				m.reach = p.reach * 26.0 / 18.0
				m.windup = 0.14
				m.recovery = 0.485
				m.discharge = true
		"prism":
			m.energy = 5
			m.marks = true
			m.status_time = 4.0
			if alt:
				m.power = 0.0
				m.reach *= 1.25
		"pistol":
			if alt: _burst(m, 2, 0.09)
		"revolver":
			if alt:
				m.windup += 0.18
				m.spread *= 0.35
				m.stagger *= 1.65
		"smg", "rifle":
			m.interval = 0.095 if p.sku == "smg" else 0.14
			if alt:
				_burst(m, 3, 0.085)
				m.spread *= 0.72
		"carbine":
			if alt:
				m.mode = "ray"
				m.spread *= 0.48
				m.power *= 1.18
			else:
				_burst(m, 2, 0.115)
		"lmg":
			m.interval = 0.086 if alt else 0.115
			if alt:
				m.heat *= 1.25
				m.spread *= 1.42
				m.stagger *= 1.45
		"shotgun":
			if alt:
				m.mode = "ray"
				m.reach *= 1.55
				m.power = 36.0
				m.stagger = 38.0
				m.spread = 1.5
			else:
				m.pellets = 7
		"marksman", "sniper":
			if alt:
				m.zoom *= 1.7
				m.spread *= 0.35
				m.windup += 0.2
				m.recovery *= 1.25
		"bow", "crossbow":
			if alt:
				m.power = 0.0
				m.status_time = 12.0
		"needle", "ion", "gravity":
			m.status_time = 3.0 if p.sku == "ion" else 1.8
			if p.sku == "gravity":
				m.push = -1.5 if alt else 2.4
			if alt:
				m.power = 0.0
				m.status_time *= 2.0
		"beam":
			m.interval = 0.1
			if alt:
				m.power = 0.0
				m.heat *= 0.7
		"plasma", "rail":
			if alt:
				m.windup *= 1.4
				m.cost = 2
				m.heat *= 1.38
				m.power *= 1.6
				m.stagger *= 1.7
		"experimental":
			if alt:
				m.mode = "projectile"
				m.gravity = 5.0
				m.power = 0.0
				m.status_time = 6.0
	if m.power == 0.0:
		m.stagger = 0.0


static func _burst(m: Dictionary, count: int, every: float) -> void:
	m.mode = "burst"
	m.rounds = count
	m.interval = every
	m.active = every * (count - 1) + 0.025


## Normalized part of the visible weapon path, mirrored for alternating hands.
static func curve(m: Dictionary, fraction: float) -> Vector3:
	var t := clampf(fraction, 0.0, 1.0)
	var turn: float = m.side * m.arc * (smoothstep(0.0, 1.0, t) - 0.5)
	var distance: float = m.reach * (0.84 + 0.16 * sin(t * PI))
	var y := sin(t * TAU) * 0.18
	match m.effect:
		"launch", "uppercut": y = lerpf(-0.55, 1.15, t)
		"fall", "pound", "chop", "fracture", "cleave": y = lerpf(0.9, -0.82, t)
		"thrust", "fleche", "lunge", "riposte", "pierce", "dash":
			distance = lerpf(m.near, m.reach, sin(t * PI))
	return Vector3(sin(deg_to_rad(turn)) * distance, y, -cos(deg_to_rad(turn)) * distance)


## Displacement in the release frame, forward -Z. The caller supplies the local
## basis at the muzzle, not world gravity. A returning path retraces the same arc.
static func trajectory(m: Dictionary, seconds: float) -> Vector3:
	var d := clampf(seconds * m.speed, 0.0, 2.0 * m.reach)
	if m.mode == "return" and d > m.reach:
		d = 2.0 * m.reach - d
	var t := d / maxf(0.01, m.speed)
	return Vector3(0.0, -0.5 * m.gravity * t * t, -d)


static func effectiveness(m: Dictionary, distance: float) -> float:
	if not is_finite(distance) or distance < m.near or distance > m.reach:
		return 0.0
	if m.sku in ["pulse", "prism", "hands"]:
		return 1.0
	if m.mode == "sweep":
		var inside := smoothstep(m.near, m.sweet, distance)
		return (0.72 + 0.28 * inside) * (1.0 - 0.12 * smoothstep(m.sweet, m.reach, distance))
	var loss := 0.72 if m.mode == "fan" else 0.31
	return 1.0 - loss * smoothstep(m.sweet, m.reach, distance)


## Preview exactly one release or completed reload, not a full burst. A counter
## can show the same numbers as the action clock without spending anything.
static func supply(m: Dictionary, item: Dictionary) -> Dictionary:
	if m.is_empty() or item.is_empty() or m.sku != item.sku: return {"reason":"changed"}
	var ammo: int = item.ammo
	var reserve: int = item.reserve
	var heat: float = item.heat
	var hot: bool = item.hot
	if m.mode == "reload":
		if ammo >= m.capacity: return {"reason":"full"}
		if m.sku == "pulse" and item.ammo_source == "cell":
			ammo = m.capacity
		else:
			var source := "range" if item.source == "loan" else "reserve"
			if item.ammo_source != source or reserve <= 0: return {"reason":"no_reserve"}
			var amount := mini(m.capacity - ammo, reserve)
			ammo += amount
			reserve -= amount
	elif m.mode not in DEFENSE:
		if hot: return {"reason":"hot"}
		if ammo < m.cost: return {"reason":"empty"}
		ammo -= m.cost
		heat = minf(100.0, heat + m.heat)
		hot = heat >= 100.0
	return {"reason":"", "ammo":ammo, "reserve":reserve, "heat":heat, "hot":hot}


## Local preview of shield first, then armour. Network authority owns the result.
static func impact(m: Dictionary, distance: float, shield: float, armor: float, marked := false) -> Dictionary:
	if not is_finite(shield) or not is_finite(armor) or shield < 0.0 or armor < 0.0:
		return {}
	var weight := effectiveness(m, distance)
	if weight <= 0.0:
		return {}
	var discharge: bool = marked and m.discharge
	var power: float = m.power * weight * (2.0 if discharge else 1.0)
	var absorbed := minf(shield, power * m.shield)
	var remainder := maxf(0.0, power - absorbed / m.shield)
	return {
		"power":power, "shield_loss":absorbed, "health_loss":remainder / (1.0 + armor * m.armor / 100.0),
		"stagger":m.stagger * weight, "effect":m.effect, "status_time":m.status_time,
		"push":m.push, "lift":m.lift, "discharged":discharge
	}
