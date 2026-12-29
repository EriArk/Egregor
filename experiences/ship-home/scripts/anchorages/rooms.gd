# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The room owner keeps its two moving leaves, shift, stock, cues and actions.
## All optional decoration streams with this visit, including the service desks.
const Port = preload("port.gd")
const Kit = preload("res://scripts/lantern/kit.gd")
const GOLD := Color("ffce8e")
const IVORY := Color("fff1c9")
const SIDES := [-1.,1.]


static func fit_deck(room, flight) -> void:
	var family: String = Port.FAMILIES[room.port]
	Port.section(room,family,"common/vestibule")
	_portal(room)
	_cabins(room)
	_signs(room)
	# Keep three crew-operated spots. Glazing and marker lamps use baked light.
	var tint: Color = Port.PIGMENT[family][1]
	room.light(Vector3(-.58,2.87,15),Vector3(.23,.86,16),Color("ffdfa9"),2.75,6)
	room.light(Vector3(.5,2.58,24),Vector3(-.27,.9,23),Color("a8e8ed"),2.7,6)
	room.light(Vector3(2.19,2.68,19.36),Vector3(.98,.87,19.62),tint.lightened(.34),1.74,3.68)
	flight.solid(room.position+Vector3(0,1.634,19.83),Vector3(8.766,3.92,13.976))
	flight.solid(room.position+Vector3(0,1.533,10.76),Vector3(4.34,3.696,5.108))


static func _portal(room) -> void:
	Kit.box(room,Vector3(0,-.203,8.83),Vector3(4.30,.406,1.16))
	Kit.box(room,Vector3(0,-.24,11.10),Vector3(3.68,.48,3.88))
	Kit.box(room,Vector3(0,2.675,11.158),Vector3(3.687,.322,3.67))
	for s: float in SIDES:
		Kit.box(room,Vector3(s*1.706,1.343,8.823),Vector3(.853,2.686,.964))
		Kit.box(room,Vector3(s*1.769,1.317,11.166),Vector3(.216,2.634,3.494))
	Kit.box(room,Vector3(0,2.528,8.79),Vector3(2.584,1.138,.883))
	for z: float in room.LOCKS:
		var half := 1.94 if z<10. else 4.19
		var top := 2.642 if z<10. else 3.377
		for s: float in SIDES:
			Kit.box(room,Vector3(s*(half+.98)*.5,top*.5,z),Vector3(half-.98,top,.411))
		Kit.box(room,Vector3(0,(top+room.HATCH_HEIGHT)*.5,z),Vector3(1.96,top-room.HATCH_HEIGHT,.411))
	for panel: Vector3 in [room.SERVICE_COUNTER,room.DEPARTURES]:
		Kit.box(room,panel,Vector3(.302,1.385,1.416))


static func _cabins(room) -> void:
	Kit.box(room,Vector3(0,-.24,19.80),Vector3(8.4,.48,13.54))
	Kit.box(room,Vector3(0,3.35,16.86),Vector3(8.37,.197,7.73))
	Kit.box(room,Vector3(0,2.993,23.57),Vector3(8.37,.301,5.76))
	Kit.box(room,Vector3(0,1.54,26.42),Vector3(8.40,3.08,.24))
	Kit.box(room,Vector3(0,2.747,20.72),Vector3(2.17,1.274,.431))
	Kit.box(room,Vector3(6.45,-.25,17.2),Vector3(4.8,.5,6.))
	for s: float in SIDES:
		Kit.box(room,Vector3(s*2.636,1.689,20.72),Vector3(3.102,3.378,.429))
		for bay: Vector2 in [Vector2(15.02,3.84),Vector2(18.86,3.84),Vector2(23.60,5.84)]:
			var p := Vector3(s*4.09,0,bay.x)
			Kit.box(room,p+Vector3.UP*.34,Vector3(.278,.68,bay.y))
			Kit.box(room,p+Vector3.UP*3.011,Vector3(.278,.485,bay.y))
			for edge: float in SIDES:
				Kit.box(room,p+Vector3(0,1.725,edge*(bay.y-.69)*.5),Vector3(.281,2.09,.69))
			Kit.box(room,p+Vector3.UP*1.725,Vector3(.13,2.09,bay.y-1.38),true)
		Kit.box(room,Vector3(s*3.492,.208,18.20),Vector3(.558,.416,2.142))
		Kit.box(room,Vector3(s*3.728,.649,18.20),Vector3(.164,.69,2.121))
		Kit.box(room,Vector3(s*3.455,.264,19.847),Vector3(.618,.528,.608))
	Kit.box(room,Vector3(3.62,.531,22.38),Vector3(.707,1.062,2.373))
	Kit.box(room,room.BENCH_FLOOR+Vector3.UP*.347,Vector3(2.317,.694,.748))


static func _sign(room, text: String, at: Vector3, angle: float, size: int, ink := IVORY) -> void:
	room.art.label(room,text,at,angle,size,ink)
	var label := room.get_child(-1) as Label3D
	label.visibility_range_end=103.
	label.visibility_range_end_margin=8.


static func _signs(room) -> void:
	var titles: Array = room.PORTS[room.port]
	_sign(room,titles[0],Vector3(0,2.397,8.207),PI,49)
	_sign(room,"AIRLOCK",Vector3(0,2.214,9.658),0.,38,GOLD)
	_sign(room,titles[1],Vector3(0,2.214,12.691),PI,33)
	_sign(room,"BERTH 01",Vector3(0,2.214,13.309),0.,36,GOLD)
	_sign(room,titles[2],Vector3(0,2.395,20.408),PI,38)
	_sign(room,titles[1],Vector3(0,2.395,21.032),0.,36,GOLD)
	_sign(room,"OPERATIONS",Vector3(-1.316,.93,11.72),PI*.5,31)
	_sign(room,"DEPARTURES",Vector3(1.316,.93,11.18),-PI*.5,31)
	_sign(room,"FREIGHT  /  DISPATCH",Vector3(3.236,1.157,22.38),-PI*.5,26)
	_sign(room,"FUEL  /  TRANSFER",Vector3(6.45,.702,14.092),PI,38,GOLD)
	var desk := "SURVEY CONTRACTS" if room.R.frontier.rooms.has(room.port) else "SALVAGE FOUNDRY"
	_sign(room,desk,Vector3(0,2.359,26.133),PI,42)


static func fit_hall(room, flight) -> void:
	var family: String = Port.FAMILIES[room.port]
	Port.section(room,family,"common/finish",165.)
	Port.section(room,family,family+"/exhibits",127.)
	var site: int = room.R.BERTH_CONTACT[room.port]
	room.service_title=flight.avionics.world.port_service(site).get("title","")
	if room.R.frontier.rooms.has(room.port):
		room.survey_lab()
	elif room.R.CONTACTS[site].get("shipyard",false):
		var bench: Node3D = room.art.fixture_mount(room,room.BENCH_FLOOR,room.BENCH_SCALE)
		room.foundry=preload("res://scripts/foundry_bench.gd").new()
		bench.add_child(room.foundry)
		room.foundry.build(room.art,room.PORTS[room.port][3])
