# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One lightweight display per active caster. Host snapshots may skip several ticks.
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
var seed:Vector3
var affinity:int
var elapsed:=0.
var radius:=.0
var previous:=-1
var orb:MeshInstance3D
var halo:MeshInstance3D
var filament:MeshInstance3D
var motes:Array[MeshInstance3D]=[]

func setup(fx,spell:Spell) -> void:
 seed=spell.start;affinity=spell.element
 var color:Color=Spell.Fields.COLORS[affinity]
 orb=fx.part(self,"orb",Vector3.ZERO,Vector3.ONE*.18,Color("edffff"))
 halo=fx.part(self,"ring",Vector3.ZERO,Vector3.ONE,color)
 filament=fx.part(self,"orb",Vector3.ZERO,Vector3.ONE,color)
 var pair:=Spell.Fields.parts(affinity)
 for i in 6:
  var part:int=pair.y if pair.y>=0 and i%2 else pair.x
  motes.append(fx.part(self,"gem",Vector3.ZERO,Vector3.ONE,Spell.Fields.COLORS[part]))

func update(spell:Spell,dt:float) -> void:
 elapsed+=dt
 var deployed:=spell.age>=spell.arrival
 var link:=deployed and spell.form==Spell.Form.LINK
 var ring:=deployed and spell.form==Spell.Form.RING
 var progress:=clampf(float(spell.age-spell.arrival)/Spell.ARM,0.,1.)
 var goal:=spell.radius(spell.age) if ring or link else .14
 var mix:=1. if previous<0 else 1.-exp(-31.*dt)
 position=position.lerp(spell.point,mix)
 previous=spell.age
 radius=lerpf(radius,maxf(.08,goal),mix)
 orb.scale=Vector3.ONE*(.14+.044*sin(elapsed*16.)+.08*spell.charge*.01)
 halo.scale=Vector3(radius,.29,radius)
 halo.transparency=.42 if link and progress<1. else .18
 halo.rotation.z=0. if ring else (.3 if link else elapsed*6.)
 var tail:=spell.end-position if link else (spell.start-spell.end).limit_length(.73)
 filament.visible=not ring and tail.length()>.04
 if filament.visible:
  filament.position=tail*.5
  filament.quaternion=Quaternion(Vector3.UP,tail.normalized())
  filament.scale=Vector3(.032,tail.length(),.032)
 for i in motes.size():
  var a:=elapsed*3.1+i*TAU/motes.size()
  var scale_factor:=.5+progress*.5 if link else 1.
  motes[i].position=Vector3(sin(a)*radius*scale_factor,.12*cos(2.*a),cos(a)*radius*scale_factor)
  motes[i].scale=Vector3(.051,.16 if ring or link else .085,.051)
  motes[i].rotation=Vector3(.31*cos(a),a,.31*sin(a))
