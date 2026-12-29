# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A viewport-local pointer. MenuPad owns events and passes them down only
## while a UI surface owns input. The node itself never subscribes to _input.
const DEVICE:=0x4547
const RX:=JOY_AXIS_RIGHT_X
const RY:=JOY_AXIS_RIGHT_Y
const HONEY:=Color("ffcc60")
const PINE:=Color("174b47")
const IVORY:=Color("fffce9")
const MINT:=Color("83e6c1")
const EMPTY:=Vector2(-4096,-4096)
const ARROW:=[Vector2(0,0),Vector2(4,-1),Vector2(29,17),Vector2(30,20),Vector2(19,22),Vector2(15,34),Vector2(12,34),Vector2(0,4)]
static var _active:WeakRef
var nav
var page:=""
var mode:="Auto"
var point:=Vector2.INF
var pad:=-1
var stick:=Vector2.ZERO
var speed:=1.
var dead:=.2
var elapsed:=0.
var shared:=false
var locked:=false
var dragging:=false
var pushed:=-1
var push_key:=-1
var drag_page:=""
var scrolling:=false
var switch_pad:=-1
var since:=0
var wheel:=0.
var hovered:=false
var in_pointer_call:=false
var _target:WeakRef
var _fresh:=true

static func steering()->bool:
 return _active!=null and is_instance_valid(_active.get_ref()) and _active.get_ref().visible

func _ready():
 mouse_filter=MOUSE_FILTER_IGNORE
 focus_mode=FOCUS_NONE
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 process_mode=Node.PROCESS_MODE_ALWAYS
 hide()

func _exit_tree():
 if _active!=null and _active.get_ref()==self:_active=null

func _hover():
 if not visible:return
 var c:=get_viewport().gui_get_hovered_control()
 var yes:=false
 while c:
  if c is BaseButton:
   yes=not c.disabled;break
  if c is LineEdit or c is ScrollBar or c.mouse_default_cursor_shape==CURSOR_POINTING_HAND:
   yes=true;break
  c=c.get_parent_control()
 if hovered!=yes:hovered=yes;queue_redraw()

func _post(e:InputEventMouse):
 # push_input uses viewport pixels, including stretch/letterboxing. Never
 # warp the OS cursor or alter the pressed state of the physical mouse.
 e.device=DEVICE
 e.global_position=e.position
 in_pointer_call=true
 get_viewport().push_input(e,true)
 in_pointer_call=false
 _hover()

func _motion(where:Vector2,step:Vector2):
 var e:=InputEventMouseMotion.new()
 e.position=where;e.relative=step;e.screen_relative=step
 if dragging:e.button_mask=MOUSE_BUTTON_MASK_LEFT
 _post(e)

func _click(key:int,down:bool):
 var e:=InputEventMouseButton.new()
 e.position=point;e.pressed=down;e.button_index=key
 if down and key==MOUSE_BUTTON_LEFT:e.button_mask=MOUSE_BUTTON_MASK_LEFT
 _post(e)

func _cancel():
 # Press handled on mouse-down may already have opened another panel. No
 # release is delivered there. Cancel a native button visually, too.
 if dragging:
  dragging=false
  var old=_target.get_ref() if _target else null
  if is_instance_valid(old) and old is BaseButton and not old.toggle_mode:
   old.set_pressed_no_signal(false)
 _target=null;drag_page=""

func leave():
 _cancel()
 hide()
 if _active!=null and _active.get_ref()==self:_active=null
 locked=stick.length()>dead
 wheel=0.;elapsed=0.;scrolling=false;switch_pad=-1

func reset():
 leave()
 pad=-1;pushed=-1;stick=Vector2.ZERO;locked=false
 page="";_fresh=true;point=Vector2.INF

func disconnect_pad(id:int):
 if id in [pad,pushed,switch_pad]:reset()

func scope(layer:String,uses_right:bool,prefs:Dictionary,gamepad:int):
 var preference:String=prefs.get("Menu pointer","Auto")
 speed=clampf(float(prefs.get("Pointer speed",1.)),.5,2.)
 dead=clampf(float(prefs.get("Pointer deadzone",.2)),.1,.35)
 if layer==page and preference==mode and uses_right==shared:return
 var staying:=visible and layer!="" and preference!="Focus" and shared==uses_right
 if not staying:leave()
 else:
  _cancel()
  locked=stick.length()>dead
  scrolling=false;switch_pad=-1;elapsed=0.;wheel=0.
 page=layer;mode=preference;shared=uses_right
 _fresh=not staying
 if layer=="":
  point=Vector2.INF
 elif not staying and gamepad>=0 and mode=="Pointer" and not shared:
  _show_at_focus(gamepad)

func _clamp_point(p:Vector2)->Vector2:
 return p.clamp(Vector2.ZERO,(get_viewport_rect().size-Vector2.ONE).max(Vector2.ZERO))

func _show_at_focus(id:int):
 if _fresh or not point.is_finite():
  var focus:=get_viewport().gui_get_focus_owner()
  point=focus.get_global_rect().get_center() if focus and focus.is_visible_in_tree() else get_viewport_rect().get_center()
 _fresh=false;pad=id;_active=weakref(self)
 point=_clamp_point(point);elapsed=0.;hovered=false
 show();queue_redraw()
 _motion(point,Vector2.ZERO)

