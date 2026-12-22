# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lantern Station, berth 01. The terminals, doors and stock keep their original
## owners. Only this hall uses the side opening into the passenger concourse.
const Kit = preload("res://scripts/lantern/kit.gd")
const Foundry = preload("res://scripts/foundry_bench.gd")
const Line = preload("res://scripts/public_line.gd")
const Journey = preload("res://scripts/ferry_journey.gd")
const GOLD = Color("ffdb99")
const PAPER = Color("ffe9b6")


static func build(room, flight) -> void:
	Kit.mount(room, "hall/shell", 0.)
	Kit.mount(room, "hall/airlock", 0.)
	Kit.mount(room, "hall/dispatch", 175.)
	Kit.mount(room, "hall/warehouse", 95.)
	Kit.mount(room, "hall/seating", 110.)
	_hull(room)
	_furniture(room)
	_signs(room)
	_lights(room)

	var world = flight.avionics.world
	var contact: int = room.R.BERTH_CONTACT[room.port]
	room.service_title = world.port_service(contact).get("title", "")
	var bench: Node3D = room.art.fixture_mount(room, room.BENCH_FLOOR, room.BENCH_SCALE)
	room.foundry = Foundry.new()
	bench.add_child(room.foundry)
	room.foundry.build(room.art, room.PORTS[room.port][3])
	for brief: Array in world.survey.BRIEFS.values():
		if brief[0] == contact:
			room.fit_survey_counter()
			break
	refresh(room, world)


static func door(leaf: AnimatableBody3D, side: int) -> void:
	var panel := Kit.mount(leaf, "hall/_leaf", 110.)
	if side < 0:
		panel.rotation.y = PI


static func _hull(room) -> void:
	# The two slabs meet the apron at 9.18 and the western wing at x=-4.
	for span: Vector3 in [Vector3(9.18, 13., 3.68), Vector3(13., 26.56, 8.)]:
		var z := (span.x + span.y) * .5
		Kit.box(room, Vector3(0, -.17, z), Vector3(span.z, .34, span.y-span.x))
		var ceiling := Vector3(0, 2.60, z)
		var size := Vector3(span.z, .16, span.y-span.x)
		if span.x >= 13.:
			Kit.deck(room, ceiling, size)
		else:
			Kit.box(room, ceiling, size)
	Kit.box(room, Vector3(0, 1.34, 26.44), Vector3(7.72, 2.68, .24))
	for z: float in room.LOCKS:
		for side: float in [-1., 1.]:
			if z == room.LOCKS[0]:
				Kit.box(room, Vector3(side*1.41, 1.34, z), Vector3(.86, 2.68, .415))
			else:
				# The garden and harbourmaster are on the hall side of the
				# sealed vestibule. Both open arches are 1.28m wide.
				Kit.box(room, Vector3(side*1.65, 1.34, z), Vector3(1.34, 2.68, .416))
				Kit.box(room, Vector3(side*3.8, 1.34, z), Vector3(.4, 2.68, .416))
		Kit.box(room, Vector3(0, 2.30, z), Vector3(3.68 if z == room.LOCKS[0] else 8., .76, .387))
	for side: float in [-1., 1.]:
		Kit.box(room, Vector3(side*1.744, 1.34, 11.175), Vector3(.191, 2.68, 3.34))
		var spans := [13., 13.23, 16.82, 17.06, 20.49, 21., 26.24, 26.56]
		if side < 0:
			spans = [13., 13.23, 15.16, 17.10, 20.57, 24.68, 26.24, 26.56]
		for i in range(spans.size()-1):
			var depth: float = spans[i+1] - spans[i]
			var centre := Vector3(side*3.926, 0, (spans[i]+spans[i+1])*.5)
			if side < 0 and i == 3:
				Kit.box(room, centre + Vector3.UP*2.46, Vector3(.312, .44, depth))
			elif i % 2 == 1:
				Kit.box(room, centre + Vector3.UP*.31, Vector3(.18, .62, depth))
				Kit.box(room, centre + Vector3.UP*1.46, Vector3(.125, 1.68, depth), true)
				Kit.box(room, centre + Vector3.UP*2.49, Vector3(.18, .38, depth))
			else:
				Kit.box(room, centre + Vector3.UP*1.34, Vector3(.194, 2.68, depth))

	# The envoy walks through at x=.30 and the freight route runs at x=0.
	Kit.box(room, Vector3(-2.526, 1.34, 20.69), Vector3(2.652, 2.68, .463))
	Kit.box(room, Vector3(-.285, 2.364, 20.69), Vector3(1.83, .632, .463))
	Kit.box(room, Vector3(3.389, 1.34, 20.69), Vector3(.928, 2.68, .379))
	Kit.box(room, Vector3(1.88, 2.282, 20.83), Vector3(2.50, .796, 1.48))
	for side: float in [-1., 1.]:
		Kit.box(room, Vector3(1.88+side*1.146, .967, 20.85), Vector3(.208, 1.934, 1.414))
	Kit.box(room, Vector3(1.88, .3225, 20.292), Vector3(2.325, .645, .574))
	Kit.box(room, Vector3(1.88, .065, 20.853), Vector3(2.089, .13, .643))
	Kit.box(room, Vector3(1.88, 1.04, 21.359), Vector3(2.087, 2.08, .426))


