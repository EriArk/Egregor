# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pose data is relative to the midpoint of the two animated upper arms.
## Model dimensions and all marker offsets remain in real metres.
const Art = preload("../armory_art/model.gd")
const Catalog = preload("../armory/catalog.gd")
const Gear = Art.Workshop
# Lateral, height, extension, low-ready pitch in degrees. The extension is
# measured to Grip, not the fore-end, and is fitted to both arms afterwards.
const READY := {
	"pistol":[.119, -.054, .321, 22.], "revolver":[.143, -.069, .294, 29.],
	"smg":[.114, -.072, .207, 14.], "carbine":[.095, -.046, .211, 18.],
	"rifle":[.099, -.038, .209, 21.], "shotgun":[.131, -.084, .185, 13.],
	"lmg":[.133, -.139, .157, 10.], "marksman":[.084, -.032, .206, 25.],
	"sniper":[.093, -.029, .197, 31.], "bow":[.061, -.036, .339, 20.],
	"crossbow":[.087, -.079, .228, 11.], "pulse":[.133, -.044, .309, 17.],
	"prism":[.150, -.096, .253, 6.], "needle":[.082, -.058, .319, 19.],
	"ion":[.105, -.085, .278, 11.], "gravity":[.122, -.104, .261, 24.],
	"beam":[.114, -.063, .210, 9.], "plasma":[.130, -.076, .199, 16.],
	"rail":[.092, -.035, .195, 29.], "experimental":[.069, -.092, .224, 8.]
}
# Grip from shoulder midpoint, yaw, blade elevation from horizontal and roll.
const GUARD := {
	"sword":[.157, -.146, .256, -16., 46., -9.], "sabre":[.238, -.202, .189, 24., 25., -31.],
	"rapier":[.169, -.095, .291, -10., 12., -68.], "katana":[.054, -.141, .296, -8., 27., -5.],
	"greatsword":[.066, -.108, .291, -16., 56., 9.], "hammer":[.15, -.217, .142, -59., 44., 37.],
	"axe":[.168, -.188, .178, -40., 49., 29.], "twins":[.183, -.126, .231, 17., 40., -48.],
	"daggers":[.185, -.073, .214, 28., -52., 58.], "gauntlets":[.143, -.014, .224, 0., 0., 0.],
	"spear":[.122, -.159, .138, -21., 11., 4.], "halberd":[.160, -.210, .151, -53., 39., 24.],
	"glaive":[.129, -.204, .172, -46., 24., -3.], "staff":[.149, -.186, .177, -71., 28., 3.],
	"scythe":[.164, -.226, .148, -58., 38., 44.], "whip":[.201, -.183, .159, 22., 41., -23.],
	"chain":[.227, -.131, .128, 38., 56., -42.], "chakram":[.221, -.138, .218, 9., 54., -62.],
	"shield":[.184, -.112, .222, 0., 0., 0.], "bracers":[.118, -.053, .227, 0., 0., 0.],
	"hands":[.133, -.054, .216, 0., 0., 0.]
}
const THRUST := ["pierce", "thrust", "fleche", "dash", "riposte", "lunge", "jab", "shove"]
const FALL := ["fall", "pound", "fracture", "chop", "cleave", "finish", "breaker"]
const FISTS := ["bracers", "gauntlets", "hands"]


static func phase_time(state: Dictionary) -> float:
	var move: Dictionary = state.move
	if move.is_empty():
		return clampf(state.get("stagger", 0.) * 5., 0., 1.)
	var t: float = state.elapsed
	match state.phase:
		"charge": return clampf(state.charge, 0., 1.)
		"windup", "reload": return clampf(t / maxf(.001, move.windup), 0., 1.)
		"active":
			if move.mode in ["auto", "beam", "burst"]:
				return fposmod(t - move.windup, maxf(.001, move.interval)) / maxf(.001, move.interval)
			return clampf((t - move.windup) / maxf(.001, move.active), 0., 1.)
		"recovery":
			return clampf(1. - (move.duration - t) / maxf(.001, move.recovery), 0., 1.)
	return 0.


static func side(b: Dictionary) -> String:
	if b.sku in ["bow", "shield"]:
		return "L"
	if b.sku in READY:
		return "L" if b.shoulder < 0. else "R"
	return "L" if b.move.get("hand", "right") == "left" else "R"


