# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## UI in the same 1280x720 reference frame as the field visor. Screen taps
## require a matching release on the original button. A drag aims only.
const D=preload("frontier_descent.gd")
const INVITE:=Rect2(918,25,337,68)
const TOOLS:={
 "back":Rect2(25,612,204,78),"find":Rect2(243,612,256,78),
 "port":Rect2(516,612,111,78),"starboard":Rect2(636,612,111,78),
 "out":Rect2(766,612,89,78),"in":Rect2(865,612,89,78),
 "land":Rect2(972,612,283,78)}

static func draw(p)->void:
 var v=p.visit
 var d=v.descent
 if d.aiming:draw_chart(p);return
 if not v.visiting and d.can_pick(v):
  button(p,INVITE,p.slot,v.ship.prompts.glyph("quick_ship"),D.t("Choose a landing site"),p.ICE)

static func button(p,rect:Rect2,skin:StyleBox,key:String,caption:String,ink:Color)->void:
 p.draw_style_box(skin,rect)
 var mid:=rect.get_center()
 var base:=mid.y+7.
 if p.visit.ship.prompts.touch:key=""
 if key!="" and caption!="":
  var tw:=clampf(p.font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+20.,34.,rect.size.x*.4)
  var x:=rect.position.x+14.
  p.draw_rect(Rect2(x,mid.y-16.,tw,32.),Color(ink,.16))
  p.label(key,Vector2(x+tw*.5,mid.y+6.),18,ink,tw-4.,true)
  var from:=x+tw+13.
  p.label(caption,Vector2(from,base),21,ink,rect.end.x-from-10.)
 else:
  p.label(caption,mid+Vector2(0,8),24,ink,rect.size.x-16.,true)

# The desktop's E is both Interact and Rotate Right. In the finder use
# a separate, visible confirmation. A remapped walk or search key wins.
static func confirm_key(q)->int:
 if q.bindings:
  var slots:Array=q.bindings.slots[0]
  for k:int in [KEY_ENTER,KEY_SPACE,KEY_F,KEY_G,KEY_H,KEY_J,KEY_K]:
   if slots.find(k) not in [0,1,2,3,4,16]:return k
 return KEY_ENTER

static func confirm_label(q)->String:
 if not q.gamepad:return OS.get_keycode_string(confirm_key(q))
 if q.bindings and q.bindings.physical(2,q.USE_BUTTON)==JOY_BUTTON_A:
  return q.button_name(JOY_BUTTON_B)
 return q.glyph("field_interact")

static func movement(q)->String:
 if not q.bindings:return "WASD"
 var keys:=PackedStringArray()
 var space:=""
 for i in [0,2,1,3]:
  var key:String=q.bindings.caption(0,i)
  if key.length()!=1:space=" "
  keys.append(key)
 return space.join(keys)

static func draw_chart(p)->void:
 var v=p.visit
 var d=v.descent
 var q=v.ship.prompts
 var pose:Dictionary=d.site
 var safe:bool=pose.ok and d.seeking<0
 var accent:Color=p.ICE if safe else Color("ff956e")
 var style:StyleBox=p.slab
 var top:=Rect2(25.,22.,466.,94.)
 p.draw_style_box(style,top)
 p.draw_rect(Rect2(top.position+Vector2(1,19),Vector2(4,55)),accent)
 var course:=posmod(roundi(-rad_to_deg(d.heading)),360)
 p.label(v.Log.address(v.id)+"     /     %03d°     /     %d m"%[course,roundi(d.distance)],Vector2(45,55),20,p.IVORY,426.)
 var notice:=D.t("Clear to land") if safe else D.t(d.REASONS.get(pose.reason,"A foot is off the edge"))
 if d.seeking>=0:notice=D.t("Looking for level ground")
 elif d.tried:notice=D.t("No clearing found. Move and retry.")
 elif not safe and pose.foot>=0:notice+="   ·   %02d"%(pose.foot+1)
 p.label(notice,Vector2(45,92),24,accent,426.)
 if d.warning>0.:p.draw_rect(top,Color(accent,d.warning),false,3.)
 var text:=D.t("Drag to move the ship")
 if not q.touch:
  var move:="LS" if q.gamepad else movement(q)
  var turn:="RS" if q.gamepad else "Q E"
  if not q.gamepad and d.alt_turn:turn=q.bindings.caption(0,12)+" "+q.bindings.caption(0,13)
  text=move+"  "+D.t("Move")+"      "+turn+"  "+D.t("Turn")
 var status:=Rect2(889.,22.,366.,94.)
 p.draw_style_box(style,status)
 p.label(text,Vector2(1072,56),19,p.IVORY,340.,true)
 var metres:=roundi(d.target.length())
 var reach:=D.t("Landing pad  ·  %d m")%metres
 if safe:
  var walk=d.path
  if not walk.trail or not walk.trail.done:reach=D.t("Checking walking route…")
  elif walk.ready():reach=D.t("Footpath to pier  ·  %d m")%roundi(walk.trail.distance)
  else:reach=D.t("No verified path  ·  %d m direct")%metres
 p.label(reach,Vector2(1072,90),20,p.GOLD,340.,true)
 # Bearing back to the original quay. North stays up on this chart.
 if metres>2:
  var dir:Vector2=-d.target.normalized()
  var c:=Vector2(640,350)+dir*Vector2(423,204)
  var wing:=dir.orthogonal()
  var pts:=PackedVector2Array([c+dir*12,c-dir*8+wing*7,c-dir*4,c-dir*8-wing*7])
  p.draw_circle(c,16,p.NIGHT)
  p.draw_colored_polygon(pts,p.GOLD)
 var rows:={
  "back":[q.glyph("eva_back"),D.t("Back")],
  "find":[q.glyph("quick_ship"),D.t("Find a clearing")],
  "port":["","−"],"starboard":["","+"],"out":["","−"],"in":["","+"],
  "land":[confirm_label(q),D.t("Land here")]}
 for item:String in rows:
  var rect:Rect2=TOOLS[item]
  var gold:bool=(item=="land" and safe) or (item!="land" and d.held==item)
  var label_color:Color=p.NIGHT if gold else (accent if item=="land" else p.IVORY)
  button(p,rect,p.picked if gold else p.slab,rows[item][0],rows[item][1],label_color)
 for a in [[631.,D.t("Turn")],[860.,D.t("Zoom")]]:
  p.label(a[1],Vector2(a[0],601),18,p.IVORY,190.,true,true)

