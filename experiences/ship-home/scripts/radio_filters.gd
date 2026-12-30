# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Siskin=preload("siskin/radio.gd")
## The coarse dial selects a carrier. Each carrier has a repeatable sub-band
## offset and a rotating filter. The ship keeps the tuned filters on link.
enum Mode { LEFT, LINEAR, RIGHT }
const MODES:=["Left","Linear","Right"]
const CENTRES:=[Vector2(815,144),Vector2(1020,144)]
const KEYS:=[KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP]
const STEP:=Vector2(2.,6.)
const FINE:=Vector2(.5,1.)
const THRESHOLD:=.80
var mode:=Mode.LINEAR
var target_mode:int
var target:=Vector2.ZERO
var setting:=Vector2.ZERO
var width:=Vector2.ZERO
var held:=Vector2.ZERO
var grips:Dictionary={}
const TRAFFIC_SECONDS:=2.4
const SECONDS:=[180.,375.,600.]
const DRIFT_PERIOD:=300.
var duration:=TRAFFIC_SECONDS
var density:=-1
var cycle:=-1
var tone:=""
var phase:=0.
var stalled:=0.
var warned:=false
var carrier:=""
var sector:=-1
var elapsed:=0.
var retry:=false

func begin(row:Dictionary,region:int):
 # Same incident through a different relay has the same signature. Leave a
 # clear error on BOTH controls at acquisition, even on a distress beacon.
 carrier=row.key
 sector=region
 tone=row.tone
 cycle=row.get("cycle",-1)
 density=row.get("density",-1)
 duration=SECONDS[density] if density>=0 else TRAFFIC_SECONDS
 elapsed=0.;phase=0.;stalled=0.;warned=false
 var rng:=RandomNumberGenerator.new()
 rng.seed=("carrier/v1/%d/"%region+str(row.key)).hash()
 target_mode=rng.randi_range(0,2)
 target.x=rng.randi_range(16,43)*(-1 if rng.randi()&1 else 1)
 target.y=rng.randi_range(55,305)
 width=Vector2(38,110)
 if row.tone=="rescue":width=Vector2(48,140)
 elif row.tone in ["recorder","assay","hostile","echo","visitor"]:width=Vector2(29,82)
 mode=Mode.LINEAR
 setting=Vector2.ZERO
 retry=false
 release()

func reset():
 release()
 carrier="";sector=-1;elapsed=0.;retry=false;cycle=-1;density=-1;duration=TRAFFIC_SECONDS

func complete()->bool:
 return carrier!="" and elapsed>=duration

func receive(delta:float):
 if carrier=="" or retry or complete():return
 # Only a running transmission moves. Use bounded steps for time skips.
 if density<=0 or elapsed==0. and efficiency()==0.:
  elapsed=minf(duration,elapsed+maxf(0.,delta)*efficiency())
  return
 while delta>0. and not complete():
  var step:=minf(.5,delta)
  elapsed=minf(duration,elapsed+step*efficiency())
  phase=fposmod(phase+step,DRIFT_PERIOD)
  delta-=step

func warning()->bool:
 var q:=quality()
 return minf(q.x,q.y)<.88

func countdown()->String:
 var speed:=efficiency()
 if speed<=0.:return "Paused"
 var seconds:=ceili((duration-elapsed)/speed)
 return "%d:%02d"%[seconds/60,seconds%60]

func snapshot()->Dictionary:
 var data:={"sector":sector,"cycle":cycle,"elapsed":elapsed,"phase":phase,
  "offset":setting.x,"angle":setting.y,"mode":mode}
 if carrier==Siskin.KEY:data.key=carrier
 return data

func restore(row:Dictionary,data:Dictionary):
 begin(row,int(data.sector))
 elapsed=data.elapsed;phase=data.phase
 setting=Vector2(data.offset,data.angle);mode=int(data.mode)
 retry=complete()

static func valid(data:Dictionary,level:int)->bool:
 for name in ["elapsed","phase","offset","angle","mode"]:
  var n=data.get(name)
  if not (n is float or n is int) or not is_finite(n):return false
 return data.elapsed>0 and data.elapsed<=SECONDS[level] and data.phase>=0 and data.phase<DRIFT_PERIOD \
  and (level>0 or data.phase==0) and data.offset>=-50 and data.offset<=50 and data.angle>=0 and data.angle<360 \
  and data.mode>=0 and data.mode<MODES.size() and int(data.mode)==data.mode

func release():
 held=Vector2.ZERO
 grips.clear()

func adjust(change:Vector2):
 setting.x=clampf(setting.x+change.x,-50.,50.)
 setting.y=fposmod(setting.y+change.y,360.)

