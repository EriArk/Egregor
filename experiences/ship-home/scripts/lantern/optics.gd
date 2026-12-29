# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Both instruments look through the live windows. Rotating the fork and
## barrel also steers the camera. No surrogate sky or chart is rendered.
const Languages=preload("res://scripts/game_language.gd")
const Paper=preload("res://scripts/world_paper.gd")
var active:=false
var fork:Node3D
var tube:Node3D
var eye:Camera3D
var previous:Camera3D
var home_heading:=0.
var pan:=Vector2.ZERO
var zoom:=0.
var dial:=0.
var overlay:CanvasLayer
var dial_face:Control
var zoom_keys:=""
var exit_key:=""
var finger:=-1
var button:=-1

func observe(h,front:bool) -> void:
	fork=h.flight.lantern_apron.get_node("TelescopeFront" if front else "TelescopeRear")
	tube=fork.get_node("Barrel")
	home_heading=0. if front else PI
	# Sight just above the saucer at 01. It remains visible below the
	# horizon and can be examined by aiming down.
	pan=Vector2(-.468,.384) if front else Vector2(0.,.136)
	zoom=1.53
	dial=zoom
	active=true
	previous=get_viewport().get_camera_3d()
	eye=Camera3D.new()
	eye.name="Eyepiece"
	eye.near=2.75
	eye.far=maxf(7000.,previous.far)
	eye.cull_mask=previous.cull_mask
	tube.add_child(eye)
	eye.position=Vector3.FORWARD*.878
	eye.make_current()
	overlay=CanvasLayer.new()
	overlay.layer=8
	dial_face=Control.new()
	dial_face.mouse_filter=Control.MOUSE_FILTER_IGNORE
	dial_face.draw.connect(_etched)
	overlay.add_child(dial_face)
	add_child(overlay)
	dial_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	advance(h,0.)
	h.sound.cue("relay",-13.,1.45)

func handle(h,event:InputEvent) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION and event is InputEventMouse:return
	if event is InputEventMouseMotion:
		pan-=event.relative*Vector2(1.,h.walker.look_y_sign)*(.0022*h.walker.look_sensitivity/zoom)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:dial*=1.193
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:dial/=1.193
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD]:dial*=1.193
		if event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]:dial/=1.193
	if event is InputEventScreenDrag:
		if event.index==finger:
			if not hint_rect(dial_face.size,button).has_point(event.position):abort_contacts()
			return
		pan+=event.relative*.003/zoom
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and finger<0:
			for i in 2:
				if hint_rect(dial_face.size,i).has_point(event.position):
					finger=event.index;button=i;break
		elif event.index==finger:
			var tap:=button
			abort_contacts()
			if event.canceled or not hint_rect(dial_face.size,tap).has_point(event.position):return
			if tap==1:h.lantern_visit.finish(h)
			else:dial=dial*1.38 if dial<4.35 else 1.5

func abort_contacts()->void:
	finger=-1;button=-1

func _notification(what:int)->void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:abort_contacts()

func advance(h,dt:float) -> void:
	var walker=h.walker
	var look:Vector2=walker.sticks.look_stick()
	look+=Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
	pan-=look.limit_length()*Vector2(1.,walker.look_y_sign)*dt*1.85*walker.look_sensitivity/zoom
	pan=pan.clamp(Vector2(-1.046,-.50),Vector2(1.046,.739))
	var control:=Input.get_axis("field_aim","field_use")
	dial=clampf(dial*exp(dt*control*.95),1.,5.)
	zoom=lerpf(zoom,dial,1.-exp(-dt*11.))
	tube.rotation.x=pan.y
	fork.rotation.y=home_heading+pan.x
	eye.fov=rad_to_deg(2.*atan(tan(deg_to_rad(26.))/zoom))
	zoom_keys=h.prompts.glyph("category_pair") if h.prompts.gamepad else "− / +"
	exit_key=h.prompts.glyph("field_interact")
	if h.prompts.touch:zoom_keys="";exit_key=""
	dial_face.queue_redraw()

static func hint_rect(canvas:Vector2,index:int)->Rect2:
	var width:=minf(316.,canvas.x*.33)
	return Rect2(22. if index==0 else canvas.x-width-22.,canvas.y-76.,width,58.)

func _hint(c:Control,index:int,key:String,words:String)->void:
	var r:=hint_rect(c.size,index)
	Paper.card(c,r,Paper.SELECTED if index==button else Paper.CREAM,24)
	if index==button:Paper.row(c,r,true,false,false,24)
	var badge:=Rect2(r.position+Vector2(9,8),Vector2(90 if index==0 else 62,42))
	Paper.pill(c,badge,Paper.HEAD)
	if key=="" and index==1:Paper.Icons.draw(c,"back",badge.get_center(),23,Paper.CREAM)
	else:Paper.print_at(c,badge.position+Vector2(2,28),key if key!="" else "− / +",badge.size.x-4.,20,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
	Paper.print_at(c,Vector2(badge.end.x+5.,r.position.y+37.),words,r.end.x-badge.end.x-15.,22,Paper.DARK,HORIZONTAL_ALIGNMENT_CENTER)

func _etched() -> void:
	var c:=dial_face
	var at:=c.size*.5
	var radius:=minf(at.x,at.y)*.853
	var bronze:=Color("f5cc86cb")
	var mint:=Color("9bf1daf1")
	var stroke:=clampf(radius/285.,1.,2.5)
	var font:=Languages.font_for(Languages.current())
	var size:=maxi(18,roundi(radius*.061))
	for s:int in [-1,1]:
		for u in [Vector2.RIGHT,Vector2.DOWN]:
			c.draw_line(at+u*radius*.038*s,at+u*radius*.116*s,mint,stroke,true)
		c.draw_arc(at,radius,s*PI*.5-.777,s*PI*.5+.777,72,bronze,stroke,true)
		for i in range(-12,13):
			var u:=Vector2.DOWN.rotated(.059*i)*s
			c.draw_line(at+u*radius*.996,at+u*radius*(.950 if i%4==0 else .98),bronze,stroke,true)
	c.draw_circle(at,radius*.025,mint,false,stroke,true)
	var ang:=fposmod(-rad_to_deg(home_heading+pan.x),360.)
	var label:="%03d°   /   %+.1f°"%[int(ang),rad_to_deg(pan.y)]
	c.draw_string_outline(font,at+Vector2(-radius,-radius*.846),label,HORIZONTAL_ALIGNMENT_CENTER,radius*2,size,4,Paper.DARK)
	c.draw_string(font,at+Vector2(-radius,-radius*.846),label,HORIZONTAL_ALIGNMENT_CENTER,radius*2,size,mint)
	c.draw_string_outline(font,at+Vector2(-radius,radius*.862),"× %.1f"%zoom,HORIZONTAL_ALIGNMENT_CENTER,radius*2,size+2,4,Paper.DARK)
	c.draw_string(font,at+Vector2(-radius,radius*.862),"× %.1f"%zoom,
			HORIZONTAL_ALIGNMENT_CENTER,radius*2,size+2,mint)
	_hint(c,0,zoom_keys,Languages.t("Zoom","lantern"))
	_hint(c,1,exit_key,Languages.t("Step away","lantern"))

func close(h) -> void:
	abort_contacts()
	if is_instance_valid(previous):previous.make_current()
	else:h.walker.camera.make_current()
	if is_instance_valid(fork):
		fork.rotation.y=home_heading
		tube.rotation.x=.136
	if is_instance_valid(eye):eye.queue_free()
	overlay.hide()
	overlay.queue_free()
	active=false