func _switch(e:InputEventJoypadButton)->bool:
 if not shared and not visible:return false
 if e.pressed:
  if switch_pad<0:
   switch_pad=e.device;since=Time.get_ticks_msec();scrolling=false
  return true
 if switch_pad!=e.device:return false
 switch_pad=-1;wheel=0.
 if scrolling:
  scrolling=false;locked=stick.length()>dead;return true
 if shared:
  # The chart still offers the original scope shortcut on a long click.
  if Time.get_ticks_msec()-since>560 and nav.can_open_scope():
   leave();nav.ship.instruments.open("Scope");return true
  if visible:leave()
  else:
   locked=stick.length()>dead
   _show_at_focus(e.device)
 return true

func _press(e:InputEventJoypadButton)->bool:
 if not e.pressed:
  if pushed!=e.device:return false
  pushed=-1
  if dragging and page==drag_page and nav.surface()==page and visible:
   dragging=false;_target=null;drag_page=""
   _click(MOUSE_BUTTON_LEFT,false)
  else:_cancel()
  queue_redraw();return true
 if not visible or e.device!=pad:return false
 if pushed>=0:return true
 pushed=pad;push_key=e.button_index;dragging=true;drag_page=page
 var c:=get_viewport().gui_get_hovered_control()
 _target=weakref(c) if c else null
 queue_redraw()
 _click(MOUSE_BUTTON_LEFT,true)
 return true

func consume(e:InputEvent,confirm:int)->bool:
 if e is InputEventJoypadButton and e.button_index==push_key and not e.pressed and pushed==e.device:return _press(e)
 if page=="" or mode=="Focus":return false
 if e is InputEventMouse:
  if e.device!=DEVICE and (e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length_squared()>.01)):
   leave();_fresh=true
  return false
 if e is InputEventScreenTouch or e is InputEventScreenDrag or (e is InputEventKey and e.pressed):
  leave();_fresh=true;return false
 if e is InputEventJoypadButton:
  if e.button_index==JOY_BUTTON_RIGHT_STICK and nav.can_switch():return _switch(e)
  if e.button_index==confirm:return _press(e)
  if e.pressed and e.button_index in nav.DIRECTIONS:
   leave();_fresh=true
  return false
 if not e is InputEventJoypadMotion:return false
 if e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y] and absf(e.axis_value)>.48:
  leave();_fresh=true;return false
 if e.axis not in [RX,RY]:return false
 if shared and not visible:return false
 if pad!=e.device:
  if absf(e.axis_value)<=dead:return false
  if visible:leave()
  pad=e.device;stick=Vector2.ZERO;locked=false
 stick[e.axis-RX]=clampf(e.axis_value,-1.,1.)
 if stick.length()<=dead:
  locked=false;elapsed=0.;wheel=0.
 elif not locked:
  if not visible:_show_at_focus(e.device)
  if switch_pad==pad and absf(stick.y)>maxf(.4,dead):scrolling=true
 return true

func advance(dt:float):
 if not visible or locked or not is_visible_in_tree():return
 var displacement:=stick.length()
 if displacement<=dead:return
 dt=minf(dt,.052)
 var drive:float=clampf((displacement-dead)/(1.-dead),0.,1.)
 if scrolling:
  if absf(stick.y)<dead:return
  wheel+=dt*lerpf(2.,13.,drive)*signf(stick.y)
  if absf(wheel)>=1.:
   var key:=MOUSE_BUTTON_WHEEL_UP if wheel<0. else MOUSE_BUTTON_WHEEL_DOWN
   wheel-=signf(wheel)
   _click(key,true)
   if page==nav.surface():_click(key,false)
  return
 elapsed+=dt
 var pace:=lerpf(.57,1.,smoothstep(.04,.34,elapsed))
 var scale_ui:=maxf(.42,minf(get_viewport_rect().size.x/1280.,get_viewport_rect().size.y/720.))
 var step:=stick.normalized()*(drive*125.+drive*drive*1130.)*pace*dt*speed*scale_ui
 var prev:=point
 point=_clamp_point(point+step)
 if prev!=point:
  _motion(point,point-prev);queue_redraw()

func _draw():
 if not point.is_finite():return
 var s:=clampf(get_viewport_rect().size.y/720.,.87,1.65)
 draw_set_transform(point,0.,Vector2.ONE*s*(.86 if dragging else 1.))
 if dragging or hovered:
  draw_arc(Vector2.ZERO,12 if dragging else 8,0,TAU,26,HONEY if dragging else MINT,3.,true)
 var body:=PackedVector2Array(ARROW)
 var edge:=body.duplicate()
 edge.append(body[0])
 draw_polyline(edge,Color("113e3c50"),10.,true)
 draw_polyline(edge,IVORY,7.,true)
 draw_colored_polygon(body,HONEY if dragging else MINT if hovered else IVORY)
 draw_polyline(edge,PINE,3.1,true)
 draw_circle(Vector2(11,13),4.4,PINE,true,-1,true)
 draw_circle(Vector2(11,13),2.7,IVORY if dragging else HONEY,true,-1,true)
