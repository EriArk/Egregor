# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The isolated observation car. All geometry is ride-local. No collision,
## boarded residents, cargo, save entries, input callbacks or ship ticks.
const Lamps := preload("lamps.gd")
const ART := "res://assets/tram/tram_"
const CREW := "res://scripts/lantern/performer.gd"
const LIGHT_LAYER := 1 << 11
const SIDES := [-1., 1.]
var finish := ShaderMaterial.new()
var lights := Lamps.new()
var coils: Array[MeshInstance3D] = []
var passengers: Array[Node3D] = []
var escort: Node3D
var _next_pose := 0.


func piece(parent: Node3D, key: String, ink: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = key.to_pascal_case()
	part.mesh = load(ART + key + ".res")
	part.material_override = ink
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _place(actor: String, role: String, dye: String, at: Vector3, angle: float) -> void:
	var rider = load(CREW).new()
	rider.name = role.to_pascal_case()
	add_child(rider)
	rider.position = at
	rider.rotation.y = angle
	rider.dress("frontier/tram/" + role, actor, role, Color(dye), true)
	for mesh: MeshInstance3D in rider.find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = .39
	passengers.append(rider)


func _visitor(identity: String, role: int) -> void:
	var rider := preload("../riders/guest.gd").new()
	rider.name = "Companion"
	add_child(rider)
	rider.position = Vector3(.87, -.199, -2.4)
	rider.rotation.y = 1.82
	rider.build(identity, role, true)
	for mesh: MeshInstance3D in rider.find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = .39
	passengers.append(rider)


func mount(ship, identity := "", role := -1) -> void:
	var grain := preload("res://scripts/pier03/wharf/wharf.gd")._map("grain")
	finish.shader = preload("res://shaders/tram_enamel.gdshader")
	finish.set_shader_parameter(&"grain", grain)
	var panes := ShaderMaterial.new()
	panes.shader = preload("res://shaders/tram_glass.gdshader")
	panes.set_shader_parameter(&"grain", grain)
	piece(self, "body", finish)
	piece(self, "glass", panes)
	for side: float in SIDES:
		var coil := piece(self, "coil", finish)
		coil.position = Vector3(2.565 * side, -.191, 5.289)
		coils.append(coil)
	lights.mount(self)
	_place("Kimono_Female", "attendant", "218588", Vector3(0, -.067, -5.238), PI)
	if not identity.is_empty() and role >= 0:
		_visitor(identity, role)
	else:
		_place("Casual_Female", "botany", "438a78", Vector3(.87, -.199, -2.4), 1.82)
	_place("OldClassy_Male", "traveller", "c25d36", Vector3(.87, -.199, -.8), 2.)
	# Use the same exterior as on the shore, never the live hull. The
	# industrial variant uses its own builder to avoid touching cabin caches.
	if ship.get("exterior"):
		escort = ship.ExteriorScene.instantiate()
		escort.name = "Convoy"
		escort.detailed_ship = not ship.exterior.industrial
		add_child(escort)
		if ship.exterior.industrial:
			escort.switch_model(true, ShipInterior.new())
		escort.set_process(false)
		escort.set_propulsion(0., 0.)
	# The warm fill is private to the three seated actors and the escort.
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		g.layers = LIGHT_LAYER
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fill := DirectionalLight3D.new()
	fill.layers = LIGHT_LAYER
	fill.light_cull_mask = LIGHT_LAYER
	fill.basis = Basis.looking_at(Vector3(-.78, -.46, .375).normalized())
	fill.light_color = Color("ffdfbe")
	fill.light_energy = 1.16
	add_child(fill)


func _glance(t: float) -> void:
	var wave := smoothstep(4.31, 4.98, t) * (1. - smoothstep(6.18, 6.95, t))
	for i in passengers.size():
		var actor = passengers[i]
		if i == 0:
			actor.glance(t, .128 + .089 * sin(t * 1.39), .19 * sin(t * .885), .091)
			actor.reach_pair(Vector3(0, .303, -5.574), .167)
			continue
		var look := .21 * sin(t * .98 + float(i))
		var yaw := lerpf(look, -.236 if i == 1 else .24, wave)
		actor.glance(t, .087 * sin(t * 1.22 + float(i)), yaw, .052 - wave * .074)
		actor.hand(false, actor.position + actor.basis * Vector3(-.107, .157, .191))
		var grip := Vector3(.122, .16, .181)
		if i == 1:
			grip = grip.lerp(Vector3(.305 + .07 * sin(t * 10.7), .471, .12), wave)
		actor.hand(true, actor.position + actor.basis * grip)


func pose(t: float, drive: float) -> void:
	finish.set_shader_parameter(&"clock", t)
	finish.set_shader_parameter(&"drive", drive)
	lights.pose(t, drive)
	for i in 2:
		var coil := coils[i]
		coil.rotation.z = SIDES[i] * (t * 1.27 + t * smoothstep(.0, 4.4, t) * 1.84)
		coil.position.z = 5.258 + drive * .078
	if t >= _next_pose:
		_glance(t)
		_next_pose = t + (.027 if t > 4. and t < 8. else .085)
	if escort:
		# Draw abeam as we pass the saloon, then drop astern for handoff.
		var abeam := smoothstep(3.9, 8.23, t) * (1. - smoothstep(9.6, 11.73, t))
		var height := 5.43 + .51 * cos(t * 1.14) + 1.61 * abeam
		height += .54 * (1. - smoothstep(.0, 1.92, t))
		var tow := 10.47 + 3.45 * (1. - smoothstep(0., 3.58, t)) - 11.76 * abeam
		escort.position = Vector3(-15.6, height, tow + 1.23 * sin(t * .73))
		escort.rotation = Vector3(.07 * cos(t), .136, -.366 + .098 * sin(t * 1.16))
		escort.set_propulsion(0., .08 + .63 * drive)
		escort.ring_material.set_shader_parameter(&"cycle", fmod(t * .46, 1.))
