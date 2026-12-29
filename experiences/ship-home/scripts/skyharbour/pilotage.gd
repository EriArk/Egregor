# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Dock frame in metres. +Z is the traffic lane. Each light clears precisely
## one stretch of it. The ferry can wait at any mark without a timeout.
const BREAKS:=[55.,31.,12.,0.]
const DURATION:=[5.65,5.1,5.75]
const CLASP:=3.0
const DOOR:=1.8
const CALLS:=[[0,1,2],[1,2,0],[2,0,1],[0,2,1],[1,0,2],[2,1,0]]
const KEYS:=["port","upper","starboard"]
const LAMP_NAMES:=["Port light","Mast light","Starboard light"]
enum {READY,WAIT,FLIGHT,CLAMP,HATCH,BERTH,LINE}

var phase:=READY
var destination:=-1
var sequence:=0
var step:=0
var elapsed:=0.
var clock:=0.
var held:=false
var hand:=1
var pulse:=0.
var lamp:=Vector3.ZERO
var events:=PackedStringArray()

static func pattern(port:int,stop:int)->int:
 return (str(port)+"/lamps/"+str(stop)).sha256_text().left(7).hex_to_int()%CALLS.size()

func prepare(port:int,stop:int,lit:int,side:int,regular:bool)->void:
 destination=stop
 sequence=pattern(port,stop)
 hand=-1 if side<0 else 1
 elapsed=0.;clock=0.;pulse=0.;held=false
 events.clear()
 step=clampi(lit,0,3) if stop>=0 else 0
 if regular:step=3
 phase=LINE if regular else READY if stop<0 else BERTH if step==3 else WAIT
 lamp=Vector3.ZERO
 for i in step:lamp[CALLS[sequence][i]]=1.

func wanted()->int:
 if phase!=WAIT or step>=3:return -1
 return CALLS[sequence][step]

func moving()->bool:return phase in [FLIGHT,CLAMP,HATCH]

func advance_to(index:int)->bool:
 if index<0 or wanted()!=index or held:return false
 lamp[index]=1.
 step+=1;elapsed=0.;phase=FLIGHT
 events.append("light")
 return true

func hold(value:bool)->bool:
 if not moving() or held==value:return false
 held=value
 events.append("hold" if held else "release")
 return true

func welcome()->bool:
 if phase!=BERTH:return false
 phase=LINE;elapsed=0.;pulse=1.
 events.append("welcome")
 return true

func span()->float:
 match phase:
  FLIGHT:return DURATION[step-1]
  CLAMP:return CLASP
  HATCH:return DOOR
 return 0.

func _reached()->void:
 elapsed=0.
 match phase:
  FLIGHT:
   if step<3:
    phase=WAIT;events.append("mark")
   else:
    phase=CLAMP;events.append("clamp")
  CLAMP:
   phase=HATCH;events.append("moor");events.append("unseal")
  HATCH:
   phase=BERTH;events.append("berth")

func advance(dt:float)->void:
 if held or dt<=0. or not is_finite(dt):return
 # Avoid composing absurd angular values out of a restored OS timer.
 var left:=minf(dt,60.)
 clock=fposmod(clock+left,3600.)
 pulse=maxf(pulse-left*.66,0.)
 while left>0. and moving():
  var advance_by:=minf(left,maxf(span()-elapsed,0.))
  elapsed+=advance_by
  left-=advance_by
  if elapsed+.000001<span():break
  _reached()

func skip()->void:
 if not moving():return
 if held:hold(false)
 # Stop at the next waiting light even if the frame was very late.
 advance(32.)

func z()->float:
 if phase!=FLIGHT:return BREAKS[step]
 var t:float=elapsed/DURATION[step-1]
 return lerpf(BREAKS[step-1],BREAKS[step],smoothstep(0.,1.,t))

func progress()->float:
 return 1.-z()/BREAKS[0]

func frame()->Transform3D:
 if phase in [CLAMP,HATCH,BERTH,LINE]:return Transform3D.IDENTITY
 # Sway and bank disappear before any boot moves. Idle wave periods
 # divide one hour so wrapping the visual clock cannot jerk the craft.
 var depth:=z()
 var weight:=smoothstep(.0,18.,depth)
 var surge:=0.
 if phase==FLIGHT:surge=sin(PI*elapsed/DURATION[step-1])
 var lateral:=hand*weight*(.125*sin(clock*TAU/12.)+.038)
 var heave:=weight*(.092*sin(clock*TAU/5.+sequence)+.015)
 var lean:=hand*weight*(.014*sin(clock*TAU/8.)+.012*surge)
 var yaw:=hand*weight*.013*cos(clock*TAU/12.)
 var pitch:=weight*.015*surge
 return Transform3D(Basis.from_euler(Vector3(pitch,yaw,lean)),Vector3(lateral,heave,depth))

func snapshot()->Dictionary:
 var run:=progress()
 var thrust:=0.
 if not held:
  if phase==FLIGHT:
   var t:float=elapsed/DURATION[step-1]
   thrust=minf(1.,sin(PI*t)*(.94-.1*step)+.20*(1.-run))
  elif phase==WAIT:thrust=.2*(1.-run)
 var lock:=1. if phase in [HATCH,BERTH,LINE] else smoothstep(0.,CLASP,elapsed) if phase==CLAMP else 0.
 var door:=1. if phase in [BERTH,LINE] else smoothstep(0.,DOOR,elapsed) if phase==HATCH else 0.
 return {"stage":2 if phase==LINE else 0 if phase==READY else 1,"run":run,"selected":wanted(),
  "lock":lock,"thrust":thrust,"clock":clock,"lamps":lamp,"hold":held,"door":door,"pulse":pulse}

