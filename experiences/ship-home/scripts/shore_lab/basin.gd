# SPDX-License-Identifier: GPL-3.0-or-later
extends "rig.gd"
## Nevi's basin and the insulated prism plate behind it. The raised motifs
## are a physical record of progress. Surface waves start at the actual hit.
const Spell = preload("res://addons/avatar/items/spell_motion.gd")
const WATER := Vector3(0, .727, .052)
const NODE := Vector3(0, 1.245, -.535)
const RADIUS := .626
const PLATE_RADIUS := .193
const STAND := Vector3(0, 0, 1.49)
const ORCHID := Color("8151ad")
const TILE_BLUE := Color("256486")
const SURFACE := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec4 wave; // Local impact XZ, elapsed phase, amplitude
uniform vec4 tint : source_color = vec4(0.45, 1., 0.95, 1.);
varying vec2 pool;
void vertex() {
	pool = VERTEX.xz;
}
void fragment() {
	float r = length(pool);
	vec2 delta = pool - wave.xy;
	float d = length(delta);
	float swell = sin(30.0 * d - wave.z) * wave.w;
	float moving = smoothstep(.64, .98, swell) * (1. - smoothstep(.52, .62, r));
	float rim = smoothstep(.545, .635, r);
	float still = .5 + .5 * sin(r*57. + .7*sin(pool.x*17. + pool.y*4.));
	vec3 deep = mix(vec3(.012,.075,.17), vec3(.042,.39,.42), r*1.5);
	float curve = sin(46.*pool.x+9.*pool.y+2.*cos(pool.y*21.));
	float fleck = smoothstep(.89,1.,curve*still);
	vec3 glint = tint.rgb*(moving*.88 + rim*.29 + .12*fleck + .07*still);
	vec3 slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(delta.x, 0., delta.y);
	NORMAL = normalize(NORMAL + slope * swell * .17);
	ALBEDO = deep + glint*.28;
	EMISSION = deep*.36 + glint;
	METALLIC = .28;
	ROUGHNESS = .27;
}
"""
var _surface: ShaderMaterial
var _wave := Vector4.ZERO
var _sent_tone := Color.TRANSPARENT
var _opening := 0.
var _discharge := 0.
var _phase := 0.
var _float_time := 0.
var _bloom_time := 0.
var _outgoing := false
var _form := -1
var _element := -1
var _charge := 0.
var _impact := Vector3.ZERO
var _power := 0.
var _paired := false
var _change := false
var _mark := 0.
var _tone := INLAY
var _focus := ""
var _focus_left := 0.


func _init(site: Transform3D, layer: int, swatch: Array) -> void:
	super("nevi", site, layer, swatch)


func build() -> void:
	_stonework()
	_iris()
	_plate()
	_surface_mesh()
	_flow_meter()
	_motifs()


func _stonework() -> void:
	var axis := WATER - Vector3.UP * WATER.y
	drum(axis + Vector3.UP * .055, .759, .11, ROCK, STONE, .707, 12)
	drum(axis + Vector3.UP * .118, .692, .063, paint, ENAMEL, .63, 12)
	drum(axis + Vector3.UP * .248, .477, .252, plaster.darkened(.18), TILE, .368, 12)
	drum(axis + Vector3.UP * .438, .402, .204, CU, METAL, .641, 16)
	drum(axis + Vector3.UP * .608, .632, .178, paint, ENAMEL, .731, 24)
	hoop(axis + Vector3.UP * .536, Vector3.UP, .668, .072, .037, GOLD, METAL, 24)
	hoop(axis + Vector3.UP * .691, Vector3.UP, .753, .139, .063, BONE, TILE, 24)
	hoop(axis + Vector3.UP * .724, Vector3.UP, .733, .019, .012, CU, METAL, 24)
	hoop(axis + Vector3.UP * .726, Vector3.UP, .641, .019, .014, GOLD, METAL, 24)
	# The walking surface and official spell ray end just below the water.
	var hull := CollisionShape3D.new()
	var vessel := CylinderShape3D.new()
	vessel.height = .711
	vessel.radius = .745
	hull.shape = vessel
	hull.position = axis + Vector3.UP * .3555
	body.add_child(hull)
	for j in 12:
		var n := Vector3.BACK.rotated(Vector3.UP, TAU * j / 12.)
		var tangent := Vector3.UP.cross(n)
		var foot := axis + n * .625 + Vector3.UP * .114
		var lip := axis + n * .704 + Vector3.UP * .658
		rod(foot, lip, .026, GOLD if j % 2 == 0 else PLATE, METAL, .019)
		var bud := axis + n * .702 + Vector3.UP * .562
		petal(bud, lip + n * .024, tangent * .066, n * .062, accent if j % 2 else ORCHID, ENAMEL)
		var tile := WATER + n * .68
		rod(tile - Vector3.UP * .01, tile + Vector3.UP * .013, .031, accent, ENAMEL, .019, 6)
		if j % 2 == 0:
			petal(foot - n * .021, foot + Vector3.UP * .346 - n * .093,
				tangent * .109, n * .046, ORCHID, GLASS)


func _iris() -> void:
	# Folded ceramic blades open over the water after a successful cast.
	for side: float in SIDES:
		var shoe := Vector3(side * .492, .128, -.546)
		var hinge := Vector3(side * .462, .917, -.667)
		var pin := Vector3(side * .301, 1.414, -.689)
		var tip := Vector3(side * .055, 1.662, -.68)
		drum(shoe, .13, .253, PLATE, METAL, .077)
		rod(shoe, hinge, .053, CU, METAL, .037)
		rod(hinge, pin, .043, GOLD, METAL, .026)
		rod(pin, tip, .03, GOLD, METAL, .013)
		begin_part()
		petal(Vector3.ZERO, tip - hinge, Vector3(.105 * side, .065, 0), Vector3.BACK * .074, paint, ENAMEL)
		petal(Vector3.ZERO, Vector3(.64 * side, 1.286, -.631) - hinge,
			Vector3.RIGHT * .092, Vector3.BACK * .054, accent)
		end_part("east" if side > 0 else "west", hinge, true)
		rod(hinge, hinge + Vector3.BACK * .123, .082, GOLD, METAL, .043, 8)
		var elbow := hinge + Vector3.BACK * .126
		rod(elbow, elbow + Vector3.BACK * .022, .033, light, LIT)
		wire(PackedVector3Array([elbow, Vector3(side * .461, .812, -.453),
			Vector3(side * .412, .733, -.453)]), .015, CU)
		rod(tip, Vector3(0, 1.676, -.68), .019, CU)
		# Braces are part of the rear support, clear of the eye-to-disk ray.
		solid(Vector3(side * .469, .561, -.631), Vector3(.094, 1.02, .116))
	rod(Vector3(0, 1.68, -.68), Vector3(0, 1.458, -.594), .028, CU)
	rod(Vector3(0, 1.686, -.68), Vector3(0, 1.764, -.68), .063, accent, GLASS, .009, 6)


func _plate() -> void:
	var hub := NODE + Vector3.FORWARD * .049
	bearing(hub, Vector3.BACK, .268, ORCHID)
	rod(hub + Vector3.FORWARD * .069, NODE, .211, INK, METAL, .204, 20)
	# Recessed disk leaves room for aim and a second beam above the water.
	solid(hub + Vector3.FORWARD * .015, Vector3(.392, .392, .091))
	hoop(NODE, Vector3.BACK, PLATE_RADIUS, .019, .015, GOLD, METAL, 24)
	for i in 3:
		var n := Vector3.UP.rotated(Vector3.BACK, TAU * i / 3.)
		petal(NODE + n * .039, NODE + n * .161, n.cross(Vector3.BACK) * .051,
			Vector3.BACK * .024, TILE_BLUE, ENAMEL)
	begin_part()
	hoop(Vector3.ZERO, Vector3.BACK, .176, .017, .01, INLAY, LIT, 16)
	end_part("sight", NODE + Vector3.BACK * .031)
	begin_part()
	for j in 3:
		var n := Vector3.UP.rotated(Vector3.BACK, TAU * j / 3.)
		rod(n * .102, n.rotated(Vector3.BACK, TAU / 3.) * .102, .013, Color("f8a4ff"), LIT)
		rod(n * .12, n * .164, .01, IVORY, LIT)
	end_part("mark", NODE + Vector3.BACK * .046)
	begin_part()
	for j in 6:
		var n := Vector3.UP.rotated(Vector3.BACK, TAU * j / 6.)
		var next := n.rotated(Vector3.BACK, TAU / 3.)
		rod(n * .137, next * .137, .008, INLAY if j % 2 else IVORY, LIT)
		petal(n * .215, n * .302, n.cross(Vector3.BACK) * .024, Vector3.BACK * .014, IVORY, METAL)
	end_part("woven", NODE + Vector3.BACK * .033)
	begin_part()
	for s: float in SIDES:
		wire(PackedVector3Array([NODE + Vector3(s * .103, -.103, .037),
			Vector3(s * .222, 1.04, -.361), Vector3(s * .164, .981, -.363),
			Vector3(s * .26, .859, -.233), WATER + Vector3(.248 * s, .03, -.201)]),
			.013, INLAY if s > 0. else IVORY, LIT)
	end_part("discharge")


func _surface_mesh() -> void:
	begin_part()
	drum(Vector3.DOWN * .003, RADIUS, .006, TILE_BLUE, GLASS, -1., 32)
	var pool := end_part("water", WATER, true)
	var ripples := Shader.new()
	ripples.code = SURFACE
	_surface = ShaderMaterial.new()
	_surface.shader = ripples
	pool.material_override = _surface
	# Inlaid water colour remains when the costly close material fades out.
	drum(WATER - Vector3.UP * .019, RADIUS, .018, TILE_BLUE, GLASS, -1., 24)


func _flow_meter() -> void:
	begin_part()
	hoop(Vector3.ZERO, Vector3.UP, .579, .013, .009, INLAY, LIT, 32)
	end_part("attention", WATER + Vector3.UP * .012)
	begin_part()
	for j in 3:
		var n := Vector3.BACK.rotated(Vector3.UP, TAU * j / 3.)
		var base := n * .101
		petal(base, base + Vector3.UP * .176 - n * .065, Vector3.UP.cross(n) * .041,
			n * .024, accent)
	hoop(Vector3.ZERO, Vector3.UP, .159, .012, .012, light.lerp(BONE, .37), LIT, 18)
	end_part("flow", WATER)
	begin_part()
	for j in 6:
		var n := Vector3.BACK.rotated(Vector3.UP, TAU * j / 6.)
		rod(n * .327, n * .418, .01, INLAY, LIT)
		rod(n * .432, n * .463, .009, IVORY, LIT)
	hoop(Vector3.ZERO, Vector3.UP, .315, .012, .014, accent, GLASS, 24)
	end_part("pattern", WATER + Vector3.UP * .013)
	for name: String in ["guide", "channel", "release", "wand"]:
		var i := ["guide", "channel", "release", "wand"].find(name)
		var n := Vector3.BACK.rotated(Vector3.UP, (i - 1.5) * .194)
		var socket := WATER + n * .744 + Vector3.DOWN * .109
		rod(socket - n * .06, socket, .053, GOLD, METAL, .046, 8)
		begin_part()
		rod(socket, socket + n * .021, .035, IVORY if i == 3 else INLAY, LIT, .021, 6)
		end_part(name)


func _motifs() -> void:
	# Five silhouettes can be superposed for every pair known to the SDK.
	# They have distinct heights, with no coplanar sheets or screen overlays.
	for kind_id in Spell.ELEMENTS.size():
		begin_part()
		var tone: Color = Spell.Fields.COLORS[kind_id]
		for j in 6:
			var n := Vector3.BACK.rotated(Vector3.UP, TAU * (j + kind_id * .13) / 6.)
			var crosswise := Vector3.UP.cross(n)
			match kind_id:
				Spell.Element.FROST:
					rod(n * .027, n * .376, .011, tone, LIT, .004)
					for s: float in SIDES:
						rod(n * .178, n * .265 + crosswise * .073 * s, .01, tone, LIT, .004)
					petal(n * .26, n * .37 + Vector3.UP * .125, crosswise * .033, Vector3.UP * .026, tone)
				Spell.Element.ARC:
					var next := n.rotated(Vector3.UP, TAU / 6.)
					wire(PackedVector3Array([n * .318, n * .137 + Vector3.UP * .157,
						next * .264 + Vector3.UP * .09, next * .318]), .012, tone, LIT)
				Spell.Element.FIRE:
					var end := n * .191 + crosswise * .086 + Vector3.UP * (.236 + .04 * (j % 2))
					petal(n * .273, end, crosswise * .037, n * .061, tone)
					rod(n * .092, end - Vector3.UP * .11, .018, tone, LIT, .002, 5)
				Spell.Element.WIND:
					var chain := PackedVector3Array()
					for i in 5:
						chain.append(n.rotated(Vector3.UP, .264 * i) * (.117 + .061 * i)
							+ Vector3.UP * (.015 + .021 * i))
					wire(chain, .009, tone, LIT)
					petal(chain[2], chain[4], n * .024, Vector3.UP * .026, tone)
				Spell.Element.GROWTH:
					petal(n * .028, n * .313 + Vector3.UP * .129, crosswise * .108,
						Vector3.UP * .064, tone, LEAF)
					petal(n * .028, n * .163 + Vector3.UP * .222, crosswise * .06,
						Vector3.UP * .086, IVORY, ENAMEL)
		end_part("element" + str(kind_id), WATER + Vector3.UP * (.04 + .012 * kind_id))


func targets() -> Array[Dictionary]:
	return [
		Sight.face("basin", root.transform, WATER, Vector2.ONE * RADIUS, Vector3.UP),
		Sight.face("node", root.transform, NODE, Vector2.ONE * PLATE_RADIUS)]


func arrange(events: Array) -> void:
	for key: String in ["guide", "channel", "release", "wand"]:
		parts[key].visible = key in events
	_change = "effect" in events
	_paired = "weave" in events
	parts.pattern.visible = _change
	parts.woven.visible = _paired


func illuminate(id: String) -> void:
	_focus = id
	_focus_left = .18


func start_flow(at: Vector3, amount: float) -> void:
	_impact = root.transform.affine_inverse() * at - WATER
	_outgoing = true
	_power = clampf(.76 + amount * .092, .76, 1.)
	_tone = INLAY
	_float_time = 0.


func end_flow(success: bool) -> void:
	if _outgoing:
		_float_time = .85 if success else 0.
		_outgoing = false
		_phase = 0.


func mark(seconds: float) -> void:
	_mark = seconds
	parts.mark.visible = seconds > 0.


func marked() -> bool:
	return _mark > 0.


func respond(at: Vector3, cast: Spell, paired: bool) -> void:
	_outgoing = false
	_impact = root.transform.affine_inverse() * at - WATER
	_impact.y = 0.
	_impact = _impact.limit_length(.57)
	_phase = 0.
	_form = cast.form
	_element = cast.element
	_charge = cast.charge / 100.
	_tone = Spell.Fields.COLORS[_element]
	_float_time = 2.1 + _charge
	_bloom_time = 4. + _charge
	if paired:
		mark(0.)
		_discharge = 1.12


func reset() -> void:
	_outgoing = false
	_float_time = 0.
	_bloom_time = 0.
	_focus_left = 0.
	_element = -1
	_opening = 0.
	parts.west.rotation.z = 0.
	parts.east.rotation.z = 0.
	_discharge = 0.
	_form = -1
	_phase = 0.
	_tone = INLAY
	_impact = Vector3.ZERO
	mark(0.)
	play("")


func animate(dt: float, near: bool, reduced: bool) -> void:
	advance(dt, reduced)
	_mark = maxf(0., _mark - dt)
	_focus_left = maxf(0., _focus_left - dt)
	_float_time = maxf(0., _float_time - dt)
	_bloom_time = maxf(0., _bloom_time - dt)
	_discharge = maxf(0., _discharge - dt)
	parts.discharge.visible = _discharge > 0.
	var target := .237 if _change else 0.
	if _opening != target:
		_opening = move_toward(_opening, target, dt * .48) if near and not reduced else target
		parts.west.rotation.z = _opening
		parts.east.rotation.z = -_opening
	parts.mark.visible = _mark > 0.
	parts.woven.visible = _paired and _mark <= 0.
	var id := demonstration if demo_left > 0. else (_focus if _focus_left > 0. else "")
	parts.sight.visible = id in ["node", "weave"]
	parts.attention.visible = id in ["basin", "release"]
	var preview := demonstration == "basin" or (demonstration == "release" and demo_left > 1.6)
	var channel := _outgoing or preview
	var live := _float_time > 0. or channel
	var peak := _power if _outgoing else (1. if preview else minf(1., _float_time * 1.2))
	if near and not reduced and live:
		_phase = fposmod(_phase + 6. * dt, TAU)
	var wave := 1.24 if reduced else _phase
	var contact := Vector3.ZERO if preview else _impact
	var ripple := Vector4(contact.x, contact.z, wave, peak if live else 0.)
	if _wave != ripple:
		_wave = ripple
		_surface.set_shader_parameter("wave", ripple)
	var tone := _tone.lerp(TILE_BLUE, .33) if reduced else _tone
	if _sent_tone != tone:
		_sent_tone = tone
		_surface.set_shader_parameter("tint", tone)
	parts.flow.visible = channel
	if channel:
		var pivot := contact.limit_length(.411)
		var rise := 0. if reduced else .027 * sin(_phase)
		parts.flow.position = WATER + pivot + Vector3.UP * (.059 + rise)
		parts.flow.rotation.y = 0. if reduced else _phase
	var blooming := _bloom_time > 0. and _element >= 0
	var pair := Spell.Fields.parts(_element) if blooming else Vector2i(-1, -1)
	var scale := .78 + .27 * _charge
	if blooming and not reduced and near:
		scale *= lerpf(.86, 1., smoothstep(0., .27, 4. + _charge - _bloom_time))
	var stretch := 1.53 if _form == Spell.Form.LINK else 1.
	if _form == Spell.Form.RING:
		scale *= 1.19
	for i in Spell.ELEMENTS.size():
		var part := parts["element" + str(i)]
		part.visible = i == pair.x or i == pair.y
		if part.visible:
			var spin := 0. if reduced else clock * (2. if i == Spell.Element.WIND else .3)
			part.transform = Transform3D(Basis(Vector3.UP, spin).scaled(Vector3(scale, stretch, scale)),
				WATER + Vector3.UP * (.034 + i * .011))
