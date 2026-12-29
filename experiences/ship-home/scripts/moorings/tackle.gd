# SPDX-License-Identifier: GPL-3.0-or-later
extends "drive.gd"
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## The signal hand marks a numbered detent in gold. The actual pointer
## is a triangle so the player need not distinguish any particular hue.
const Ledger=preload("ledger.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Pointer=preload("res://scripts/menu_pointer.gd")
const NAMES:=["Counterweight","Slew rate","Brake tension"]
const VERBS:=["Hoist","Swing","Lower"]
const MOTION:=["Hoisting the crate","Swinging to the pier","Easing onto the skid"]
const CARGO:=Rect2(28.,24.,501.,98.)
const FOOT:=Rect2(28.,532.,1224.,163.)
const UNDO:=Rect2(48.,602.,174.,69.)
const WHEEL:=Rect2(246.,602.,760.,69.)
const SET:=Rect2(1030.,602.,202.,69.)
const STEP:=WHEEL.size.x/NOTCHES
var held:=-1
var device:=-1
var button:=-1
var hover:=-1
var axis:=0

func _release_pointer()->void:
 held=-1;button=-1;device=-1;hover=-1

func reset_contacts()->void:
 _release_pointer();axis=0

static func notch(number:int)->Rect2:
 return Rect2(WHEEL.position+Vector2((number-1)*STEP+4.,1.),Vector2(STEP-8.,WHEEL.size.y-4.))

func press(at:Vector2)->int:
 if not at.is_finite() or state not in [SETTING,RUNNING]:return -1
 if UNDO.has_point(at):return 0
 if state!=SETTING or auto_drive:return -1
 if SET.has_point(at):return NOTCHES+1
 if WHEEL.has_point(at):
  var number:=1+floori((at.x-WHEEL.position.x)/STEP)
  if notch(number).has_point(at):return number
 return -1

func perform(k:int)->void:
 if k==0:cancel();return
 if state!=SETTING or auto_drive:return
 if k==NOTCHES+1:engage()
 elif k>=1 and k<=NOTCHES:tune(k)

func handle(panel,event:InputEvent)->void:
 if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
  var mouse:=event is InputEventMouse
  if event.device==InputEvent.DEVICE_ID_EMULATION:return
  if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:return
  var id:int=-2 if mouse else event.index
  if held==-2 and device==Pointer.DEVICE and event.device!=Pointer.DEVICE and not Pointer.steering():_release_pointer()
  if held!=-1 and (id!=held or device!=event.device):return
  if not event.position.is_finite() or panel.factor()<=0.:reset_contacts();return
  var point:Vector2=(event.position-panel.offset())/panel.factor()
  var k:=press(point)
  hover=k if mouse else -1
  if event is InputEventScreenDrag or event is InputEventMouseMotion:
   if held!=-1 and k!=button:
    # A slide can cross the gutters, but cannot start or finish there.
    if button>=1 and button<=NOTCHES and WHEEL.has_point(point):
     if k>=1 and k<=NOTCHES:button=k
    else:button=-1
   return
  if event.pressed:
   if held==-1 and not event.canceled and k>=0:
    held=id;device=event.device;button=k
  elif held==id:
   var take:=button
   reset_contacts()
   if not event.canceled and take>=0 and take==k:perform(take)
  return
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("quick_ship"):
  reset_contacts();cancel();return
 if event is InputEventJoypadMotion:
  if event.axis!=JOY_AXIS_LEFT_X:return
  if absf(event.axis_value)<.32:axis=0
  elif absf(event.axis_value)>.72 and axis==0:
   _release_pointer()
   axis=int(signf(event.axis_value));tune(detent+axis)
  return
 if auto_drive or state!=SETTING:return
 if event.is_action_pressed("ui_left",true):_release_pointer();tune(detent-1)
 elif event.is_action_pressed("ui_right",true):_release_pointer();tune(detent+1)
 elif event.is_action_pressed("field_interact") or event.is_action_pressed("ui_accept"):_release_pointer();engage()

func _command(p,box:Rect2,id:int,word:String,primary:bool)->void:
 var ink:=Paper.command(p,box,primary,false,hover==id,button==id)
 var keys=p.visit.ship.prompts
 var confirm:=id!=0
 var key:=""
 if not keys.touch and not (confirm and Pointer.steering()):
  # Only MenuPad's normalized context uses menu face labels.
  if keys.gamepad and p.visit.ship.menu_nav.context=="winch":key=keys.menu_key(confirm)
  elif confirm:key=keys.glyph("field_interact")
  else:key=keys.glyph("quick_ship" if keys.gamepad else "ui_cancel")
 var label:=word if key.is_empty() else key+"   "+word
 Paper.print_at(p,box.position+Vector2(10,42),label,box.size.x-20.,23,ink,HORIZONTAL_ALIGNMENT_CENTER)

func _wheel(p:Control,marker:int)->void:
 for number in range(1,NOTCHES+1):
  var box:=notch(number)
  var centre:=box.get_center()
  var current:=number==detent
  var focus:=current and not auto_drive
  var hot:=number==hover or number==button
  var fill:=Paper.SUN if number==marker else Paper.FOG if auto_drive else Paper.SELECTED if current or hot else Paper.PAPER
  var edge:=Paper.HONEY if focus else Paper.SEA if hot else Paper.RULE
  p.draw_style_box(Paper.frame(fill,edge,0,0,16,4 if focus else 2 if hot else 1),box)
  Paper.print_at(p,box.position+Vector2(0,38),str(number),box.size.x,26,Paper.DARK,HORIZONTAL_ALIGNMENT_CENTER,950)
  if current:
   var tip:=centre+Vector2(0,11)
   p.draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(10,12),tip+Vector2(-10,12)]),Paper.HEAD)

