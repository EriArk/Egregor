# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lantern's glazed wing. The route, scheduled visitors and meals use the
## same station-local service coordinates as the other concourse entrances.
const Kit = preload("res://scripts/lantern/kit.gd")
const GOLD = Color("ffdb99")
const WARM = Color("ffcb86")

static func build(wing, room, flight) -> void:
	Kit.mount(wing, "west/shell", 0.)
	Kit.mount(wing, "west/interior", 185.)
	Kit.mount(wing, "west/lounge", 125.)
	Kit.mount(wing, "west/workshop", 105.)
	Kit.mount(wing, "west/kitchen", 95.)
	Kit.mount(wing, "west/office", 110.)
	Kit.mount(wing, "west/garden", 110.)
	Kit.mount(wing, "west/auditorium", 0.)
	Kit.mount(wing, "west/recital", 144.)
	_front_rooms(wing, room)
	_recital(wing, room)
	_walls(wing)
	_furniture(wing)
	_signs(wing, room)
	_lights(room)
	flight.solid(room.position+Vector3(-9.9, 1.22, 18.86), Vector3(11.8, 2.85, 7.02))
	flight.solid(room.position+Vector3(-13.05, 1.16, 25.36), Vector3(5.50, 2.70, 6.0))
	flight.solid(room.position+Vector3(-20.05, 1.30, 18.455), Vector3(8.68, 3.89, 8.1))

static func _segment(wing, a: Vector2, b: Vector2, glazed := false, crown := 2.218, top := 2.51, sill := .482) -> void:
	var p := (a+b)*.5
	var chord := b-a
	var frame := Kit.box(wing, Vector3(p.x, sill*.5 if glazed else 1.255, p.y),
			Vector3(chord.length()+.012, sill if glazed else 2.51, .209))
	frame.rotation.y = -chord.angle()
	if glazed:
		var pane := Kit.box(wing, Vector3(p.x, (sill+crown)*.5, p.y),
				Vector3(chord.length()+.012, crown-sill, .099), true)
		var upper := Kit.box(wing, Vector3(p.x, (top+crown)*.5, p.y),
				Vector3(chord.length()+.012, top-crown, .209))
		pane.rotation.y = frame.rotation.y
		upper.rotation.y = frame.rotation.y

static func _bend(wing, centre: Vector2, radius: float, start: float, glazed := false) -> void:
	var a := centre + Vector2.from_angle(start)*radius
	for j in range(1, 5):
		var b := centre + Vector2.from_angle(start+PI*.125*j)*radius
		if glazed:
			_segment(wing, a, b, true, 2.958, 3.08)
		else:
			_segment(wing, a, b)
		a = b

static func _walls(wing) -> void:
	for footprint: Rect2 in [wing.WING, wing.MESS]:
		var p := footprint.get_center()
		Kit.box(wing, Vector3(p.x,-.15,p.y), Vector3(footprint.size.x+.01,.30,footprint.size.y+.01))
	# Pressure ceiling rises over the southern windows. Its rear edge is
	# level with the rest of the wing, and its peak stays below the salon.
	Kit.box(wing, Vector3(-13.05,2.60,25.36), Vector3(5.51,.18,6.01))
	Kit.box(wing, Vector3(-9.9,2.60,20.6125), Vector3(11.81,.18,3.525))
	var slope := Kit.box(wing, Vector3(-9.9,2.879,17.116), Vector3(11.81,.18,3.594))
	slope.rotation.x = atan2(.56,3.505)
	Kit.box(wing, Vector3(-15.8,2.761,17.6625), Vector3(.209,.502,2.395))
	# Arrivals supplies the x=-4 wall and its passable, two-sided arch.
	_segment(wing, Vector2(-14.68,15.35), Vector2(-4.,15.35), true, 2.958, 3.08)
	_bend(wing, Vector2(-14.68,16.47), 1.12, -PI, true)
	_segment(wing, Vector2(-15.8,16.47), Vector2(-15.8,19.486))
	_segment(wing, Vector2(-15.8,22.36), Vector2(-15.8,27.40), true)
	_segment(wing, Vector2(-15.8,22.36), Vector2(-13.78,22.36))
	_segment(wing, Vector2(-11.52,22.36), Vector2(-6.816,22.36))
	_segment(wing, Vector2(-6.816,22.36), Vector2(-4.,22.36), true)
	Kit.box(wing, Vector3(-12.65,2.34,22.36), Vector3(2.26,.353,.35))
	_segment(wing, Vector2(-10.31,22.36), Vector2(-10.31,27.40), true)
	_bend(wing, Vector2(-14.88,27.40), .92, PI*.5)
	_bend(wing, Vector2(-11.23,27.40), .92, 0.)
	_segment(wing, Vector2(-14.88,28.32), Vector2(-11.23,28.32))
	for x in [-12.03, -9.42]:
		Kit.box(wing, Vector3(x,1.05,15.52), Vector3(.21,2.10,.19))