static func _weight(b: Dictionary) -> float:
	match b.phase:
		"charge": return smoothstep(0., .68, b.t)
		"windup": return smoothstep(0., 1., lerpf(b.charge, 1., b.t))
		"active": return 1.
		"recovery": return 1. - smoothstep(.02, .97, b.t)
		"reload": return smoothstep(0., .23, b.t) * (1. - smoothstep(.77, 1., b.t))
	return 0.


static func torso(b: Dictionary) -> Vector2:
	var s := 1. if side(b) == "R" else -1.
	var w := _weight(b)
	var twist := -.26 * s if b.sku in READY else -.11 * s
	var lean := -.055
	if b.sku == "bow":
		twist = -.46 - .42 * w
	elif b.sku in READY:
		if b.sku in Gear.SHORT or b.sku == "prism":
			twist = s * .23 * (1. - b.aim)
		else:
			twist -= s * (.11 * b.aim + .14 * w)
		lean += b.kick * .089
	elif not b.move.is_empty():
		var turn := 1. - 2. * smoothstep(.0, 1., _through(b))
		twist -= b.move.side * (.25 if b.sku in FISTS else .46) * turn * w
		lean += (.2 * turn if b.move.effect in FALL else -.12) * w
	if b.move.get("mode", "") == "dodge":
		twist += .55 * w
		lean -= .36 * w
	if b.phase == "stagger":
		lean += .31 * b.t
	return Vector2(twist, lean) * b.raise_weight


static func _through(b: Dictionary) -> float:
	return b.t if b.phase == "active" else (1. if b.phase == "recovery" else 0.)


static func motion(model: Node3D, b: Dictionary, secondary := false) -> void:
	var action := "idle"
	var t := 0.
	if b.phase == "reload":
		action = "reload"
		t = b.t
	elif b.fire >= 0.:
		action = "fire"
		t = b.fire
	elif b.sku in READY and b.phase in ["windup", "charge"] and b.sku != "crossbow":
		action = "draw"
		t = b.charge if b.phase == "charge" else lerpf(b.charge, 1., b.t)
	elif b.move.get("mode", "") == "sweep" and not secondary:
		action = "use"
		if b.phase == "active":
			t = .24 + .56 * b.t
		elif b.phase == "recovery":
			t = .8 + .2 * b.t
		else:
			t = .24 * _weight(b)
	Art.motion(model, t, action, b.level, b.heat)


