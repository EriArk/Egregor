# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Willow belongs to the public transit simulation. Its four seats, ticket,
## hand-offs, both endpoints and reservation order keep the same identities.
const Kit=preload("kit.gd")
const Journey=preload("res://scripts/ferry_journey.gd")
const Floor=preload("res://scripts/mission_deck.gd")

static func _sign(group:Node3D,point:Vector3,heading:float,text:String,scale:float) -> Label3D:
	var plate:=Label3D.new()
	plate.position=point
	plate.rotation.y=heading
	plate.outline_size=0
	plate.double_sided=false
	plate.font_size=42
	plate.modulate=Color("ffe2a2")
	plate.pixel_size=scale
	plate.text=text
	group.add_child(plate)
	return plate

static func terminal(boat,pier:Node3D) -> void:
	pier.name="WillowPier"
	Kit.mount(pier,"willow/pier",224.).position=-boat.GATE
	Kit.box(pier,Vector3(-.114,-.18,.593),Vector3(2.751,.36,3.71))
	Kit.box(pier,Vector3(-.127,.58,1.044),Vector3(.67,1.16,.552))
	for side:float in [-1.,1.]:
		Kit.box(pier,Vector3(-.108+side*.53,.893,1.298),Vector3(.138,1.786,.131))
		_sign(pier,Vector3(-.108,1.744,1.298+side*.152),PI if side<0. else 0.,
				Journey.t("PIER %s")%boat.Line.PIERS[0]+"   /   WILLOW",.00337)
	for z in [-1.197,2.33]:
		Kit.box(pier,Vector3(-.1,.25,z),Vector3(2.22,.5,.09))
	boat.sign_fonts(pier)

static func _wall(boat,p:Vector3,dimensions:Vector3,angle:=0.) -> void:
	var hull:=Kit.box(boat,p,dimensions)
	hull.rotation.y=angle
	hull.collision_layer=boat.LAYER

# The port-side drive hangs below the cabin. Move only the Lantern
# mooring, extending the bridge to the same button on the public pier.
const STANDOFF:=1.98
const RISE:=.04

static func course(start:Vector3,end:Vector3,outbound:bool,t:float,offset:Vector3) -> Vector3:
	# Climb in the clear before crossing the crane approach. The reverse
	# curve drops into the same berth. Neither the clock nor fares change.
	var cruise:=smoothstep(RISE,1.-RISE,t)
	var arc:=sin(PI*t)*smoothstep(0.,RISE,minf(t,1.-t))
	offset.x+=STANDOFF*(1.-cruise if outbound else cruise)
	return start.lerp(end,cruise)+offset+Vector3(22.,45.,0.)*arc

static func bridge(boat,lantern:bool) -> void:
	# Scale around the cabin end at x=.168 to keep the sill flush.
	var reach:=1.896 if lantern else 1.
	boat.gangway.scale.x=reach
	boat.gangway.position.x=-2.027-.168*(reach-1.)

static func launch(boat) -> void:
	Kit.mount(boat,"willow/_launch",840.)
	# Gently bevel the closing wall at each corner. The actual game uses
	# the full player capsule here, both on the pier and during the crossing.
	_wall(boat,Vector3(0,-.10,0),Vector3(3.84,.249,6.19))
	_wall(boat,Vector3(0,2.18,0),Vector3(3.85,.266,6.19))
	for side:float in [-1.,1.]:
		_wall(boat,Vector3(side*1.847,1.04,0),Vector3(.151,2.08,4.87))
		_wall(boat,Vector3(0,1.04,side*3.052),Vector3(2.523,2.08,.18))
		for end:float in [-1.,1.]:
			_wall(boat,Vector3(side*1.55,1.028,end*2.715),
					Vector3(1.186,2.057,.132),side*end*PI*.25)
		_wall(boat,Vector3(.5,.475,.04+side*1.02),Vector3(1.80,.941,.616))
		_wall(boat,Vector3(.5,1.051,.04+side*1.244),Vector3(1.78,.153,.196))
	_wall(boat,Vector3(.53,.311,.04),Vector3(1.308,.634,.732))
	_wall(boat,Vector3(.34,.489,-2.409),Vector3(2.071,.977,1.077))
	_wall(boat,Vector3(.573,.362,2.578),Vector3(1.383,.727,.455))
	_wall(boat,Vector3(-1.742,1.011,1.78),Vector3(.115,2.022,1.266))

	var deck=boat.deck
	deck.saloon=deck.mount(boat,Vector3(.5,0,.04),.0)
	deck.saloons.append(deck.saloon)
	for row in 2:
		var bench:=deck.mount(deck.saloon,Vector3(0,0,-1.02 if row==0 else 1.02),0. if row==0 else PI) as Node3D
		for seat in 2:
			var anchor:=deck.mount(bench,Vector3((seat-.5)*.85,0,0),0.) as Node3D
			deck.seats.append(anchor)
	boat.seat=Marker3D.new()
	deck.seats[0].add_child(boat.seat)
	boat.seat.position.y=Floor.SEAT_TOP
	boat.seat.set_meta("rest","bench")
	boat.seat.set_meta("seat_edge",Floor.CUSHION_DEPTH*.5)
	boat.seat.set_meta("approach",Vector3(-1.105,-Floor.SEAT_TOP,.13))
	boat.add_child(boat.operator_seat)
	boat.operator_seat.position=Vector3(.406,0.,-2.006)
	boat.operator_seat.rotation.y=PI
	boat.board.position=Vector3(0,1.673,-2.364)
	boat.board.font_size=40
	boat.board.pixel_size=.0024
	boat.board.modulate=Color("ffdd92")
	boat.board.outline_size=0
	boat.board.double_sided=false
	boat.add_child(boat.board)
	_sign(boat,Vector3(0,1.673,2.364),PI,"WILLOW    /    02",.00381)
	boat.sign_fonts(boat)
	boat.gangway=Kit.mount(boat,"willow/_bridge",116.)
	boat.gangway.position=Vector3(-2.027,.038,1.774)
	var light:=OmniLight3D.new()
	light.position=Vector3(-.219,1.799,.012)
	light.light_color=Color("ffd698")
	light.omni_range=3.449
	light.omni_attenuation=1.19
	light.light_energy=1.53
	light.distance_fade_enabled=true
	light.distance_fade_begin=37.
	light.distance_fade_length=10.
	boat.add_child(light)

static func driver(boat) -> void:
	var seat:=boat.deck.mount(boat,boat.operator_seat.position,PI) as Node3D
	seat.position.y=-.034
	boat.home.passengers.seat_guest({"node":boat.operator_seat,
			"anim":boat.operator_seat.find_child("AnimationPlayer",true,false),"seat":seat})