static func _furniture(wing) -> void:
	# Each pair of upholstered benches leaves the centre aisle and the crew's
	# positions (-13.25 and -12.05 at z=16.68) clear for scheduled departures.
	for x in [-9.65, -6.256]:
		Kit.box(wing, Vector3(x,.272,16.05), Vector3(.595,.545,.809))
		for s in [-1.,1.]:
			Kit.box(wing, Vector3(x+s*.65,.17,16.05), Vector3(.508,.34,.933))
			Kit.box(wing, Vector3(x+s*.83,.53,16.05), Vector3(.158,.383,.933))
	Kit.box(wing, Vector3(-14.343,.25,15.928), Vector3(1.443,.5,.495))
	Kit.box(wing, Vector3(-12.65,.45,15.99), Vector3(.897,.90,.396))
	Kit.box(wing, Vector3(-15.58,1.218,18.011), Vector3(.24,1.66,2.768))
	Kit.box(wing, Vector3(-10.631,.17,16.731), Vector3(.475,.34,.264))
	for p: Vector2 in [Vector2(-11.323,15.941), Vector2(-7.951,16.042), Vector2(-4.599,15.921),
			Vector2(-14.48,21.824), Vector2(-10.871,24.401)]:
		Kit.box(wing, Vector3(p.x,.262,p.y), Vector3(.448,.524,.448))
	# Standing service counter, then the mechanic's adjoining lower repair bench.
	Kit.box(wing, Vector3(-8.571,.385,21.888), Vector3(2.915,.77,.783))
	Kit.box(wing, Vector3(-10.833,.275,20.92), Vector3(.696,.55,1.026))
	Kit.box(wing, Vector3(-10.97,.793,20.90), Vector3(.463,.453,.398))
	Kit.box(wing, Vector3(-11.416,.065,20.934), Vector3(.484,.13,.568)).rotation.y = -.395
	Kit.box(wing, Vector3(-11.862,1.012,20.657), Vector3(1.49,2.024,.154)).rotation.y = 1.13
	Kit.box(wing, Vector3(-11.786,.382,20.933), Vector3(1.012,.764,.372)).rotation.y = 1.13
	Kit.box(wing, wing.STOVE+Vector3.DOWN*.3625, Vector3(3.28,.815,.91))
	for z in [24.15,25.84]:
		Kit.box(wing, Vector3(-15.,.274,z), Vector3(1.11,.549,.61))
		for side in [-1.,1.]:
			Kit.box(wing, Vector3(-15.,.17,z+side*.576), Vector3(1.018,.34,.498))
			Kit.box(wing, Vector3(-15.,.53,z+side*.759), Vector3(1.018,.384,.154))
	Kit.box(wing, Vector3(-10.972,.256,26.348), Vector3(.516,.512,1.395))

static func _signs(wing, room) -> void:
	room.art.label(wing, "DEPARTURES", Vector3(-12.65,.69,16.19), 0, 21, GOLD)
	room.art.label(wing, "WORK ORDERS", Vector3(-8.251,1.047,21.718), PI, 22, GOLD)
	room.art.label(wing, "SHIPYARD  /  WORKSHOP", Vector3(-8.571,2.09,21.987), PI, 33, GOLD)
	room.art.label(wing, "CREW CANTEEN", Vector3(-12.65,2.224,22.114), PI, 29, GOLD)
	room.art.label(wing, "GALLEY", Vector3(-13.25,2.093,27.865), PI, 36, GOLD)
	room.art.label(wing, "LANTERN    /    DEPARTURES", Vector3(-15.492,1.642,18.011), PI/2, 33, GOLD)
	room.art.label(wing, "PASSENGER LOUNGE", Vector3(-15.492,.925,18.011), PI/2, 24, GOLD)
	var board := Label3D.new()
	board.position = Vector3(-15.491,1.265,18.011)
	board.rotation.y = PI/2
	board.pixel_size = .0036
	board.font_size = 28
	board.outline_size = 0
	board.double_sided = false
	board.modulate = Color("f8cd81")
	wing.departure_board = board
	wing.add_child(board)

