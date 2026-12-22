# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Both instruments look through the live windows. Rotating the fork and
## barrel also steers the camera. No surrogate sky or chart is rendered.
const Languages=preload("res://scripts/game_language.gd")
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
	if event is InputEventMouseMotion:
		pan-=event.relative*Vector2(1.,h.walker.look_y_sign)*(.0022*h.walker.look_sensitivity/zoom)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:dial*=1.193
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:dial/=1.193
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD]:dial*=1.193
		if event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]:dial/=1.193
	if event is InputEventScreenDrag:
		pan+=event.relative*.003/zoom
	if event is InputEventScreenTouch and event.pressed and event.position.y>dial_face.size.y*.82:
		if event.position.x>dial_face.size.x*.6:h.lantern_visit.finish(h)
		else:dial=dial*1.38 if dial<4.35 else 1.5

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
	dial_face.queue_redraw()

func _etched() -> void:
	var c:=dial_face
	var at:=c.size*.5
	var radius:=minf(at.x,at.y)*.853
	var bronze:=Color("f5cc86cb")
	var mint:=Color("9bf1daf1")
	var stroke:=clampf(radius/285.,1.,2.5)
	var font:=Languages.font_for(Languages.current())
	var size:=maxi(15,roundi(radius*.051))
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
	c.draw_string(font,at+Vector2(-radius,-radius*.846),label,HORIZONTAL_ALIGNMENT_CENTER,radius*2,size,mint)
	c.draw_string(font,at+Vector2(-radius,radius*.862),"× %.1f"%zoom,
			HORIZONTAL_ALIGNMENT_CENTER,radius*2,size+2,mint)
	var text:=zoom_keys+"   "+Languages.t("Zoom","lantern")+"       "+exit_key+"   "+Languages.t("Step away","lantern")
	c.draw_string(font,Vector2(0,c.size.y-size*.91),text,HORIZONTAL_ALIGNMENT_CENTER,c.size.x,size,Color("f6e5bf"))

func close(h) -> void:
	if is_instance_valid(previous):previous.make_current()
	else:h.walker.camera.make_current()
	if is_instance_valid(fork):
		fork.rotation.y=home_heading
		tube.rotation.x=.136
	if is_instance_valid(eye):eye.queue_free()
	overlay.hide()
	overlay.queue_free()
	active=false
