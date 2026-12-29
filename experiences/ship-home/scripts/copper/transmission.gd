# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local mechanism, deliberately separate from the saved intervention.
## A lock detent is a stopped physical position. A glance at the dial or a
## half-finished turn on a suspended frame must never commit a repair.
enum {IDLE,COASTING,READY,TURNING,RELEASING,LATCHED,CANCELLING}
const BRAKE_TIME:=.78
const STEP:=.29
const RESTART:=1.32
var state:=IDLE
var start:=0
var notch:=0
var wheel:=0.
var delta:=0
var phase:=0.
var effort:=0.
var feedback:=0.
var goal:=-1
var return_angle:=0.
var _recovery:=0.

func clear()->void:
 state=IDLE;start=0;notch=0;goal=-1;wheel=0.;delta=0;phase=0.
 effort=0.;feedback=0.;return_angle=0.;_recovery=0.

func begin(current:int,target:int)->bool:
 if state!=IDLE or current<0 or target<0 or current>=8 or target>=8 or current==target:return false
 clear()
 start=current;goal=target;notch=current;wheel=float(current);state=COASTING
 effort=1.
 return true

func rotate(direction:int)->bool:
 if state!=READY or absi(direction)!=1:return false
 feedback=0.;phase=0.;state=TURNING;delta=direction
 return true

func release()->bool:
 if state!=READY:return false
 if notch!=goal:
  feedback=2.;return false
 phase=0.;state=RELEASING
 return true

func cancel()->void:
 if state in [IDLE,CANCELLING]:return
 return_angle=wheel
 _recovery=fposmod(float(start)-return_angle+4.,8.)-4.
 state=CANCELLING;phase=0.;feedback=0.

func update(dt:float)->void:
 if not is_finite(dt) or dt<=0.:return
 var step:=minf(.2,dt)
 feedback=maxf(0.,feedback-step)
 if state==IDLE or state==LATCHED or state==READY:return
 var duration:=STEP
 if state==COASTING:duration=BRAKE_TIME
 elif state==RELEASING:duration=RESTART
 elif state==CANCELLING:duration=.63+absf(_recovery)*.16
 phase=minf(1.,phase+step/duration)
 var u:=smoothstep(0.,1.,phase)
 match state:
  COASTING:
   effort=1.-u
   if phase>=1.:state=READY
  TURNING:
   wheel=fposmod(float(notch)+u*float(delta),8.)
   effort=.48*sin(u*PI)
   if phase>=1.:
    notch=posmod(notch+delta,8);wheel=float(notch)
    state=READY;effort=0.
  RELEASING:
   effort=u
   if phase>=1.:state=LATCHED
  CANCELLING:
   wheel=fposmod(return_angle+u*_recovery,8.)
   effort=u
   if phase>=1.:clear()

func animate(pose:Dictionary)->void:
 if state==IDLE:return
 pose.angle=wheel
 pose.brake=state in [READY,TURNING] or (state==COASTING and phase>.45) or (state==CANCELLING and phase<.65)
 pose.progress=phase
 pose.effort=clampf(effort,0.,1.)

func solved(expected:int)->bool:
 return state==LATCHED and notch==goal and goal==expected