static func _lights(room) -> void:
	room.light(Vector3(-12.05,2.324,17.4), Vector3(-12.25,.1,16.1), Color("ffe1a8"), 1.96, 5.)
	room.light(Vector3(-6.65,2.328,18.1), Vector3(-6.4,0,17.3), Color("ffdaa2"), 1.58, 4.7)
	room.light(Vector3(-9.1,2.319,20.1), Vector3(-9.1,0,21.9), Color("bae6de"), 1.72, 4.4)
	room.light(Vector3(-11.063,1.154,20.681), Vector3(-11.05,.758,21.056), Color("a4f7ff"), .62, 1.33)
	for x in [-9.568, -6.174]:
		room.light(Vector3(x,.668,15.934), Vector3(x,.2,16.1), WARM, .168, 1.62)
	room.light(Vector3(-13.3,2.23,25.6), Vector3(-13.5,0,26.1), Color("ffdfb5"), 1.97, 5.)
	room.light(Vector3(-13.18,1.694,27.73), Vector3(-13.25,.815,27.49), Color("fff0d9"), .58, 2.18)

static func _front_rooms(wing, room) -> void:
	# Both spaces are reached through the hall partition at z=13. The sealed
	# airlock wall remains in place between them, including the sliding pockets.
	for side: float in [-1.,1.]:
		Kit.box(wing, Vector3(3.*side,-.116,11.316), Vector3(2.33,.232,3.385))
		Kit.box(wing, Vector3(3.*side,2.396,11.33), Vector3(2.33,.192,3.354))
		Kit.box(wing, Vector3(1.898*side,1.15,11.362), Vector3(.121,2.3,3.003))
		Kit.box(wing, Vector3(2.156*side,1.15,9.809), Vector3(.693,2.3,.292))
		_segment(wing, Vector2(2.457*side,9.697), Vector2(3.569*side,9.697), true)
		var a := Vector2(3.569*side,9.697)
		for j in range(1,4):
			var angle := (j/3.-1.)*PI*.5
			var b := Vector2(side*(3.569+.597*cos(angle)), 10.294+.597*sin(angle))
			_segment(wing, a, b, true)
			a = b
		_segment(wing, a, Vector2(4.166*side,12.378), true)
		_segment(wing, Vector2(4.166*side,12.378), Vector2(4.074*side,12.681), true)
		_segment(wing, Vector2(4.074*side,12.681), Vector2(3.79*side,12.918), true)
	# Keep the pilot's approach to each front window and to the seat open.
	Kit.box(wing, Vector3(3.018,.383,10.346), Vector3(1.888,.766,.805))
	Kit.box(wing, Vector3(3.29,1.052,10.119), Vector3(.584,.568,.3))
	Kit.box(wing, Vector3(2.645,.998,10.17), Vector3(.58,.391,.236))
	Kit.box(wing, Vector3(2.068,.429,11.338), Vector3(.218,.858,1.427))
	Kit.box(wing, Vector3(-2.323,.17,11.436), Vector3(.51,.34,1.127))
	Kit.box(wing, Vector3(-2.138,.533,11.436), Vector3(.166,.389,1.127))
	Kit.box(wing, Vector3(-2.466,.331,10.468), Vector3(.62,.662,.564))
	Kit.box(wing, Vector3(-3.059,.201,10.018), Vector3(1.018,.402,.419))
	Kit.box(wing, Vector3(-3.825,.21,11.391), Vector3(.372,.42,1.654))
	Kit.box(wing, Vector3(-3.716,.55,10.352), Vector3(.464,1.10,.458))
	Kit.box(wing, Vector3(-3.782,.188,12.352), Vector3(.343,.376,.352))
	room.light(Vector3(3.025,2.117,11.91), Vector3(3.06,.503,10.319), Color("ffddaf"), 1.39, 3.87)
	room.light(Vector3(3.263,1.056,10.332), Vector3(3.23,.81,10.799), Color("8ce8dc"), .236, 1.093)
	room.light(Vector3(-2.978,2.108,11.982), Vector3(-3.29,.462,10.756), Color("ffe3ae"), 1.36, 3.8)
	room.light(Vector3(-3.604,1.077,10.38), Vector3(-3.296,.598,11.068), Color("91f5bb"), .325, 2.04)