static func _swing(b: Dictionary, s: float) -> Transform3D:
	var row: Array = GUARD[b.sku]
	var ready := Vector3(s * row[0], row[1], -row[2])
	var rest := _blade(s * row[3], row[4], s * row[5])
	if b.sku in FISTS or b.sku == "shield":
		rest = Basis(Vector3.UP, s * .35)
	var move: Dictionary = b.move
	var w := _weight(b)
	if move.is_empty() or w <= 0.:
		return Transform3D(rest, ready)
	var t := _through(b)
	var basis := rest
	var p := ready
	if move.mode in ["block", "parry"]:
		var deflect := sin(t * PI) if move.mode == "parry" else 0.
		p = Vector3(.092 * s, -.026 + .066 * deflect, -.265 - .055 * deflect)
		basis = _blade(-s * (65. - deflect * 101.), 43. + deflect * 21., 15.)
		if b.sku in Gear.SHAFTS:
			p = Vector3(.145, -.108, -.221)
			basis = _blade(-87., 27. + deflect * 18., -4.)
		if b.sku == "shield" or b.sku in FISTS:
			basis = Basis(Vector3.UP, .31 * deflect)
			p.x *= .6
	elif move.mode == "dodge":
		p += Vector3(.066 * s, -.092, .054)
		basis = Basis(Vector3.UP, -.5 * s) * rest
	else:
		# Catalog owns the signed arc, alternate side, thrust and launch paths.
		var arc := Catalog.curve(move, t)
		var yaw := rad_to_deg(atan2(arc.x, -arc.z)) if arc.length_squared() > .00001 else 0.
		var lift := sin(PI * t)
		var elevation := rad_to_deg(atan2(arc.y, maxf(.01, Vector2(arc.x, arc.z).length())))
		var roll: float = move.side * (84. - 26. * sin(PI * t))
		p = Vector3(.093 * s + .167 * sin(deg_to_rad(yaw)), -.083 + .09 * sin(t * TAU), -.184 - .152 * lift)
		if move.effect in THRUST:
			p = Vector3(.118 * s, -.054 + .032 * lift, -.13 - .26 * lift)
			roll = -61. if b.sku == "rapier" else 0.
		elif move.effect in FALL or move.effect in ["uppercut", "launch"]:
			var vertical := (1. - 2. * t) * (1. if move.effect in FALL else -1.)
			elevation += vertical * (63. if b.sku in ["hammer", "axe"] else 42.)
			p.y = -.05 + .227 * vertical
			roll *= .18
		elif move.effect in ["snap", "cast", "latch", "anchor"]:
			elevation = 84. * (1. - t) - 29. * t
			p.y = .088 - t * .249
		elif move.effect == "air":
			p.y += .118 * lift
		match b.sku:
			"sabre":
				p.y += .095 * (1. - 2. * t)
				roll -= 23.
			"katana":
				p.y -= .072 * (1. - lift)
				p.x -= .067 * (1. - t)
			"daggers":
				p.z += .057 * (1. - lift)
				roll += 39. * (1. - t)
			"bracers", "gauntlets":
				p.x += .088 * s * (1. - lift)
				p.y += .047 * lift
			"staff":
				roll += 118. * t
			"scythe":
				p.z += .082 * t
				elevation -= 15. * lift
		if b.sku in Gear.SHAFTS:
			p.z += .118
			p.x += .038
		if b.sku in FISTS or b.sku == "shield":
			basis = Basis(Vector3.UP, -deg_to_rad(yaw * .48))
			p.z -= .035 * lift
		elif move.mode == "return":
			basis = Basis(Vector3.BACK, -1.15) * rest
			p = Vector3(.15 + .11 * cos(t * PI), -.045, -.25 - .11 * lift)
		else:
			basis = _blade(yaw, elevation, roll)
	return Transform3D(rest.slerp(basis, w), ready.lerp(p, w))


static func _blade(yaw: float, elevation: float, roll: float) -> Basis:
	return Basis(Vector3.UP, -deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(elevation - 90.)) \
			* Basis(Vector3.UP, deg_to_rad(roll))


static func _ranged(b: Dictionary, s: float) -> Transform3D:
	var row: Array = READY[b.sku]
	var w := _weight(b)
	var loading: bool = b.phase == "reload"
	var high := maxf(b.aim, 0. if loading else w)
	var p := Vector3(row[0] * s, row[1], -row[2])
	p.y += .039 * high - .053 * (1. - high)
	p.x *= lerpf(1., .72, high)
	if b.sku == "bow":
		p.x = lerpf(-.105, .012, high)
		p.z += .07 * (1. - high)
	var pitch := -deg_to_rad(row[3]) * (1. - high)
	var roll := -.11 * s * (1. - high)
	if loading:
		p += Vector3(-s * .032, -.076, .045) * w
		roll += s * (.92 if b.sku == "revolver" else .63) * w
		pitch += (.21 if b.sku == "shotgun" else .41) * w
	elif b.move.get("mode", "") == "dodge":
		p.y -= .18 * w
		pitch -= .49 * w
	p.z += b.kick * .064
	p.y += b.kick * .019
	pitch += b.kick * (.26 if b.sku in Gear.SHORT else .139)
	return Transform3D(Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll), p)


static func _reload_hand(model: Node3D, b: Dictionary, s: float, normal: Vector3) -> Vector3:
	var pickup := Vector3(-s * .041, -.105, -.051)
	# Follow the actual moving part, including the swung-out drum, feed box,
	# pump shell or the bow's nock. The weapon animator owns its displacement.
	for key: String in ["Magazine", "Cylinder", "Cell", "Shell", "Arrow"]:
		var part := model.get_node_or_null(key) as Node3D
		if not part:
			continue
		pickup = part.position
		if key == "Arrow":
			pickup += Vector3(-s * .019, .012, -.088)
		elif key == "Cylinder":
			pickup += Vector3(-.026, 0., .047)
		else:
			pickup += Vector3(-s * .026, -.025, .008)
		break
	var weight := smoothstep(.04, .27, b.t) * (1. - smoothstep(.74, .98, b.t))
	return normal.lerp(pickup, weight)


