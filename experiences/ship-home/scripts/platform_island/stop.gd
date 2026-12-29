# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A passenger signal anchored to the active island depot. The Field owns
## the guests, the service, the conversation cameras and the time source.
const Landing := preload("landing.gd")
const INDICATOR := preload("res://shaders/platform_island/indicator.gdshader")
const ART := "res://assets/frontier/platform_island/"
const SLOTS := ["A","B","C","D","E","F"]
const HANDCRAFTS := {"loom":"c86978", "coolant":"42aec5", "glass":"73cebf"}
const REACH := 98.

var guest := Transform3D.IDENTITY
var resident := Transform3D.IDENTITY
var portrait := Transform3D.IDENTITY
var resident_portrait := Transform3D.IDENTITY
var _town: Node3D
var _post: MeshInstance3D
var _light: OmniLight3D
var _finish: ShaderMaterial
var _route: Array[int] = []
var _age := .0
var _rest := .0

func _close() -> void:
	if is_instance_valid(_post):
		_post.free()
	_town = null
	_finish = null
	_route.clear()

func build(shore, destinations: Array[int]) -> void:
	if not is_instance_valid(shore) or not shore.get(&"town") or shore.entry.get("kind") != "island":
		_close()
		return
	var current := SLOTS.find(str(shore.entry.key).get_file())
	var order: Array[int] = []
	for i in destinations:
		if i >= 0 and i < SLOTS.size() and i != current and i not in order:
			order.append(i)
	if current < 0 or order.is_empty():
		_close()
		return
	if is_instance_valid(_post) and _town == shore.town and order == _route:
		return
	_close()
	var plan: Landing.Survey = shore.town.plan
	if not plan or plan.key != shore.entry.key:
		return
	var place := Landing.new(plan)
	if place.lot.is_empty():
		return
	name = "IslandTramStop"
	_town = shore.town
	_route = order
	guest = place.guest
	portrait = place.portrait
	resident = place.resident
	resident_portrait = place.resident_portrait
	_post = MeshInstance3D.new()
	_post.name = "TicketWindow"
	_post.mesh = load(ART + plan.style + ".res")
	_post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_post.extra_cull_margin = .19
	_post.visibility_range_end = REACH
	add_child(_post)
	_post.transform = place.socket
	_finish = ShaderMaterial.new()
	_finish.shader = INDICATOR
	_post.material_override = _finish
	var panel: Transform3D = _post.mesh.get_meta("panel")
	_finish.set_shader_parameter("across", panel.basis.x)
	var ranks := PackedFloat32Array([-1.,-1.,-1.,-1.,-1.,-1.])
	ranks[current] = 6.
	for i in order.size():
		ranks[order[i]] = i
	_finish.set_shader_parameter("first", Vector3(ranks[0], ranks[1], ranks[2]))
	_finish.set_shader_parameter("last", Vector3(ranks[3], ranks[4], ranks[5]))
	_finish.set_shader_parameter("calls", float(order.size()))
	var craft: Dictionary = Landing.Survey.League.DISTRICTS.get(plan.craft, {})
	var dye := Color(craft.get("color", HANDCRAFTS.get(plan.craft, "60b9a6")))
	_finish.set_shader_parameter("braid", Vector3(dye.r, dye.g, dye.b))
	_light = OmniLight3D.new()
	_light.name = "PorchLamp"
	_post.add_child(_light)
	_light.position = panel * Vector3(-.56,.24,.23)
	_light.light_color = Color("ffce8d")
	_light.omni_range = 2.56
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 9.
	_light.distance_fade_length = 7.
	_age = (plan.key.hash() % 997) / 997. * 6.
	_rest = .0
	_paint()

func _paint() -> void:
	var day := clampf(float(_town.get(&"_day")), 0., 1.)
	_finish.set_shader_parameter("age", _age)
	_finish.set_shader_parameter("daylight", day)
	_light.light_energy = .035 + .77 * (1. - smoothstep(.06, .72, day))

func tick(dt: float, camera: Camera3D) -> void:
	if not is_instance_valid(_town) or dt <= .0 or not is_finite(dt) or not is_visible_in_tree() \
			or get_tree().paused:
		return
	_age += dt
	_rest -= dt
	if _rest > .0:
		return
	var d2 := .0
	if is_instance_valid(camera) and camera.is_inside_tree():
		d2 = camera.global_position.distance_squared_to(_post.global_position)
	_rest = .30 if d2 > 46.*46. else .085 if d2 > 19.*19. else .0
	if d2 < REACH*REACH:
		_paint()
