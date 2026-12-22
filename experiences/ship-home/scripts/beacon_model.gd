# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Lore:=preload("beacon_lore.gd")
var flight
var story:Dictionary
var lamp:=StandardMaterial3D.new()
var previous:=-1
var hailed:=false

static func install(f) -> void:
 for s in Lore.FILES:
  var node:=new()
  node.story=s
  node.flight=f
  node.position=Lore.position_of(s)
  node.name="Beacon_"+s.key
  f.sector_nodes[s.sector].add_child(node)
  node.build()

func part(shape:Mesh,tilt:float) -> void:
 var model:=MeshInstance3D.new()
 model.mesh=shape
 model.material_override=lamp
 model.rotation.x=tilt
 model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(model)

func build() -> void:
 lamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 lamp.emission_enabled=true
 for i in 3:
  var band:=TorusMesh.new()
  band.rings=32;band.ring_segments=6
  band.inner_radius=7.+i*3.;band.outer_radius=band.inner_radius+.67
  part(band,i*PI/3.)
 for sign_y in [-1,1]:
  var spire:=CylinderMesh.new()
  spire.radial_segments=6;spire.top_radius=.18;spire.bottom_radius=2.4;spire.height=21.
  part(spire,0. if sign_y==1 else PI)
  get_child(-1).position.y=sign_y*10.5

func _process(dt:float) -> void:
 var a=flight.avionics
 if a.sector!=story.sector:return
 var n:=Lore.stage(a,story)
 if previous!=n:
  previous=n
  lamp.albedo_color=Lore.tint(n);lamp.emission=lamp.albedo_color
 var d:float=flight.location.distance_to(position)
 if d>Lore.RANGE+80.:hailed=false
 if d>4000.:return
 rotate_y(dt*.25)
 get_child(1).rotate_z(dt*.44)
 lamp.emission_energy_multiplier=1.+.5*sin(rotation.y*12.)
 if not hailed and n==0 and Lore.blocked(flight,story,true)=="":
  hailed=true
  a.say("Beacon in range · Atlas / Beacons / Scan")
