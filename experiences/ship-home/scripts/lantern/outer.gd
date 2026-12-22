# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Permanent Lantern exterior. Local y=0 is the existing walking surface on pad 01.
const Kit = preload("res://scripts/lantern/kit.gd")
const Orrery = preload("res://scripts/lantern/outer/orrery.gd")
const SALON := Vector3(-.965, Kit.SALON, 17.327)
const SIGNAL_X := 11.85
const SIGNAL_Z := .05
const SIDES := [-1., 1.]

static func mount(root: Node3D, flight) -> void:
	# The disc and the origin of the pressure vestibule belong to the flight
	# scene and the hall respectively. Only join these two surfaces here.
	Kit.mount(root, "outer/apron", 0.).lod_bias = .68
	Kit.mount(root, "outer/keel", 0.)
	Kit.mount(root, "outer/portal", 0.).lod_bias = .68
	Kit.mount(root, "outer/house", 0.)
	Kit.mount(root, "outer/watch", 195.)
	Kit.mount(root, "outer/siding", 0.)
	_walkways(root)
	_salon(root)
	_clearance(flight)
	_lamps(root)
	preload("lanterns.gd").build(root)

static func _walkways(root: Node3D) -> void:
	Kit.box(root, Vector3(0, -.225, 8.54), Vector3(8.36, .45, 1.32))
	Kit.box(root, Vector3(0, 2.713, 8.604), Vector3(3.472, 1.384, 1.146))
	for side: float in SIDES:
		# The outer arch flares from a 2.48 m mouth to the 1.96 m hatch.
		Kit.box(root, Vector3(side*2.133, .99, 8.62), Vector3(.723, 1.98, 1.116))
		Kit.box(root, Vector3(side*1.558, .99, 8.771), Vector3(.617, 1.98, .802))
		Kit.box(root, Vector3(side*3.252, .628, 9.103), Vector3(1.493, 1.256, .842))
		var tower := StaticBody3D.new()
		tower.collision_layer = 8
		tower.collision_mask = 0
		tower.position = Vector3(side*SIGNAL_X, -.39, SIGNAL_Z)
		root.add_child(tower)
		var shape := CollisionShape3D.new()
		var envelope := CylinderShape3D.new()
		envelope.height = 6.28
		envelope.radius = 1.35
		shape.shape = envelope
		tower.add_child(shape)
		Kit.box(root, Vector3(side*9.939,-.194,SIGNAL_Z), Vector3(2.41,.388,1.778))
		for edge: float in SIDES:
			Kit.box(root, Vector3(side*9.85,.334,SIGNAL_Z+edge*.813), Vector3(2.14,.668,.092))
	# Leave the opposite quarter open for the working ferry and boarding gate.
	var rail := PackedVector2Array()
	for angle: float in [.105, .268, .435, .602, .769, .936, 1.08]:
		rail.append(Vector2(-8.837*cos(angle), 8.837*sin(angle)))
	rail.append(Vector2(-4.15, 8.94))
	for i in range(1, rail.size()):
		var centre := rail[i-1].lerp(rail[i], .5)
		var edge := rail[i]-rail[i-1]
		var wall := Kit.box(root, Vector3(centre.x,.33,centre.y), Vector3(edge.length()+.02,.66,.084))
		wall.rotation.y = -edge.angle()

static func _clearance(flight) -> void:
	# Aircraft queries run in chart coordinates. The parent of the apron is
	# offset vertically, so use the registered touchdown plane directly.
	var at: Vector3 = flight.BERTHS[0] + Vector3.UP*flight.GROUND_Y
	for side: float in SIDES:
		flight.solid(at+Vector3(side*SIGNAL_X,-.455,SIGNAL_Z), Vector3(2.74,6.45,2.74))
		flight.solid(at+Vector3(side*9.56,-1.267,SIGNAL_Z), Vector3(2.24,3.942,1.86))
	# The terminal itself and the two working pressure doors belong to the hall.
	flight.solid(at+Vector3(0,1.679,8.64), Vector3(4.958,3.358,1.32))
	flight.solid(at+Vector3(-.965,4.689,17.327), Vector3(11.994,4.033,14.238))
	flight.solid(at+Vector3(.721,8.768,13.278), Vector3(2.186,4.474,2.186))
	flight.solid(at+Vector3(0,2.967,25.524), Vector3(8.67,.973,2.968))
	flight.solid(at+Vector3(0,-1.446,16.37), Vector3(7.12,2.926,16.11))
	flight.solid(at+Vector3(9.021,-.845,17.471), Vector3(10.232,3.53,8.18))
	flight.solid(at+Vector3(6.9,1.37,17.2), Vector3(2.016,2.79,4.622))
	flight.solid(at+Vector3(9.616,1.955,17.688), Vector3(3.447,4.09,3.375))
	flight.solid(at+Vector3(11.803,3.71,17.33), Vector3(5.147,3.11,1.654))