func error()->Vector2:
 var centre:=target
 if density>0 and phase!=0.:
  # Two slow cycles. A centred receiver stays above 80% unattended.
  # A marginal lock can fade and come back without losing any bytes.
  var wave:=TAU*phase/DRIFT_PERIOD
  var drift:=Vector2(sin(3.*wave),sin(2.*wave))*(.11 if density==1 else .18)
  centre+=width*drift
  centre.x=clampf(centre.x,-50.,50.)
 return Vector2(setting.x-centre.x,wrapf(setting.y-centre.y,-180.,180.))

static func response(miss:float)->float:
 # Keep a slope even near the stops so the first turn gives useful feedback.
 if miss>.24:return THRESHOLD/(1.+1.25*(miss-.24))
 return minf(1.,1.04-miss)

func quality()->Vector2:
 var miss:=error().abs()/width
 # A narrow maximum makes it possible to get 100% with a D-pad. Wrong
 # handedness prevents a lock, but does not mask frequency feedback.
 return Vector2(response(miss.x),response(miss.y) if mode==target_mode else 0.)

func efficiency()->float:
 var q:=quality()
 if minf(q.x,q.y)<THRESHOLD:return 0.
 var accuracy:=inverse_lerp(THRESHOLD,1.,(q.x+q.y)*.5)
 if density>=0:return lerpf(2./3.,1.,accuracy)
 return .24+.76*accuracy

func steer(axes:Vector2,delta:float):
 var velocity:=held*.78
 for i in 2:
  velocity[i]+=signf(axes[i])*pow(maxf(0.,absf(axes[i])-.2)/.8,1.65)
 adjust(velocity*Vector2(53.,175.)*minf(delta,.06))

func input(e:InputEvent)->bool:
 if retry:return false
 if e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):
  mode=(mode+1)%MODES.size()
  return true
 if e is InputEventKey and e.keycode in KEYS:
  if e.echo:return true
  var n:=KEYS.find(e.keycode)
  var i:=n/2
  var dir:=1 if n%2 else -1
  if e.pressed:
   var shift:=Vector2.ZERO
   shift[i]=dir*(FINE if e.shift_pressed else STEP)[i]
   adjust(shift)
   held[i]=0 if e.shift_pressed else dir
  elif held[i]==dir:held[i]=0
  return true
 if e is InputEventJoypadMotion:return e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y,JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]
 for n in 4:
  if e.is_action_pressed(["ui_left","ui_right","ui_down","ui_up"][n],true):
   # The menu also synthesizes D-pad pulses for held left-stick input.
   if e is InputEventJoypadButton and (absf(Input.get_joy_axis(e.device,JOY_AXIS_LEFT_X))>.2 or absf(Input.get_joy_axis(e.device,JOY_AXIS_LEFT_Y))>.2):return true
   var change:=Vector2.ZERO
   change[n/2]=STEP[n/2]*(1 if n%2 else -1)
   adjust(change)
   return true
 return false

static func selector(i:int)->Rect2:
 return Rect2(722+134*i,288,124,54)

func pointer(e:InputEvent,p:Vector2)->bool:
 if retry:return false
 var id:=Vector2i(e.device,e.index if e is InputEventScreenTouch or e is InputEventScreenDrag else -1)
 if e is InputEventMouseMotion and (e.button_mask&MOUSE_BUTTON_MASK_LEFT)==0:
  grips.erase(id)
  return false
 var i:=0 if p.x<917. else 1
 if e is InputEventMouseButton or e is InputEventScreenTouch:
  if e.canceled:return grips.erase(id)
  if e is InputEventMouseButton:
   if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
    if p.distance_to(CENTRES[i])>105.:return false
    if e.pressed:
     var change:=Vector2.ZERO
     change[i]=(FINE if e.shift_pressed else STEP)[i]*(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
     adjust(change)
    return true
   if e.button_index!=MOUSE_BUTTON_LEFT:return false
  if not e.pressed:return grips.erase(id)
  for j in 3:
   if selector(j).has_point(p):
    mode=j
    return true
  if p.distance_to(CENTRES[i])>103.:return false
  grips[id]=[i,p,p.distance_to(CENTRES[i])<=26.]
  return true
 if not grips.has(id):return false
 i=grips[id][0]
 var prev:Vector2=grips[id][1]
 var centre:Vector2=CENTRES[i]
 var offset:=Vector2.ZERO
 # Grip the rim to rotate or drag from the hub for linear adjustment.
 var diff:=p-prev
 if not grips[id][2] and prev.distance_to(centre)>26. and p.distance_to(centre)>26.:
  offset[i]=(prev-centre).angle_to(p-centre)*(100./(PI*1.56) if i==0 else 360./TAU)
 else:offset[i]=(diff.x-diff.y)*(.23 if i==0 else .9)
 grips[id][1]=p
 adjust(offset)
 return true