static func plan(b: Dictionary, model: Node3D, center: Vector3, size: float, view: Basis,
		flat: Basis, dock: Transform3D) -> Dictionary:
	var lead := side(b)
	var s := 1. if lead == "R" else -1.
	var ranged: bool = b.sku in READY
	var local := _ranged(b, s) if ranged else _swing(b, s)
	if b.phase == "stagger":
		local.origin += Vector3(.046 * s, -.148, .09) * b.t
		local.basis = Basis(Vector3.RIGHT, -.48 * b.t) * local.basis
	var grip := Transform3D(view * local.basis, center + view * (local.origin * size))
	var draw: float = b.raise_weight
	if b.sku == "katana" and b.move.get("effect", "") in ["sheathe", "draw"]:
		if b.phase == "windup" and not b.quick:
			draw = minf(draw, 1. - smoothstep(0., .33, b.t) * (1. - smoothstep(.44, .98, b.t)))
	if draw < 1.:
		# Clear the mouth of the scabbard before rolling the edge forward.
		var source := dock
		var lift := sin(draw * PI)
		if b.sku in Gear.BLADES:
			source.origin -= source.basis.y * (.22 * lift)
		else:
			source.origin += flat.y * (.084 * lift)
		source.origin -= flat.z * (.082 * lift)
		grip = source.interpolate_with(grip, draw)
	var style := "trigger" if ranged else "blade"
	var helper := "fist"
	var other := Transform3D(flat, center + flat * (Vector3(-s * .176, -.164, -.164) * size))
	var linked := false
	var relax := .51
	var support: Vector3 = model.get_node("Support").position
	if ranged:
		linked = true
		helper = "cradle"
		relax = .03
		if b.sku in Gear.SHORT or b.sku == "prism":
			linked = b.aim > .45 or _weight(b) > .32 or b.phase == "reload"
			helper = "trigger"
			relax = .21 if linked else .48
		if b.sku == "bow":
			style = "blade"
			helper = "draw"
			if b.fire >= 0.:
				var release := smoothstep(.0, .24, b.fire)
				var nock: Vector3 = model.get_meta("armory").seated
				support = nock + Vector3(.082, .01, .071) * release
				relax = release
			elif b.level <= 0. and b.phase != "reload":
				linked = false
				relax = .67
		if b.phase == "reload":
			helper = "load"
			support = _reload_hand(model, b, s, support)
			relax = .17
	elif b.sku in Gear.SHAFTS or b.sku in ["greatsword", "katana"]:
		linked = true
		style = "staff"
		helper = "staff"
		relax = 0.
	elif b.sku in Gear.PAIRS or b.sku == "hands":
		style = "cuff" if b.sku in ["gauntlets", "bracers"] else ("fist" if b.sku == "hands" else "blade")
		helper = style
		var idle := b.duplicate()
		idle.move = {}
		idle.phase = "idle"
		var back := _swing(idle, -s)
		var guard := _weight(b)
		back.origin += Vector3(-s * .014, .05, .058) * guard
		if b.move.get("effect", "") == "scissor" or b.move.get("mode", "") in ["block", "parry"]:
			var mirror := Basis.from_scale(Vector3(-1., 1., 1.))
			back = Transform3D(mirror * local.basis * mirror, mirror * local.origin)
			back.origin.y -= .076
		other = Transform3D(view * back.basis, center + view * (back.origin * size))
		relax = 0.
	elif b.sku == "shield":
		style = "shield"
		other.origin += flat.y * .088
	if linked:
		other = grip.translated_local(support)
		if draw < .96:
			# The support hand lets go first. A stock slung over the right
			# shoulder must not pull the other arm behind the ribcage.
			var contact := smoothstep(.38, .96, draw)
			var rest := Transform3D(flat, center + flat * (Vector3(-s * .181, -.205, -.13) * size))
			other = rest.interpolate_with(other, contact)
			relax = lerpf(.74, relax, contact)
			helper = "load"
			linked = false
	return {"grip":grip, "other":other, "side":lead, "style":style, "helper":helper, "linked":linked,
		"relax":relax, "trigger":_weight(b) if ranged else 0.}
