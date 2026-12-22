# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The cabin serves only this port. The ship lift, ticket, save and
## controller bindings remain the owners of their respective state.
const Kit = preload("kit.gd")
const Salon = preload("outer.gd")
const Optics = preload("optics.gd")
const Piano = preload("pianola.gd")
const ControlDesk = preload("harbourmaster.gd")
const Languages = preload("res://scripts/game_language.gd")
const BASE := Vector3(Kit.SHAFT.x, 0., Kit.SHAFT.y)
const HALL := "lantern_hall"
const GALLERY := "lantern_gallery"
const FRONT := "lantern_front"
const REAR := "lantern_rear"
const ANCHOR := Vector3(0.,.035,2.689)
const PLATFORM := Vector3(0.,.035,.025)
const FOOT := Vector3(0.,.035,1.352)
const GATE := .41
const BOARD := 1.04
const ASCENT := 2.15
const THRESHOLD := GATE + BOARD
const DEPART := THRESHOLD + GATE
const ARRIVE := DEPART + ASCENT
const OPEN := ARRIVE + GATE
const PASS := OPEN + BOARD
const DONE := PASS + GATE
var shutters: Array[Node3D] = []
var car: Node3D
var elapsed := .0
var start_level := 0
var first := Vector3.ZERO
var last_y := 0.0
var optics: Optics
var desk: ControlDesk
var piano:Piano
var head:Transform3D
var boom:=0.
var near_plane:=0.
var first_person:=false

const Sightlines=preload("sightlines.gd")
var views:=Sightlines.new()
var apron:Node3D

func setup(room,exterior:Node3D) -> void:
	apron=exterior
	set_process(false)
	name = "Observatory"
	Kit.mount(self,"detail/lift",87.)
	var shell := BASE+Vector3.UP*2.763
	# A full-height safety envelope prevents entering a lift shaft during
	# a call or while stepping off the gallery. Board through the front only.
	Kit.box(self, shell, Vector3(1.725,5.526,1.826))
	for level in 2:
		var floor_at := BASE+Vector3.UP*Kit.SALON*level
		for side in [-1.,1.]:
			var door := Kit.mount(self,"detail/_shutter",70.)
			door.position=floor_at+Vector3.RIGHT*side*.641
			door.scale.x=-side
			shutters.append(door)
		var plaque:=Label3D.new()
		plaque.text="OBSERVATORY" if level==0 else "ARRIVALS"
		plaque.font_size=41
		plaque.pixel_size=.00249
		plaque.outline_size=0
		plaque.double_sided=false
		plaque.modulate=Color("ffde93")
		plaque.position=floor_at+Vector3(0.,2.018,1.009)
		add_child(plaque)
	car=Kit.mount(self,"detail/_car",63.)
	car.position=BASE
	Salon.upper_lights(room)
	desk=ControlDesk.new()
	add_child(desk)
	desk.build()
	optics=Optics.new()
	add_child(optics)
	piano=Piano.new()
	piano.install(room)

func duty(on:bool) -> void:
	if on:
		views.bind(get_parent(),apron)
	else:
		views.show(Sightlines.Floor.BOTH)
		piano.silence()
	set_process(on)

func _process(_dt:float) -> void:
	var eye:=get_viewport().get_camera_3d()
	if eye:views.show(views.floor_at(to_local(eye.global_position)))

func nearest(foot:Vector3) -> String:
	if foot.x < -19. and foot.y<.25:return piano.nearby(foot)
	var q:=foot-BASE
	if absf(q.x)<1.066 and q.z>.83 and q.z<2.409:
		if absf(q.y)<.28:return GALLERY
		if absf(q.y-Kit.SALON)<.28:return HALL
	if absf(q.y-Kit.SALON)>.28:return ""
	for side in [-1.,1.]:
		var delta:Vector3=foot-_telescope(side)
		if delta.z*side<.06 and delta.length_squared()<1.46*1.46:
			return FRONT if side<0 else REAR
	return ""

func _telescope(side:float) -> Vector3:
	return Salon.SALON+Vector3(0.,0.,side*5.899)

func target(key:String) -> Vector3:
	if key in [Piano.START,Piano.STOP]:return piano.target()
	if key in [HALL,GALLERY]:
		return to_global(BASE+Vector3(.57,.773+float(key==HALL)*Kit.SALON,.984))
	var side:float=-1. if key==FRONT else 1.
	return to_global(_telescope(side)+Vector3(0.,.92,-side*.34))

static func caption(key:String) -> String:
	match key:
		Piano.START,Piano.STOP:return Piano.caption(key)
		HALL:return Languages.t("Lift to arrivals","lantern")
		GALLERY:return Languages.t("Lift to the observatory","lantern")
		_:return Languages.t("Look through the telescope","lantern")

func enter(h, key:String) -> void:
	if h.lantern_visit or not h.walker.can_explore() or nearest(to_local(h.walker.global_position))!=key:return
	if not h.walker.is_on_floor():return
	if key in [Piano.START,Piano.STOP]:
		piano.toggle(h)
		return
	h.kit.stow()
	h.walker.attend(null)
	h.walker.stationary=true
	h.walker.velocity=Vector3.ZERO
	h.prompts.clear_world()
	h.lantern_visit=self
	if key in [FRONT,REAR]:
		optics.observe(h,key==FRONT)
		return
	h.riding=true
	var w=h.walker
	head=w.pivot.transform
	boom=w.arm.spring_length
	near_plane=w.camera.near
	first_person=w.sight.active
	w.lift_view=true
	w.shadow.hide()
	if first_person:w.sight.hide()
	first=to_local(h.walker.global_position)-BASE
	start_level=int(key==HALL)
	elapsed=0.
	last_y=start_level*Kit.SALON
	car.position=BASE+Vector3.UP*last_y
	h.sound.cue("latch",-11.,.87)

