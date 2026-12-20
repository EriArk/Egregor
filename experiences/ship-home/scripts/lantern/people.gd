# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Port-specific local vignettes. Never participate in fares, duty rosters
## or stock transfers, which belong to the existing passenger simulation.
const Kit = preload("kit.gd")
const Actor = preload("performer.gd")
const HUB := Vector3(-11.048,.802,21.115)
const WORKER := Vector3(-11.416,.13,20.934)
const CHAIR := .34
const ROOM := preload("outer.gd")
const UPPER := .364
const PILOTS := [
	["navigator/071","Kimono_Female","traveller","43696b"],
	["sailor/30","OldClassy_Male","resident","90613a"],
	["traveller/294","Casual_Male","traveller","396a79"]]
var observers:Array[Actor]=[]
var listeners:Array[Actor]=[]
var listening_seats:Array[Marker3D]=[]
var focus:=0.
var seats: Array[Marker3D] = []
var mechanic: Actor
var driver: MeshInstance3D
var clerk: Actor
var porter: Actor
var parcel: MeshInstance3D
var reader: Actor
var ticket: MeshInstance3D
var botanist: Actor
var diner: Actor
var last_step := -1.

func _seat(at: Vector3, angle: float, approach := Vector3(0,-CHAIR,.78)) -> void:
	var seat := Marker3D.new()
	add_child(seat)
	seat.position=at
	seat.rotation.y=angle
	seat.set_meta("rest", "bench")
	seat.set_meta("approach",approach)
	seat.set_meta("seat_edge",.237)
	seats.append(seat)

func prepare() -> void:
	name="AtLantern"
	preload("west.gd").recital_seats(self)
	# Reserve actual seat anchors rather than inventing more characters on
	# the sofa. One is facing the grand from the window, one from the aisle.
	listening_seats=[seats[6],seats[9]]
	for taken:Marker3D in listening_seats:seats.erase(taken)
	_seat(Vector3(3.41,.336,18.76),-PI*.5)
	_seat(Vector3(-2.323,.34,11.436),-PI*.5,Vector3(0,-.34,.82))
	for side:float in [-1.,1.]:
		for end:float in [-1.,1.]:
			for s:float in [-1.,1.]:
				var chair:=ROOM.SALON+Vector3(2.475*side+.785*s,UPPER,5.78*end)
				var heading:float=-s*PI*.5
				var aisle:=Vector3(0.,-UPPER,-end*.855)
				if not (end<0. and side>0.):
					_seat(chair,heading,aisle.rotated(Vector3.UP,-heading))
				chair=ROOM.SALON+Vector3(4.88*side,UPPER,2.75*end+.785*s)
				heading=PI if s>0. else 0.
				aisle=Vector3(-side*.877,-UPPER,0.)
				if not (side<0. and end>0. and s>0.):
					_seat(chair,heading,aisle.rotated(Vector3.UP,-heading))
	_seat(Vector3(-14.18,CHAIR,16.027),0.)
	_seat(Vector3(-11.06,CHAIR,26.348),-PI*.5)
	for side: float in [-1.,1.]:
		_seat(Vector3(-6.256+.62*side,CHAIR,16.15),-side*PI*.5,Vector3(side*.784,-CHAIR,.21))

func nearest(eye: Vector3, reach: float) -> Node3D:
	var seat: Node3D
	var dist := reach*reach
	for entry in seats:
		var point:=entry.to_local(eye)
		var approach:Vector3=entry.get_meta("approach")
		if absf(point.y-approach.y)>.30:continue
		if is_equal_approx(entry.position.z,11.436) and to_local(eye).x> -1.86:continue
		var gap := point.distance_squared_to(approach)
		if gap < dist:
			seat=entry
			dist=gap
	return seat

func _actor(id: String, at: Vector3, yaw: float, model: String, job: String, dye: String, sitting:=false) -> Actor:
	var actor := Actor.new()
	actor.name = id.get_slice("/",0).to_pascal_case()
	add_child(actor)
	actor.position=at
	actor.rotation.y=yaw
	actor.dress("lantern/"+id,model,job,Color(dye),sitting)
	return actor

func duty(on: bool) -> void:
	if on and not mechanic:
		mechanic=_actor("mechanic/82",WORKER,1.03,"Casual_Female","fitter","215766")
		driver=Kit.mount(self,"detail/_driver",24.)
		clerk=_actor("clerk/1253",Vector3(1.88,.13,20.81),PI,"Kimono_Female","attendant","156566")
		porter=_actor("porter/1680",Vector3(2.258,0,19.751),-.21,"Casual_Male","resident","ecd3b2")
		parcel=Kit.mount(self,"detail/_parcel",47.)
		reader=_actor("reader/436",Vector3(3.194,.336,17.623),-1.32,"OldClassy_Male","traveller","93522c",true)
		ticket=Kit.mount(self,"detail/_ticket",28.)
		botanist=_actor("botanist/1015",Vector3(-10.288,CHAIR,16.12),PI*.5,"Casual_Female","botany","526338",true)
		diner=_actor("guest/90",Vector3(-9.023,CHAIR,16.12),-PI*.5,"OldClassy_Male","traveller","754c33",true)
		var guests:=[["bell/143","Casual_Female","traveller","6e474f"],
				["duet/316","Kimono_Male","attendant","205569"]]
		for i in listening_seats.size():
			var seat:=listening_seats[i]
			var g:Array=guests[i]
			listeners.append(_actor(g[0],seat.position,seat.rotation.y,g[1],g[2],g[3],true))
		for i in PILOTS.size():
			var guest:Array=PILOTS[i]
			var seat:=Vector3(2.475+.785*(i*2.-1.),UPPER,-5.78)
			var angle:float=(1.-i*2.)*PI*.5
			if i==2:
				seat=Vector3(-4.88,UPPER,2.75+.785)
				angle=PI
			observers.append(_actor(guest[0],ROOM.SALON+seat,angle,guest[1],guest[2],guest[3],true))
	visible=on
	process_mode=Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on:
		last_step=-1.
		animate(0.)

