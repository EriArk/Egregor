# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The nine moving-coil meters mirror the actual pips, powered cores, fuel
## strip and reaction pulse. They have no control over the equipment.
const Trim = preload("res://scripts/hull_trim.gd")
const Kit = preload("res://scripts/wayfarer_engine_kit.gd")
const DIAL = preload("res://assets/wayfarer_engine/_dial.res")
const NEEDLE = preload("res://assets/wayfarer_engine/_needle.res")
var arms:Array[MeshInstance3D]=[]
var plant
var last_turn:Dictionary={}
var elapsed:=0.

func _mount(kit:Kit, socket:Node3D, at:Vector3, yaw:=0.) -> void:
 var meter:=kit.fit(socket,"Dial",DIAL,at,yaw)
 arms.append(kit.fit(meter,"Needle",NEEDLE,Vector3(0,-.031,.049)))

func install(kit:Kit, machines) -> void:
 plant=machines
 var socket:Node3D=plant.panels.switchboard
 for i in 3:_mount(kit,socket,Vector3((i-1)*.277,1.934,.317))
 for key in ["shield-core","shift-core"]:
  var post:Node3D=plant.panels[key]
  last_turn[key]=plant.coils[key].rotation.y
  for s in [-1,1]:_mount(kit,post,Vector3(s*.374,1.868,.774),s*.772)
 for s in [-1,1]:
  _mount(kit,plant.panels["fuel-loop"],Vector3(s*.128,1.691,.306))
 name="PanelMeters"
 Trim.mark(self,Trim.SAUCER)
 socket.add_child(self)
 _refresh(.1)

func _refresh(dt:float) -> void:
 for i in 3:
  var feed:MeshInstance3D=plant.feeds[i+3]
  _point(i,feed.scale.x if feed.visible else 0.)
 var n:=3
 var gain:=Vector2.ZERO
 for key in ["shield-core","shift-core"]:
  var instant:float=plant.coils[key].rotation.y
  var speed:=absf(angle_difference(last_turn[key],instant))/dt
  last_turn[key]=instant
  gain[0 if n==3 else 1]=plant.circuits[key].emission_energy_multiplier
  _point(n,plant.circuits[key].emission_energy_multiplier*.68)
  _point(n+1,speed*.75)
  n+=2
 plant.art.service_finish.set_shader_parameter("circuit_gain",gain)
 _point(7,plant.meter.scale.y if plant.meter.visible else 0.)
 _point(8,plant.chamber.remaining/plant.chamber.SPAN)

func _point(slot:int, value:float) -> void:
 arms[slot].rotation.z=lerpf(1.11,-1.11,clampf(value,0.,1.))

func _process(delta:float) -> void:
 elapsed+=delta
 if elapsed<.1 or not arms[0].is_visible_in_tree():return
 _refresh(elapsed)
 elapsed=0.