func handle(h,event:InputEvent) -> bool:
	if event.is_action_pressed("pause_ship"):
		finish(h)
		return false
	if event.is_action_pressed("cancel_ship"):
		finish(h)
	elif optics.active:
		if event.is_action_pressed("field_interact") or event.is_action_pressed("interact"):
			finish(h)
		else:
			optics.handle(h,event)
	return true

func _door(level:int, amount:float) -> void:
	for half in 2:
		var door:=shutters[level*2+half]
		door.scale=Vector3((1.-.954*amount)*(1.-2.*half),1.,1.)

func _ride(h,p:Vector3,dt:float) -> void:
	var walker=h.walker
	var from:=to_local(walker.global_position)-BASE
	var delta:=p-from
	delta.y=0.
	var speed:=delta.length()/maxf(dt,.001)
	walker.global_position=to_global(p+BASE)
	if speed>.032:
		var angle:=atan2(delta.x,delta.z)
		walker.visual.rotation.y=lerp_angle(walker.visual.rotation.y,angle,1.-exp(-dt*14.))
	elif elapsed>DEPART and elapsed<ARRIVE:
		walker.visual.rotation.y=lerp_angle(walker.visual.rotation.y,0.,1.-exp(-dt*4.5))
	if is_instance_valid(walker.motion):
		walker.motion.advance(dt,speed,true,false,true,"walk",Vector2.DOWN,0.)
		walker.behavior.correctives.apply(dt)

# Follow the pilot through the doorway and travel inside the cabin. A
# third-person boom outside the lift would intersect both doors and the
# gallery floor. Turn with the pilot while the doors are closed.
func _lens(w) -> void:
	var boarded:=smoothstep(0.,GATE+.68,elapsed)
	var leaving:=smoothstep(OPEN+.46,DONE,elapsed)
	var inside:=boarded*(1.-leaving)
	var turn:=smoothstep(THRESHOLD+.16,ARRIVE-.08,elapsed)
	var approach:=lerp_angle(head.basis.get_euler().y,0.,boarded)
	w.pivot.rotation.y=approach+PI*turn
	w.pivot.rotation.x=lerpf(head.basis.get_euler().x,-.115,inside)
	if not first_person:
		w.arm.spring_length=lerpf(boom,.001,inside)
		w.pivot.position.y=lerpf(head.origin.y,w.AVATAR_EYE_HEIGHT,inside)+.204*sin(PI*inside)
	w.camera.near=lerpf(near_plane,.135,inside)
	w.visual.visible=not w.camera.current or (not first_person and minf(w.arm.spring_length,w.arm.get_hit_length())>.71)

func _release(w,landed:bool) -> void:
	w.pivot.transform=head
	if landed and elapsed>=(DEPART+ARRIVE)*.5:
		w.yaw=PI
		w.pivot.rotation.y=PI
	w.arm.spring_length=boom
	w.camera.near=near_plane
	w.visual.visible=not first_person
	w.lift_view=false
	if w.motion:w.motion.pose_at_rest()

func advance(h,dt:float) -> void:
	if not h.lantern_port():
		finish(h,false)
		return
	if optics.active:
		optics.advance(h,dt)
		return
	var prev:=elapsed
	elapsed+=dt
	var destination:=1-start_level
	var from:=Kit.SALON*start_level
	var to:=Kit.SALON*destination
	last_y=lerpf(from,to,smoothstep(DEPART,ARRIVE,elapsed))
	var before:=smoothstep(0.,GATE,elapsed)-smoothstep(THRESHOLD,DEPART,elapsed)
	var after:=smoothstep(ARRIVE,OPEN,elapsed)-smoothstep(PASS,DONE,elapsed)
	_door(start_level,before)
	_door(destination,after)
	car.position.y=last_y
	if prev<DEPART and elapsed>=DEPART:h.sound.cue("pressure",-13.,.95)
	if prev<ARRIVE and elapsed>=ARRIVE:h.sound.cue("clear",-15.,1.3)
	var on_floor:=Vector3.UP*from
	# Line up before entering the narrow doorway even when called obliquely.
	var point:=first.lerp(FOOT+on_floor,smoothstep(0.,GATE,elapsed))
	if elapsed>=GATE:
		point=FOOT.lerp(PLATFORM,smoothstep(GATE,THRESHOLD,elapsed))
		point=point.lerp(ANCHOR,smoothstep(OPEN,PASS,elapsed))+Vector3.UP*last_y
	_ride(h,point,dt)
	_lens(h.walker)
	if elapsed>=DONE:finish(h)

func finish(h,land:=true) -> void:
	if h.lantern_visit!=self:return
	if optics.active:
		optics.close(h)
	else:
		_door(0,0.)
		_door(1,0.)
		var floor_y:=Kit.SALON if last_y>=Kit.SALON*.5 else 0.
		car.position.y=floor_y
		_release(h.walker,land)
		if land:
			var on_departure:=floor_y==start_level*Kit.SALON
			h.walker.global_position=to_global(BASE+(first if on_departure else ANCHOR+Vector3.UP*floor_y))
			h.walker.reset_physics_interpolation()
		h.riding=false
	h.walker.stationary=false
	h.walker.require_neutral=true
	h.lantern_visit=null