static func pressed(v,event:InputEvent)->bool:
 var d=v.descent
 # A mouse bound to Interact or Quick menu must never commit on press.
 if d.aiming and (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
  return pointer(v,event)
 if event.is_action_pressed("quick_ship"):
  if d.aiming:d.assist()
  else:d.open(v)
  return true
 if d.aiming:
  if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):d.cancel(v);return true
  if event is InputEventKey:
   var key:=confirm_key(v.ship.prompts)
   var code:int=event.physical_keycode if event.physical_keycode else event.keycode
   if event.pressed and not event.echo and (code==key or (key==KEY_ENTER and code==KEY_KP_ENTER)):
    d.accept(v)
   return true
  if event.is_action_pressed("field_interact") or event.is_action_pressed("ui_accept"):d.accept(v);return true
 return pointer(v,event)

static func pointer(v,event:InputEvent)->bool:
 var p=v.panel
 var d=v.descent
 var touch:=event is InputEventScreenTouch or event is InputEventScreenDrag
 var mouse:=event is InputEventMouseButton or event is InputEventMouseMotion
 if not touch and not mouse:return false
 if mouse and (event.device==InputEvent.DEVICE_ID_EMULATION or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED):return false
 if p.factor()<=0.:return false
 var id:int=event.index if touch else -2
 var xy:Vector2=(event.position-p.offset())/p.factor()
 if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
  if d.aiming and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   d.distance=clampf(d.distance+(-5. if event.button_index==MOUSE_BUTTON_WHEEL_UP else 5.),d.MIN_RANGE,d.MAX_RANGE)
  return d.aiming
 var action:=""
 if d.aiming:
  for name:String in TOOLS:
   if TOOLS[name].has_point(xy):action=name;break
 elif d.can_pick(v) and INVITE.has_point(xy):action="invite"
 if event is InputEventScreenDrag or event is InputEventMouseMotion:
  if d.active_finger!=id:return false
  if d.held=="pan" and d.aiming:
   d.drag+=Vector2(event.relative)*Vector2(1.,1.052)*d.distance*.00127/p.factor()
  elif d.held!=action:d.abort_pointer()
  return true
 if event.pressed:
  if d.active_finger!=-1 or (action.is_empty() and not d.aiming):return false
  d.active_finger=id
  d.held="pan" if action.is_empty() else action
  if action in ["port","starboard"]:d.turning=-1. if action=="port" else 1.
  return true
 if id!=d.active_finger:return false
 var previous:String=d.held
 var rotate:float=d.turning
 var residual:Vector2=d.drag
 d.abort_pointer()
 if event.canceled:return true
 if previous=="pan" and d.aiming:
  d.drag=residual;return true
 if previous!=action:return true
 match action:
  "land":d.accept(v)
  "back":d.cancel(v)
  "find":d.assist()
  "invite":d.open(v)
  "port","starboard":
   if d.aiming and rotate!=0.:d.aim(v,d.target,d.heading-rotate*.055)
  "in","out":d.distance=clampf(d.distance+(-10. if action=="in" else 10.),d.MIN_RANGE,d.MAX_RANGE)
 return true
