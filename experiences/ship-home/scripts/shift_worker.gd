# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A short patrol entirely behind the counter or along a work bay. The shared
## regional clock determines the phase, including when an observer returns.
const Resident=preload("res://scripts/port_resident.gd")
var person:Node3D
var player:AnimationPlayer
var model:String
var coat:Color
var identity:String
var job:String
var span:float
var phase:float
# Only the port workshop's two residents face equipment at the end of a walk.
var bench_side:=0
var resident_name:=""
var _checked:=-INF
var _next_check:=-INF

func place(parent:Node3D,at:Vector3,reach:float,outfit:String,color:Color,offset:float,id:String,profession:="") -> void:
 parent.add_child(self);position=at
 span=reach;phase=offset;model=outfit;coat=color
 identity=id;job=profession
 duty(false)

func duty(active:bool) -> void:
 if active and not person:
  person=Node3D.new();add_child(person)
  Resident.dress(person,model,coat,Resident.STAFF_HEIGHT,identity,job)
  player=person.find_child("AnimationPlayer",true,false)
 visible=active
 process_mode=Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
 if active:
  _next_check=-INF
  if not bench_side:step(0.)

func step(clock:float) -> void:
 if not person or not visible:return
 if bench_side and clock>=_checked and clock<_next_check:return
 var t:=fposmod(clock+phase,22.)
 var direction:=1. if t<11 else -1.
 var beat:=fmod(t,11.)
 var progress:=clampf((beat-6.)/3.,0.,1.)
 var moving:=progress>0 and progress<1
 var x:=direction*span*(2.*progress-1.)
 if not bench_side or not is_equal_approx(person.position.x,x):person.position.x=x
 Resident.update_pose(person,player)
 var angle:=PI-direction*PI*.5*smoothstep(0.,.13,progress)*(1.-smoothstep(.87,1.,progress))
 var clip:="Walk" if moving else "Idle"
 if bench_side:
  _checked=clock
  # Idle breathing runs on the rig. Recheck culling occasionally while the
  # feet are planted, then follow the regional clock throughout the walk.
  _next_check=clock+.2 if beat<5.8 or beat>=9. else clock
  if beat<5.8 and direction==-bench_side:
   var look:=smoothstep(.1,1.,beat)*(1.-smoothstep(4.2,5.6,beat))
   angle-=bench_side*(.31 if bench_side>0 else .62)*look
   if beat<1. or beat>4.2:_next_check=clock
  if bench_side>0 and beat>=1.2 and beat<2.9 and player.has_animation("PickUp"):
   clip="PickUp"
 if not bench_side or not is_equal_approx(person.rotation.y,angle):person.rotation.y=angle
 if clip=="PickUp" and player.assigned_animation==clip:return
 if player.current_animation!=clip:player.play(clip,.15)
