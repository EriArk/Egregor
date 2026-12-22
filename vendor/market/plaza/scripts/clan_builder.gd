# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Plan=preload("ground_plan.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
var host
var camera:=Camera3D.new()
const Layouts=preload("ground_layouts.gd")
var ghost:Node3D
var preview:Array=[]
var layouts:Button
var template_index:=-1
var trigger_held:=false
var deck_held:=false
var level:=0
var storey:Button
var transported:Dictionary={}

func keys() -> Array:
	if level:return Plan.FITTINGS
	var available:=Plan.CATALOG.keys()
	if not host.clan.has("interiors"):available.erase("loft")
	return available

func change_floor() -> void:
	if host.client.action!="" or not host.clan.has("interiors"):return
	cancel_move()
	template_index=-1
	level=(level+1)%3;angle=0;kind=0
	redraw()
var cursor:=Vector2i.ZERO
var kind:=0
var angle:=0
var color:=0
var held:=-1
var item:Array=[]
var issue:=""
var delay:=0.
var nameplate:Label
var note:Label
var count:Label
var pick:Button
var remove:Button
var undo:Button
var place:Button
var zoom:=26.
var slot:=-1
var swap:Button

func tool(parent:Node,text:String,fn:Callable,symbol:="",tone:=Deck.AQUA) -> Button:
	var b:Button=host.button(parent,text,fn,symbol,tone)
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",14)
	return b

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_PASS
	add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH;camera.current=true
	camera.set_cull_mask_value(host.scenery.CANOPY_LAYER,false)
	var head:=PanelContainer.new();add_child(head);Deck.panel(head,12,8)
	head.position=Vector2(14,14)
	var labels:=VBoxContainer.new();head.add_child(labels)
	nameplate=host.label_in(labels,"",19,Deck.INK)
	Deck.heading(nameplate,"work",Deck.AQUA,21)
	note=host.label_in(labels,"",14)
	var meta:=PanelContainer.new();add_child(meta);Deck.panel(meta,12,8)
	meta.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	meta.offset_right=-14;meta.offset_left=-194;meta.offset_top=14
	var info:=VBoxContainer.new();meta.add_child(info)
	count=host.label_in(info,"",15,Deck.GOLD)
	layouts=tool(info,"",switch_mode,"work",Deck.GOLD)
	storey=tool(info,"",change_floor,"work")
	storey.visible=host.clan.has("interiors")
	swap=tool(info,"",switch_site,"chart")
	count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var bottom:=PanelContainer.new();add_child(bottom);Deck.panel(bottom,10,8)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left=12;bottom.offset_right=-12;bottom.offset_top=-70;bottom.offset_bottom=-14
	var strip:=HBoxContainer.new();bottom.add_child(strip)
	tool(strip,"Prev",cycle.bind(-1),"back")
	tool(strip,"Next",cycle.bind(1),"next")
	tool(strip,"Turn",turn,"refresh")
	tool(strip,"Tint",dye,"paint")
	pick=tool(strip,"Move",grab,"focus")
	remove=tool(strip,"Delete",erase,"minus",Deck.ROSE)
	undo=tool(strip,"Undo",revert,"back")
	place=tool(strip,"Place",commit,"plus",Deck.GOLD)
	tool(strip,"Done",back,"exit")
	host.feedback.offset_top=-114;host.feedback.offset_bottom=-80
	redraw()

func finish() -> void:
	cancel_move()
	if ghost:ghost.queue_free()
	host.editor=null
	host.walker.camera.current=true
	host.feedback.offset_top=-43;host.feedback.offset_bottom=-9
	queue_free()

func back() -> void:
	if host.client.action=="save":return
	if held>=0:cancel_move();redraw()
	elif template_index>=0:switch_mode()
	else:host.menu()

func cancel_move() -> void:
	if held>=0 and held<host.models.size():
		host.models[held].show()
		for i in host.plan.contents(held):host.models[i].show()
	held=-1

func saved() -> void:
	held=-1
	if slot>=0 and not host.plan.sites[slot]:
		slot=-1;cursor=Vector2i.ZERO
	redraw()

func switch_site() -> void:
	if host.client.action=="save":return
	for i in 5:
		slot=posmod(slot+2,5)-1
		if slot<0 or host.plan.sites[slot]:break
	cursor=host.plan.centre(slot);redraw()

func switch_mode() -> void:
	if host.client.action=="save":return
	cancel_move()
	if level:level=0;kind=0
	template_index=-1 if template_index>=0 else 0
	angle=0;redraw()