func paint(p,person:String,load_name:String)->void:
 if state not in [SETTING,RUNNING,RETURNING]:return
 Paper.card(p,CARGO)
 var seal:=CARGO.position+Vector2(51,49)
 p.draw_circle(seal,32.,Paper.SUN,true,-1.,true)
 Paper.Icons.draw(p,"cargo",seal,38.,Paper.DARK)
 Paper.print_at(p,CARGO.position+Vector2(101,41),load_name,380.,27,Paper.HEAD,HORIZONTAL_ALIGNMENT_LEFT,950)
 Paper.print_at(p,CARGO.position+Vector2(101,75),person,380.,22,Paper.DARK,HORIZONTAL_ALIGNMENT_LEFT,800)
 Paper.card(p,FOOT,Paper.CREAM,30)
 var marker:=target()
 var instruction:=Ledger.t("Match the numbered mark")
 var assist:bool=state==SETTING and not auto_drive and Traits.misaligned(Traits.current(p.visit.ship),detent,marker,stage==2)
 if hint>0. or assist:instruction=Ledger.t("Turn right") if detent<marker else Ledger.t("Turn left")
 if auto_drive:instruction=Ledger.t("Partner at the controls")
 var label:=Ledger.t(NAMES[stage])
 if state==RUNNING:
  label=Ledger.t(MOTION[stage]);instruction=str(roundi(100.*progress))+" %"
 elif state==RETURNING:
  label=Ledger.t("Returning the load");instruction=""
 Paper.pill(p,Rect2(48,547,96,42),Paper.HEAD)
 Paper.print_at(p,Vector2(48,576),"%d / %d"%[stage+1,NAMES.size()],96.,22,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
 Paper.print_at(p,Vector2(162,577),label,445.,25,Paper.HEAD,HORIZONTAL_ALIGNMENT_LEFT,950)
 if state!=RETURNING:_command(p,UNDO,0,p.visit.t("Back"),false)
 if state==SETTING:
  Paper.print_at(p,Vector2(629,576),instruction,463.,22,Paper.ROSE if hint>0. else Paper.DARK,HORIZONTAL_ALIGNMENT_RIGHT)
  Paper.pill(p,Rect2(1110,547,122,42),Paper.SUN)
  Paper.print_at(p,Vector2(1110,576),"←  %d  →"%marker,122.,22,Paper.DARK,HORIZONTAL_ALIGNMENT_CENTER)
  _wheel(p,marker)
  if not auto_drive:_command(p,SET,NOTCHES+1,Ledger.t(VERBS[stage]),detent==marker)
 else:
  Paper.print_at(p,Vector2(1016,576),instruction,210.,24,Paper.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
  var track:=Rect2(247.,630.,758.,10.)
  Paper.pill(p,track,Paper.RULE)
  if progress>0.:Paper.pill(p,Rect2(track.position,Vector2(track.size.x*progress,track.size.y)),Paper.SEA)
  for n:float in MARK:
   var dot:=Vector2(track.position.x+n*track.size.x,track.get_center().y)
   p.draw_circle(dot,10.,Paper.HEAD if progress>=n else Paper.RULE,true,-1.,true)
