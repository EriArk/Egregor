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
 if active:step(0.)

func step(clock:float) -> void:
 if not person or not visible:return
 var t:=fposmod(clock+phase,22.)
 var direction:=1. if t<11 else -1.
 var progress:=clampf((fmod(t,11.)-6.)/3.,0.,1.)
 var moving:=progress>0 and progress<1
 person.position.x=direction*span*(2.*progress-1.)
 Resident.update_pose(person,player)
 var angle:=PI-direction*PI*.5*smoothstep(0.,.13,progress)*(1.-smoothstep(.87,1.,progress))
 person.rotation.y=angle
 var clip:="Walk" if moving else "Idle"
 if player.current_animation!=clip:player.play(clip,.15)
