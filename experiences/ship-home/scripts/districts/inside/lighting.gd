# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reversible views of the same district. Keep the landing camera, its lens
## and all previously visible neighbours when going through an interior door.
var _light:={}
var _walk:={}
var _hidden:Array[Node3D]=[]

func enter(v,room:Node3D)->void:
 var s=v.shore
 var w=v.ship.walker
 _walk={"arm":w.arm.position,"far":w.camera.far,"near":s.lens.near}
 _light={"fog":s.env.fog_enabled,"energy":s.env.ambient_light_energy,"ambient":s.env.ambient_light_color,
  "basis":s.sun.basis,"sun":s.sun.light_color,"power":s.sun.light_energy}
 for n in s.get_children():
  if n is Node3D and n!=room and n!=s.lens and n!=s.sun and n.visible:
   _hidden.append(n);n.hide()
 s.env.fog_enabled=false
 s.sun.rotation_degrees=Vector3(-49.,-26.,0.)
 s.sun.light_color=Color("ffe1ba")
 w.camera.far=58.;w.arm.position.x=.31
 s.lens.near=.04

func daylight(v)->float:
 var world=v.ship.flight.avionics.world
 var s=v.shore
 var day:=clampf(s.climate.lighting(world.now+world.fraction).day,0.,1.)
 s.sun.light_energy=lerpf(.27,1.04,day)
 s.env.ambient_light_color=Color("ffcaa8").lerp(Color("e6e3d2"),day)
 s.env.ambient_light_energy=lerpf(.62,.84,day)
 return day

func restore(v)->void:
 if _walk.is_empty():return
 for n:Node3D in _hidden:
  if is_instance_valid(n) and not n.is_queued_for_deletion():n.show()
 _hidden.clear()
 var s=v.shore
 var w=v.ship.walker
 w.camera.far=_walk.far;w.arm.position=_walk.arm;s.lens.near=_walk.near
 s.env.fog_enabled=_light.fog;s.env.ambient_light_energy=_light.energy;s.env.ambient_light_color=_light.ambient
 s.sun.light_energy=_light.power;s.sun.light_color=_light.sun;s.sun.basis=_light.basis;s.light_time=-1.
 _walk.clear();_light.clear()