# Sofa centres and headings match SOFAS in west/recital.py. The approach
# to each rear seat lies on the clear path from the lounge at z=20.90.
const SOFAS := [Vector3(-21.59,PI,21.76),Vector3(-19.28,PI,21.76),
		Vector3(-17.,PI,21.76),Vector3(-23.70,PI*.5,18.73),Vector3(-17.84,0.,15.16)]

static func recital_seats(people) -> void:
	for couch: Vector3 in SOFAS:
		for side: float in [-1.,1.]:
			var seat := Vector3(couch.x,.34,couch.z)+Vector3(side*.355,0.,.063).rotated(Vector3.UP,couch.y)
			people._seat(seat,couch.y)

static func _recital(wing, room) -> void:
	# The front seam sweeps round the old corner pane. Nothing obstructs
	# the clear 2.24 m aperture between the two spiral posts of the portal.
	for z in [19.6445,22.2015]:
		Kit.box(wing,Vector3(-15.8,1.27,z),Vector3(.517,2.54,.317))
	Kit.box(wing,Vector3(-15.8,2.421,20.923),Vector3(.419,.65,2.24))
	Kit.box(wing,Vector3(-20.05,-.15,18.455),Vector3(8.51,.30,7.82))
	Kit.box(wing,Vector3(-15.24,-.15,14.95),Vector3(1.12,.30,.8))
	Kit.box(wing,Vector3(-20.05,2.836,18.455),Vector3(8.51,.18,7.82))
	Kit.box(wing,Vector3(-15.24,2.836,15.009),Vector3(1.12,.18,.928))
	var a := Vector2(-14.68,15.35)
	for i in range(1,7):
		var b := Vector2(-14.68-2.36*i/6.,14.95+.4*cos(PI*i/6.))
		_segment(wing,a,b,true,2.389,2.746,.406)
		a=b
	for j in 2:
		var origin := Vector2(-21.98,16.87 if j==0 else 20.04)
		for i in range(9):
			var angle := -PI*(.5+.5*j+i/16.)
			var next := origin+Vector2.from_angle(angle)*2.32
			_segment(wing,a,next,true,2.389,2.746,.406)
			a=next
	_segment(wing,a,Vector2(-15.8,22.36),true,2.389,2.746,.406)
	Kit.box(wing,Vector3(-16.283,.344,17.956),Vector3(.47,.688,2.168))
	for couch: Vector3 in SOFAS:
		var seat := Vector3(couch.x,.17,couch.z)
		var width := 1.641 if couch.x< -23. else 1.53
		Kit.box(wing,seat,Vector3(width,.34,.52)).rotation.y=couch.y
		var back := seat+Vector3(0,.361,-.188).rotated(Vector3.UP,couch.y)
		Kit.box(wing,back,Vector3(width,.382,.167)).rotation.y=couch.y
	for p: Vector2 in [Vector2(-20.435,21.641),Vector2(-18.14,21.641),
			Vector2(-23.484,17.311),Vector2(-18.986,15.279)]:
		Kit.box(wing,Vector3(p.x,.254,p.y),Vector3(.523,.508,.523))
	for p: Vector2 in [Vector2(-23.324,20.096),Vector2(-16.63,15.404)]:
		Kit.box(wing,Vector3(p.x,.262,p.y),Vector3(.45,.524,.45))
	for p: Vector2 in [Vector2(-23.098,15.526),Vector2(-22.81,21.736)]:
		Kit.box(wing,Vector3(p.x,.176,p.y),Vector3(.36,.352,.36))
	room.art.label(wing,"MUSIC SALON",Vector3(-15.502,2.264,20.875),PI*.5,32,Color("ffe7bf"))
	room.art.label(wing,"EXIT  /  LOUNGE",Vector3(-16.098,2.264,20.971),-PI*.5,29,GOLD)
	room.light(Vector3(-20.779,2.234,18.199),Vector3(-20.8,.47,16.66),Color("ffe5cd"),2.12,5.38)
	room.light(Vector3(-17.724,2.251,17.162),Vector3(-17.72,.16,18.81),Color("ffdcff"),1.44,4.73)
	room.light(Vector3(-22.311,2.25,20.182),Vector3(-21.24,.25,20.81),Color("ebccff"),1.6,4.74)
