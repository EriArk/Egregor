# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The glass shows a local tuning error, not a map of the ship's surroundings.
## A pulse samples identities once. New transmitters need another pulse.
const Band=preload("radio_band.gd")
const CENTRES:=[Vector2(624,165),Vector2(937,165)]
const DEGREES:=9.
const PULSE:=1.15
const HOLD:=2.4
const NEAR:=1.28
const RADIUS:=.185
const KEYS:=[KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP]
var position:=Vector2(96.,0.)
var region:=-1
var age:=-1.
var echoes:Dictionary={}
var held:=Vector2.ZERO
var triggers:=Vector2.ZERO
var grips:Dictionary={}
var tracking:=""
var elapsed:=0.

func release():
 held=Vector2.ZERO;triggers=Vector2.ZERO;grips.clear()
 tracking="";elapsed=0.

func clear():
 release()
 echoes.clear();age=-1.;region=-1

func sweep(sector:int,rows:Array):
 clear();region=sector;age=0.
 for row in rows:echoes[row.key]=true

func sync(sector:int,rows:Array):
 if age<0:return
 if region!=sector:clear();return
 for key in echoes.keys():
  if not rows.any(func(row):return row.key==key):
   echoes.erase(key)
   if tracking==key:tracking="";elapsed=0.

func revealed(row:Dictionary)->bool:
 return age>=PULSE and not row.is_empty() and echoes.has(row.key)

func offset(row:Dictionary)->Vector2:
 var delta:=Vector2(row.mhz-position.x,(position.y-row.elevation)/DEGREES)
 var phase:float=age*1.54+float(row.key.hash()%628)*.01
 return delta+Vector2(.113*sin(phase),.101*cos(phase*1.28))

func proximity(row:Dictionary)->float:
 if not revealed(row):return 0.
 return 1.-smoothstep(RADIUS,NEAR,offset(row).length())

func nearest(band)->Dictionary:
 # Once the pulse has passed, glass, tone and hold all use the same 2D error.
 if age<PULSE:return band.closest(position.x)
 var best:={}
 var radius:=NEAR
 for row in band.channels:
  if not revealed(row):continue
  var distance:=offset(row).length()
  if distance<radius:
   radius=distance
   best=row
 return best

func advance(dt:float,row:Dictionary)->bool:
 if age<0:return false
 var waiting:=age<PULSE
 age+=dt
 if waiting or not revealed(row) or offset(row).length()>RADIUS:
  tracking="";elapsed=0.;return false
 if tracking!=row.key:tracking=row.key;elapsed=0.
 elapsed+=minf(dt,.1)
 return elapsed>=HOLD

func adjust(step:Vector2):
 position.x=clampf(position.x+step.x,Band.LOW,Band.HIGH)
 position.y=clampf(position.y+step.y*DEGREES,-90.,90.)

func steer(sticks:Vector2,dt:float,row:Dictionary):
 var rate:=held*6.
 for i in 2:rate[i]+=signf(sticks[i])*pow(maxf(0.,absf(sticks[i])-.2)/.8,1.65)*9.
 rate.x+=(triggers.y-triggers.x)*1.3
 adjust(rate*minf(dt,.06)*lerpf(1.,.21,proximity(row)))

func step_axis(i:int,units:float):
 var change:=Vector2.ZERO
 change[i]=units
 adjust(change)

func input(e:InputEvent)->bool:
 if e is InputEventJoypadMotion:
  if e.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
   triggers[int(e.axis==JOY_AXIS_TRIGGER_RIGHT)]=maxf(0.,e.axis_value-.12)/.88
   return true
  return e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]
 if e is InputEventKey and e.keycode in KEYS:
  if e.echo:return true
  var n:=KEYS.find(e.keycode)
  var i:=n/2
  var dir:=1 if n%2 else -1
  if e.pressed:
   step_axis(i,dir*(.05 if e.shift_pressed else .1))
   held[i]=0 if e.shift_pressed else dir
  elif held[i]==dir:held[i]=0
  return true
 for n in 4:
  if e.is_action_pressed(["ui_left","ui_right","ui_down","ui_up"][n],true):
   # Ignore MenuPad's synthesized pulses while steering with either stick.
   if e is InputEventJoypadButton and (absf(Input.get_joy_axis(e.device,JOY_AXIS_LEFT_X))>.2 or absf(Input.get_joy_axis(e.device,JOY_AXIS_LEFT_Y))>.2 or absf(Input.get_joy_axis(e.device,JOY_AXIS_RIGHT_Y))>.2):return true
   step_axis(n/2,(1 if n%2 else -1)*.1)
   return true
 return false

func pointer(e:InputEvent,p:Vector2)->bool:
 var id:=Vector2i(e.device,e.index if e is InputEventScreenTouch or e is InputEventScreenDrag else -1)
 if e is InputEventMouseMotion and (e.button_mask&MOUSE_BUTTON_MASK_LEFT)==0:
  grips.erase(id)
  return false
 var i:=int(p.x>780.)
 if e is InputEventMouseButton or e is InputEventScreenTouch:
  if e.canceled:return grips.erase(id)
  if e is InputEventMouseButton:
   if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
    if p.distance_to(CENTRES[i])>110.:return false
    if e.pressed:step_axis(i,(.05 if e.shift_pressed else .1)*(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1))
    return true
   if e.button_index!=MOUSE_BUTTON_LEFT:return false
  if not e.pressed:return grips.erase(id)
  var radius:=p.distance_to(CENTRES[i])
  if radius>101.:return false
  grips[id]=[i,p,radius<29.]
  return true
 if not grips.has(id):return false
 i=grips[id][0]
 var prev:Vector2=grips[id][1]
 var centre:Vector2=CENTRES[i]
 if not grips[id][2] and prev.distance_to(centre)>25. and p.distance_to(centre)>25.:
  step_axis(i,(prev-centre).angle_to(p-centre)*20./(PI*1.56))
 else:step_axis(i,((p.x-prev.x)-(p.y-prev.y))*.024)
 grips[id][1]=p
 return true