func animate(clock: float) -> void:
	if not visible or not mechanic:return
	var camera:=get_viewport().get_camera_3d()
	if not camera:return
	var eye:=to_local(camera.global_position)
	var t:=fposmod(clock,840.)
	var distant:=eye.distance_squared_to(Vector3(-4.,1.,18.))>128.
	if last_step>=0. and absf(clock-last_step)<(.12 if distant else .027):return
	var first:=last_step<0.
	last_step=clock
	if mechanic.visible or first:
		if first or eye.x< -11.:_listen(t)
		_bench(t)
		_counter(t)
		_waiting(t)
		_conversation(t)
	if observers[0].visible or first:_salon(t)

func _listen(t:float) -> void:
	var piano=get_parent().observatory.piano
	var phase:float=piano.clock*TAU/1.023
	focus=lerpf(focus,piano.crossfade,.16)
	for i in listeners.size():
		var guest:=listeners[i]
		var bob:=sin(phase+float(i)*.395)*focus
		var easy:=1.-focus
		var yaw:=lerpf(.223*sin(t*.71+float(i)),-.47 if i else .347,focus)
		guest.glance(t,.137*easy+.047*bob,yaw,.062+.027*bob)
		guest.hand(true,guest.position+guest.basis*Vector3(.11,.163,.21))
		guest.hand(false,guest.position+guest.basis*Vector3(-.102,.159+.05*focus+.032*bob,.203))
		guest.rig.set_bone_pose_rotation(8,Quaternion(Vector3.RIGHT,1.36-.167*maxf(0.,bob)))

func _bench(t: float) -> void:
	var inspect := smoothstep(.35,.95,sin(t*.785))
	var spin := sin(5.8*t)*(1.-inspect)
	var back := Vector3(-.947,-.274+.091*spin,.102+inspect*.21).normalized()
	driver.position=HUB+back*(.203+inspect*.044)
	driver.basis=Basis.looking_at(-back,Vector3.UP,true)*Basis(Vector3.BACK,.68*spin)
	mechanic.glance(t,.31-inspect*.24,.10+.17*inspect,.161-.12*inspect)
	mechanic.hand(false,driver.position+back*.047,spin*.6)
	mechanic.hand(true,Vector3(-11.157,.886-.05*inspect,20.851))

func _counter(t: float) -> void:
	var pass_box := .5-.5*cos(t*PI*.12)
	var handoff := smoothstep(.13,.82,pass_box)
	var stamp := 1.-smoothstep(.0,.18,pass_box)
	parcel.position=Vector3(1.949+.156*handoff,.737-stamp*.003+.021*sin(PI*handoff),20.375-.216*handoff)
	parcel.rotation.y=.09-handoff*.2
	clerk.glance(t,.24+.12*stamp,-.28,.19+.23*handoff,smoothstep(.18,.64,sin(t*2.36)))
	clerk.reach_pair(parcel.position+Vector3(0,-.003,.055),.12)
	porter.glance(t,.08*handoff+.136,-.12,.227-.115*handoff,smoothstep(.05,.7,-sin(t*2.36)))
	porter.reach_pair(parcel.position+Vector3(0,.066,-.058),.126)

func _waiting(t: float) -> void:
	var pause := smoothstep(.27,.9,sin(t*.56))
	ticket.position=reader.position+reader.basis*Vector3(.0,.266-.065*pause,.26)
	ticket.rotation=Vector3(-.286-.30*pause,reader.rotation.y,.04*sin(t*1.61))
	reader.glance(t,.43-.57*pause,.46*pause,.073-.1*pause)
	reader.reach_pair(ticket.position+Vector3(0,-.03,0),.079)

func _conversation(t: float) -> void:
	var speech := sin(t*1.047)
	var laugh := smoothstep(.2,1.,speech)
	botanist.glance(t,.02+sin(t*5.)*.037,.105*sin(t*.92),.14,smoothstep(.0,.45,speech))
	diner.glance(t,-.06-laugh*.16,.16*cos(t*.76),.055-.11*laugh,smoothstep(.0,.45,-speech))
	botanist.hand(false,Vector3(-10.06,.632+.14*laugh,16.268))
	botanist.hand(true,Vector3(-10.006,.605,16.02))
	diner.hand(true,Vector3(-9.282,.619,16.268))
	diner.hand(false,Vector3(-9.272,.586+.05*speech,16.02))

func _salon(t:float) -> void:
	for i in observers.size():
		var guest:=observers[i]
		var reading:=i==2
		var talk:=sin(t*.93+float(i)*PI)
		var wave:=smoothstep(.34,.88,talk)
		guest.glance(t,.412 if reading else .062+.105*sin(t*2.64+i),
				-.116+.164*sin(.47*t+i) if reading else .22*sin(t*.61+i),
				.164 if reading else .065*wave,0. if reading else .52*wave)
		guest.hand(false,guest.position+guest.basis*Vector3(-.115,.191,.224))
		guest.hand(true,guest.position+guest.basis*Vector3(.108,
				.212 if reading else .204+.23*wave,.28 if reading else .189+.085*wave))
