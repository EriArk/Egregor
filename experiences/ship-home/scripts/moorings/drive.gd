# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Counterbalance the load, slew with the wind, then ease it onto the skid.
## The signal hand marks a safe detent on each wheel. No timing constraint.
## The ratchet holds between operations; Back rewinds the actual tackle.
const Seed=preload("../region_generator.gd")
const MARK:=[0.,.30,.66,1.]
const TIME:=[2.45,3.65,3.1]
const NOTCHES:=8
enum {IDLE,SETTING,RUNNING,RETURNING,SECURED}
var state:=IDLE
var auto_drive:=false
var stage:=0
var detent:=0
var signals:=PackedInt32Array()
var progress:=0.
var seconds:=0.
var hint:=0.
var _dwell:=0.

func start(key:String,role:int,assisted:bool)->void:
 if state!=IDLE:return
 # A heavier consignment needs more counterweight. The wind and height
 # of the landing stage differ between moorings, not between attempts.
 var weight:int=[3,5,4,7,2,6][clampi(role,0,5)]
 var wind:=int(Seed.sample(key+"/quay/wind")*4.)%4
 var berth:=int(Seed.sample(key+"/quay/slack")*3.)%3
 var slew:=1+wind if weight>4 else 5+wind
 var brake:=6+berth if slew<=4 else 1+berth
 signals=PackedInt32Array([weight,slew,brake])
 auto_drive=assisted
 state=SETTING;stage=0;progress=0.;detent=1
 _dwell=.64;seconds=0.;hint=0.

func target()->int:
 return signals[stage] if state==SETTING or state==RUNNING else 0

func tune(value:int)->bool:
 if state!=SETTING or auto_drive:return false
 var before:=detent
 detent=clampi(value,1,NOTCHES);hint=0.
 return detent!=before

func engage()->bool:
 if state!=SETTING:return false
 if detent!=target():
  hint=1.75
  return false
 hint=0.;state=RUNNING;seconds=0.
 return true

func cancel()->void:
 if state==IDLE or state==RETURNING:return
 hint=0.;auto_drive=false;state=RETURNING
 if progress<=0.:clear()

func clear()->void:
 state=IDLE;stage=0;detent=0;progress=0.;seconds=0.
 auto_drive=false;signals.clear();hint=0.;_dwell=0.

func tick(dt:float)->void:
 if not is_finite(dt) or dt<=0.:return
 dt=minf(dt,.16)
 hint=maxf(0.,hint-dt)
 if state==SETTING and auto_drive:
  _dwell-=dt
  if _dwell<=0.:
   if detent==target():engage()
   else:
    detent+=signi(target()-detent)
    _dwell=.36 if detent==target() else .106
 elif state==RUNNING:
  seconds+=dt
  var duration:float=TIME[stage]
  # The mechanism itself eases the shaft, line and boom. Keep its time
  # uniform here so the hoist can release and take up slack independently.
  progress=lerpf(MARK[stage],MARK[stage+1],minf(1.,seconds/duration))
  if seconds>=duration:
   progress=MARK[stage+1]
   if stage==2:state=SECURED
   else:
    stage+=1;seconds=0.;state=SETTING;_dwell=.76
 elif state==RETURNING:
  progress=move_toward(progress,0.,dt*.35)
  if progress==0.:clear()