static func _furniture(room) -> void:
	for point: Vector3 in [room.DEPARTURES, room.SERVICE_COUNTER]:
		Kit.box(room, point, Vector3(.302, 1.385, 1.416))
	Kit.box(room, Vector3(-2.011, 1.109, 20.461), Vector3(.819, 1.136, .234))
	Kit.box(room, Vector3(3.47, .169, 17.91), Vector3(.636, .338, 2.836))
	Kit.box(room, Vector3(3.727, .546, 17.91), Vector3(.201, .482, 2.81))
	Kit.box(room, Vector3(3.015, .08, 17.673), Vector3(.341, .16, .471))
	Kit.box(room, Vector3(2.931, .223, 16.606), Vector3(.473, .446, .254)).rotation.y = -1.957
	Kit.box(room, Vector3(3.383, .291, 19.708), Vector3(.49, .582, .49))
	Kit.box(room, Vector3(3.607, .609, 22.38), Vector3(.663, 1.218, 2.398))
	Kit.box(room, room.BENCH_FLOOR + Vector3.UP*.345, Vector3(2.32, .69, .754))


static func _signs(room) -> void:
	room.art.label(room, "AIRLOCK", Vector3(0, 2.233, 9.654), 0., 38, GOLD)
	room.art.label(room, "LANTERN STATION", Vector3(0, 2.233, 12.696), PI, 31, PAPER)
	room.art.label(room, "BERTH 01", Vector3(0, 2.233, 13.304), 0., 38, PAPER)
	room.art.label(room, "OPERATIONS", Vector3(-1.319, .93, 11.72), PI*.5, 32, PAPER)
	room.art.label(room, "DEPARTURES", Vector3(1.319, .93, 11.18), -PI*.5, 32, PAPER)
	room.art.label(room, "ARRIVALS", Vector3(-.285, 2.253, 21.029), 0., 32, GOLD)
	room.art.label(room, "FREIGHT  /  DISPATCH", Vector3(3.278, 1.145, 22.38), -PI*.5, 25, PAPER)
	room.art.label(room, "BERTH 01   /   FREIGHT", Vector3(-4.131, 2.26, 18.835), -PI*.5, 29, GOLD)
	room.art.label(room, "LOUNGE   /   WORKSHOP", Vector3(-3.616, 2.278, 19.563), PI*.5, 24, GOLD)
	# Clock is recessed in the upper centre cubby, above the handover area.
	var clock := Node3D.new()
	clock.name = "DispatchClock"
	clock.position = Vector3(1.88, 1.77, 21.127)
	clock.rotation.y = PI
	room.add_child(clock)
	_hand(clock, "Hours", .056, .011, Color("203139"))
	_hand(clock, "Minutes", .082, .007, Color("aa4432"))

	var line := Line.pier_for(0)
	var title: String = Line.NAMES[line].to_upper() + "   /   PIER " + Line.PIERS[line]
	var destination: String = room.R.CONTACTS[Line.other(0, line)].name
	_board_line(room, 1.290, title, 25, GOLD)
	_board_line(room, 1.187, destination, 23, PAPER)
	_board_line(room, .967, "", 24, GOLD).name = "WillowSchedule"


static func _hand(clock: Node3D, key: String, span: float, width: float, color: Color) -> void:
	var pivot := Node3D.new()
	pivot.name = key
	clock.add_child(pivot)
	var hand := MeshInstance3D.new()
	var beam := BoxMesh.new()
	beam.size = Vector3(width, span, .004)
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	# Surface material leaves the live hand out of the static hull merge.
	beam.material = finish
	hand.mesh = beam
	hand.position = Vector3(0, span*.40, .009 + .006*pivot.get_index())
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(hand)


static func _board_line(room, y: float, text: String, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.position = Vector3(-2.011, y, 20.341)
	label.rotation.y = PI
	label.text = text
	label.pixel_size = .0023
	label.font_size = size
	label.outline_size = 0
	label.double_sided = false
	label.modulate = color
	room.add_child(label)
	return label


static func refresh(room, world) -> void:
	var now: int = world.now
	var line := Line.pier_for(0)
	var wait := Line.wait_at(0, now, line)
	var run := Line.service(now+wait, line)
	var current := "Boarding" if wait == 0 else "Opens in " + Journey.clock(wait)
	var times := current + "\nDeparts in " + Journey.clock(run.leave-now)
	var panel := room.get_node("WillowSchedule") as Label3D
	if panel.text != times:
		panel.text = times
	var hour := room.get_node("DispatchClock/Hours") as Node3D
	var minute := room.get_node("DispatchClock/Minutes") as Node3D
	hour.rotation.z = -TAU * float(now%43200) / 43200.
	minute.rotation.z = -TAU * float(now%3600) / 3600.


static func _lights(room) -> void:
	room.light(Vector3(0, 2.352, 11.14), Vector3(.062, .72, 11.68), Color("ffddae"), 1.72, 4.2)
	room.light(Vector3(.31, 2.379, 14.85), Vector3(-.3, .7, 16.2), Color("ffdeb2"), 2.22, 5.6)
	room.light(Vector3(2.95, 2.35, 17.45), Vector3(2.5, .56, 18.18), Color("ffdbad"), 1.29, 4.13)
	room.light(Vector3(0, 2.37, 18.4), Vector3(.6, .7, 19.56), Color("ffd39e"), 1.94, 4.65)
	room.light(Vector3(1.60, 1.948, 20.343), Vector3(1.88, .72, 20.85), Color("ffe5b7"), .92, 2.28)
	room.light(Vector3(-2.011, 1.887, 20.11), Vector3(-2., .94, 19.77), Color("ffcb86"), .67, 2.63)
	room.light(Vector3(.42, 2.384, 22.66), Vector3(.07, .82, 23.89), Color("bae2de"), 2.16, 5.37)
	room.light(Vector3(2.71, 2.351, 23.02), Vector3(3.4, .60, 22.31), Color("ffdbaf"), 1.19, 3.19)