static func _lamp(group: Node3D, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.18
	group.add_child(lamp)

static func _lamps(root: Node3D) -> void:
	# Small local lights pick up passing hulls and visitors. The light baked
	# into the windows, signal domes and landing sectors stays on at range.
	var group := Node3D.new()
	group.name = "ApronLights"
	group.hide()
	root.add_child(group)
	_lamp(group, Vector3(0,1.956,7.624), Color("ffba76"), 1.82, 4.08)
	_lamp(group, Vector3(.721,7.955,12.414), Color("ffc17e"), 1.48, 4.352)
	_lamp(group, Vector3(12.39,4.399,15.618), Color("ffdda7"), 2.492, 5.434)
	for side: float in SIDES:
		_lamp(group, Vector3(-.965+side*3.98,4.973,11.899), Color("ffb367"), .984, 3.371)

static func lights(root: Node3D, on: bool) -> void:
	root.get_node("ApronLights").visible = on
	root.get_node("Orrery").set_process(on)


static func _salon(root: Node3D) -> void:
	# Only the central span meets the lift. The side strips terminate under
	# the rounded curtain wall instead of extending into space at the corners.
	Kit.deck(root, SALON+Vector3.DOWN*.089, Vector3(7.16,.178,14.024))
	Kit.box(root, SALON+Vector3.UP*2.25, Vector3(7.16,.12,13.69))
	for side: float in SIDES:
		for j in 4:
			var x := (j+.5)*.581
			var z := 4.681+sqrt(2.324*2.324-pow(j*.581,2.))
			var at := SALON+Vector3(side*(3.58+x),0,0)
			Kit.box(root, at+Vector3.DOWN*.089, Vector3(.581,.178,2*z))
			Kit.box(root, at+Vector3.UP*2.25, Vector3(.581,.12,2*z-.275))
		_pane(root, Vector2(-3.58,side*6.901), Vector2(3.58,side*6.901))
		_pane(root, Vector2(side*5.8,-4.681), Vector2(side*5.8,4.681))
		for end: float in SIDES:
			var corner := Vector2(3.58*side,4.681*end)
			var start := corner+Vector2(2.22*side,0.)
			for i in range(1,7):
				var a := PI*i/12.
				var next := corner+Vector2(2.22*side*cos(a),2.22*end*sin(a))
				_pane(root, start, next)
				start = next
			_table(root, Vector3(2.475*side,0,5.78*end), 0.)
			_table(root, Vector3(4.88*side,0,2.75*end), PI*.5)
			Kit.box(root, SALON+Vector3(4.576*side,.24,5.371*end), Vector3(.47,.48,.47))
		Kit.box(root, SALON+Vector3(5.22*side,.365,0.), Vector3(.514,.73,1.472))
		_instrument(root,side)
	var model := Orrery.new()
	model.build()
	root.add_child(model)
	# Keep the circular aisle clear. Only the raised instrument base is solid.
	var plinth := StaticBody3D.new()
	plinth.position = Vector3(.44,Kit.SALON+.623,17.37)
	plinth.collision_layer = 8
	plinth.collision_mask = 0
	root.add_child(plinth)
	var shape := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = 1.019
	drum.height = 1.246
	shape.shape = drum
	plinth.add_child(shape)

static func _pane(root: Node3D, a: Vector2, b: Vector2) -> void:
	var mid := a.lerp(b,.5)
	var edge := b-a
	var glass := Kit.box(root, SALON+Vector3(mid.x,1.09,mid.y),
			Vector3(edge.length()+.023,2.21,.088), true)
	glass.rotation.y = -edge.angle()

static func _table(root: Node3D, at: Vector3, angle: float) -> void:
	var base := SALON+at
	var axis := Vector3.RIGHT.rotated(Vector3.UP,angle)
	Kit.box(root, base+Vector3.UP*.295, Vector3(.738,.59,.738))
	for s: float in SIDES:
		var chair := base+axis*s*.785
		Kit.box(root, chair+Vector3.UP*.182, Vector3(.588,.364,.656)).rotation.y = angle
		Kit.box(root, chair+axis*s*.284+Vector3.UP*.572, Vector3(.129,.416,.526)).rotation.y = angle

static func _instrument(root: Node3D, side: float) -> void:
	var foot := SALON+Vector3(0,0,5.899*side)
	Kit.box(root, foot+Vector3.UP*.501, Vector3(.447,1.002,.447))
	var fork := Kit.mount(root,"outer/_fork",118.)
	fork.name = "TelescopeFront" if side<0 else "TelescopeRear"
	fork.position = foot+Vector3.UP*1.182
	fork.rotation.y = 0. if side<0 else PI
	var tube := Kit.mount(fork,"outer/_tube",118.)
	tube.name = "Barrel"
	tube.rotation.x = .136

static func upper_lights(room) -> void:
	# Narrow throws pick out readers by the windows without bleaching the
	# glass, with a subtle cool rim on the central instrument and its atlas.
	for side: float in SIDES:
		for end: float in SIDES:
			var p := SALON+Vector3(side*3.391,2.039,end*4.075)
			room.light(p, p+Vector3(-side*.282,-1.449,end*.294), Color("ffdaac"), 1.63, 3.934)
		var at := SALON+Vector3(.185,2.041,side*3.419)
		room.light(at, at+Vector3(.115,-1.604,-side*.379), Color("ffcd92"), 1.21, 3.706)
		var scope := SALON+Vector3(.347,2.085,side*5.32)
		room.light(scope, scope+Vector3(-.347,-.939,side*.579), Color("ffdda8"), 1.49, 1.866)
	room.light(SALON+Vector3(1.922,2.006,.754), SALON+Vector3(1.327,.532,.037),
			Color("bff1fa"), .882, 2.41)
