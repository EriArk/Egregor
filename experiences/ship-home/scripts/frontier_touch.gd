# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the visit owns these contacts. The real stick and keys keep their
## calibration and priority. No global input action is held on their behalf.
const NONE:=Vector2i(-1,-1)
const RADIUS:=89.
const DEAD:=13.
const PAD:=Color("11293db9")
const RIM:=Color("b9faf0c9")
const GOLD:=Color("ffda98ea")
var left:=NONE
var right:=NONE
var options:=NONE
var origin:=Vector2.ZERO
var motion:=Vector2.ZERO
var look:=Vector2.ZERO
var start:=Vector2.ZERO
var bubble:=NONE

func reset(v)->void:
 left=NONE;right=NONE;options=NONE;bubble=NONE;motion=Vector2.ZERO
 if v.ship:v.ship.walker.shore_motion=Vector2.ZERO

func available(v)->bool:
 if not v.active or not v.visiting or v.ship.paused or v.ship.suspended_for_focus:return false
 if v.film or v.commission.busy() or v.descent.rising or v.descent.aiming or v.recording.watching:return false
 var w=v.ship.walker
 return v.menu.is_empty() and not w.stationary and w.walking and not w.seated and v.panel.is_visible_in_tree()

func on_options(v,xy:Vector2)->bool:
 var strip=v.ship.prompts.strip
 if not strip.is_visible_in_tree():return false
 var k:float=v.panel.factor()
 # Extend the existing strip upwards only, away from the screen edge.
 return strip.get_global_rect().grow_individual(8.*k,21.*k,8.*k,5.*k).has_point(xy)

# The shared prompt tracks an index. Disambiguate equal finger indices
# from different devices on this shore, without changing ship bindings.
func prompt(p,e:InputEvent)->bool:
 if not e is InputEventScreenTouch and not e is InputEventScreenDrag:return p.pointer(e)
 var id:=Vector2i(e.device,e.index)
 if id in [left,right,options]:return false
 if p.pointer_id<0:bubble=NONE
 if p.pointer_id==id.y and bubble!=id:return false
 var used:bool=p.pointer(e)
 if used:bubble=id if p.pointer_id==id.y else NONE
 return used

func apply(v,e:InputEvent)->bool:
 if not e is InputEventScreenTouch and not e is InputEventScreenDrag:return false
 var k:float=v.panel.factor()
 if not available(v) or k<=0.:
  reset(v);return true
 var id:=Vector2i(e.device,e.index)
 var xy:Vector2=(e.position-v.panel.offset())/k
 if e is InputEventScreenTouch:
  if not e.pressed:
   if id==left:
    left=NONE;motion=Vector2.ZERO
    v.ship.walker.shore_motion=Vector2.ZERO
   elif id==right:right=NONE
   elif id==options:
    options=NONE
    if not e.canceled and xy.distance_to(start)<30. and on_options(v,e.position):
     v.quick()
   return true
  if e.canceled or id in [left,right,options]:return true
  if on_options(v,e.position):
   if options==NONE:options=id;start=xy
   return true
  if xy.y<116.:return true
  if xy.x<602.:
   if left==NONE:left=id;origin=xy;motion=Vector2.ZERO
  elif right==NONE:right=id;look=xy
  return true
 if id==options:
  if xy.distance_to(start)>=30. or not on_options(v,e.position):options=NONE
 elif id==left:
  motion=(xy-origin).limit_length(RADIUS)
  var amount:=clampf((motion.length()-DEAD)/(RADIUS-DEAD),0.,1.)
  v.ship.walker.shore_motion=motion.normalized()*amount
 elif id==right:
  var delta:=xy-look
  look=xy
  v.ship.walker.mouse_look(delta*1.43)
 return true

func paint(panel)->void:
 if left==NONE:return
 panel.draw_circle(origin,RADIUS,PAD)
 panel.draw_arc(origin,RADIUS,0.,TAU,48,RIM,2.,true)
 panel.draw_arc(origin,DEAD,0.,TAU,24,Color("b9faf077"),1.5,true)
 for i in 4:
  var axis:=Vector2.UP.rotated(i*PI*.5)
  panel.draw_line(origin+axis*(RADIUS-10.),origin+axis*(RADIUS-3.),RIM,3.,true)
 var tip:=origin+motion
 if motion.length()>DEAD:panel.draw_line(origin,tip,RIM,3.,true)
 panel.draw_circle(tip,29.,PAD)
 panel.draw_circle(tip,24.,GOLD)
 panel.draw_circle(tip,18.,Color("19364262"),false,2.,true)