func cycle(step:int) -> void:
	if host.client.action=="save":return
	cancel_move()
	if template_index>=0:template_index=posmod(template_index+step,Layouts.TITLES.size())
	else:kind=posmod(kind+step,keys().size())
	angle=0;redraw()

func turn() -> void:
	angle=(angle+1)%4;redraw()

func dye() -> void:
	color=(color+1)%Plan.TINTS.size();redraw()

func grab() -> void:
	if host.client.action=="save":return
	if held>=0:cancel_move();redraw();return
	held=host.plan.at(Vector2(cursor),level)
	if held<0:return
	template_index=-1
	var row:Array=host.plan.rows[held]
	kind=keys().find(row[0]);angle=row[3];color=row[4]
	cursor=Vector2i(row[1],row[2])
	for i in host.plan.contents(held):host.models[i].hide()
	host.models[held].hide();redraw()

func save(rows:Array,op:="edit") -> void:
	host.save_plan(rows,op,host.plan.sites)

func commit() -> void:
	if issue!="" or host.client.action=="save":return
	var next:Array=host.plan.rows.duplicate()
	if held>=0:
		next[held]=item
		for i in transported:next[i]=transported[i]
	else:next.append_array(preview)
	save(next)

func erase() -> void:
	if held<0 or host.client.action=="save":return
	if not host.plan.contents(held).is_empty():host.tell("Move the furniture out first.");return
	if not host.plan.may_remove(held):host.tell("These berths are occupied. Remove a workplace first.");return
	var next:Array=host.plan.rows.duplicate();next.remove_at(held);save(next)

func revert() -> void:
	if host.plan.history.is_empty() or host.client.action=="save":return
	save(host.plan.history.back(),"undo")

func redraw() -> void:
	if ghost:ghost.queue_free()
	if host.client.action=="":host.tell()
	item=[keys()[kind],cursor.x,cursor.y,angle,color]
	if level:item.append(level-1)
	storey.text=["Outside","Ground floor","Upper floor"][level]+"  ·  "+("H" if Input.get_connected_joypads().is_empty() else "RT")
	camera.set_cull_mask_value(19,level==0)
	camera.set_cull_mask_value(18,level!=1)
	camera.set_cull_mask_value(17,level!=2)
	var group:=template_index>=0
	preview=Layouts.layout(template_index,cursor,angle,color) if group else [item]
	issue=Layouts.issue(host.plan,preview) if group else host.plan.conflict(item,held)
	transported=host.plan.relocated(held,item)
	preview.append_array(transported.values())
	ghost=Node3D.new();host.kit.add_child(ghost)
	var area:=Plan.rect(preview[0])
	for row in preview:
		var model:MeshInstance3D=host.kit.piece(row,true)
		model.transparency=.24 if issue=="" else .56
		model.layers=1
		ghost.add_child(model)
		area=area.merge(Plan.rect(row))
	camera.size=maxf(zoom,area.size.y*2.52) if group else zoom
	var centre:=area.get_center()
	var target:=Vector3(centre.x,host.kit.position.y+(Plan.ROOM_HEIGHT if level==2 else 0.)+1.2,centre.y)
	camera.position=target+Vector3(0,25,17)
	camera.look_at(target)
	var over:int=host.plan.at(Vector2(cursor),level)
	pick.text="Cancel" if held>=0 else "Move"
	remove.disabled=held<0;pick.disabled=held<0 and over<0
	place.disabled=issue!="";undo.disabled=host.plan.history.is_empty()
	var station:bool=host.clan.terrain=="station"
	var caption:String=host.kit.piece_title(item[0])
	if group:caption=Layouts.TITLES[template_index][int(station)]+"   ·   "+str(preview.size())+" pieces"
	nameplate.text=("Moving   ·   " if held>=0 else "")+caption
	layouts.text=("Pieces" if group else "Layouts")+"   ·   "+("G" if Input.get_connected_joypads().is_empty() else "LT")
	swap.visible=host.plan.sites.any(func(v):return v!=0)
	swap.text=("Tab" if Input.get_connected_joypads().is_empty() else "Start")+"   ·   "+Plan.PORTS[slot]
	count.text="%d / 128     ·     %d°"%[host.models.size(),angle*90]
	note.text=issue if issue!="" else "L1 / R1   Browse    ·    X   Turn    ·    Y   Move    ·    A   Place"
	if Input.get_connected_joypads().is_empty() and issue=="":note.text="Q / E   Browse    ·    R   Turn    ·    F   Move    ·    Enter   Place"
	note.modulate=Deck.ROSE if issue!="" else Color.WHITE
	queue_redraw()

func floor_height() -> float:
	return Plan.ROOM_HEIGHT if level==2 else 0.

func _draw() -> void:
	if not is_instance_valid(ghost):return
	for row in preview:draw_footprint(Plan.rect(row))
	var centre:=camera.unproject_position(Vector3(cursor.x,host.kit.position.y+floor_height(),cursor.y))
	draw_circle(centre,6,Deck.BG)
	draw_circle(centre,4,Color(Plan.TINTS[color]))

func draw_footprint(zone:Rect2) -> void:
	var footprint:=PackedVector2Array()
	for p in [zone.position,Vector2(zone.end.x,zone.position.y),zone.end,Vector2(zone.position.x,zone.end.y),zone.position]:
		footprint.append(camera.unproject_position(Vector3(p.x,host.kit.position.y+floor_height(),p.y)))
	var ink:=Deck.AQUA if issue=="" else Deck.ROSE
	draw_colored_polygon(footprint.slice(0,4),Color(ink,.17))
	draw_polyline(footprint,ink,2.5,true)

func move_to(p:Vector2i) -> void:
	var radius:=Vector2i.ONE*(24 if slot<0 else 12)
	var origin:Vector2i=host.plan.centre(slot)
	var next:=p.clamp(origin-radius,origin+radius)
	if next!=cursor:cursor=next;redraw()

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			var hit=Plane(Vector3.UP,host.kit.position.y+floor_height()).intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
			if hit!=null:move_to(Vector2i(roundi(hit.x),roundi(hit.z)))
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom=clampf(zoom+(3 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -3),16,70);redraw()

func _process(delta:float) -> void:
	if host.client.action=="save":return
	var trigger:=0.
	var right:=0.
	for device in Input.get_connected_joypads():
		right=maxf(right,Input.get_joy_axis(device,JOY_AXIS_TRIGGER_RIGHT))
		trigger=maxf(trigger,Input.get_joy_axis(device,JOY_AXIS_TRIGGER_LEFT))
	if right<.32:deck_held=false
	elif right>.65 and not deck_held:
		deck_held=true;change_floor()
	if trigger<.32:trigger_held=false
	elif trigger>.65 and not trigger_held:
		trigger_held=true;switch_mode()
	delay-=delta
	if delay>0:return
	for device in Input.get_connected_joypads():
		var v:=Vector2(Input.get_joy_axis(device,JOY_AXIS_LEFT_X),Input.get_joy_axis(device,JOY_AXIS_LEFT_Y))
		if v.length()>.43:
			move_to(cursor+Vector2i(v.normalized().round()));delay=.14;return

func handle(_event:InputEvent,k:int,b:int) -> bool:
	if host.client.action=="save":return true
	if k==KEY_H:change_floor()
	elif k==KEY_G:switch_mode()
	elif k in [KEY_LEFT,KEY_A] or b==JOY_BUTTON_DPAD_LEFT:move_to(cursor+Vector2i.LEFT)
	elif k in [KEY_RIGHT,KEY_D] or b==JOY_BUTTON_DPAD_RIGHT:move_to(cursor+Vector2i.RIGHT)
	elif k in [KEY_UP,KEY_W] or b==JOY_BUTTON_DPAD_UP:move_to(cursor+Vector2i.UP)
	elif k in [KEY_DOWN,KEY_S] or b==JOY_BUTTON_DPAD_DOWN:move_to(cursor+Vector2i.DOWN)
	elif k==KEY_Q or b==JOY_BUTTON_LEFT_SHOULDER:cycle(-1)
	elif k==KEY_E or b==JOY_BUTTON_RIGHT_SHOULDER:cycle(1)
	elif k==KEY_R or b==JOY_BUTTON_X:turn()
	elif k==KEY_F or b==JOY_BUTTON_Y:grab()
	elif k==KEY_C or b==JOY_BUTTON_RIGHT_STICK:dye()
	elif k==KEY_Z or b==JOY_BUTTON_LEFT_STICK:revert()
	elif k==KEY_DELETE or b==JOY_BUTTON_BACK:erase()
	elif k in [KEY_ENTER,KEY_SPACE] or b==JOY_BUTTON_A:commit()
	elif (k==KEY_TAB or b==JOY_BUTTON_START) and swap.visible:switch_site()
	elif k==KEY_ESCAPE or b in [JOY_BUTTON_B,JOY_BUTTON_START]:back()
	else:return false
	return true
