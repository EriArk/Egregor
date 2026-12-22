# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/island_settlement.gd"
## Keep the settlement catalogue, volunteer plots, lights, doors, wayfinding,
## and translated lettering of Echo Orchard. Only its models come from here.
const ROOT:="res://assets/pier03/village/"
const Wharf=preload("wharf/wharf.gd")
var ink:ShaderMaterial
var owner:Node3D

static func finish(is_pad:=false)->ShaderMaterial:
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/pier03/village.gdshader")
 mat.set_shader_parameter("wood",Wharf._map("grain"))
 mat.set_shader_parameter("apron",is_pad)
 return mat

static func model(parent:Node3D,frame:Transform3D,key:String,mat:ShaderMaterial)->MeshInstance3D:
 var draw:=MeshInstance3D.new()
 draw.name=key.capitalize()
 draw.mesh=load(ROOT+key+".res")
 draw.material_override=mat
 draw.transform=frame
 draw.visibility_range_end=540. if key!="road" else 209.
 draw.lod_bias=1.2 if key!="road" else .45
 parent.add_child(draw)
 return draw

static func pad(parent:Node3D,at:Vector3,main:bool)->void:
 var link:=model(parent,Transform3D(Basis.IDENTITY,at),"arrival" if main else "summit",finish(true))
 link.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build(parent:Node3D,layout:Dictionary,art:ShipInterior,walk_layer:int,district:Dictionary={}) -> Vector3:
 ink=finish()
 owner=Node3D.new()
 owner.name="Glasshouses"
 parent.add_child(owner)
 for i in layout.plots.size():
  var lot:Dictionary=layout.plots[i]
  var frame:=Transform3D(Basis(Vector3.UP,lot.yaw),Plan.point(lot.center))
  model(owner,frame,"plot%d"%i,ink)
 return super.build(owner,layout,art,walk_layer,district)

func cottage(lot:Dictionary,lane:Vector3,_display:bool)->void:
 var frame:=Transform3D(Basis(Vector3.UP,lot.yaw),Plan.point(lot.center))
 var w:=float(lot.width);var d:=float(lot.depth)
 var footing:=float(lot.footing)+.4
 var height:=1.68 if lot.kind=="quarters" else 1.88
 collision(frame.translated_local(Vector3.UP*(height-footing)*.5),Vector3(w,height+footing,d))
 # Two sloping roof colliders keep a jump onto a ridge grounded.
 var rise:=.68 if lot.kind=="growhouse" else .94
 var slope:=atan2(rise,w*.5)
 for side:float in [-1.,1.]:
  var roof:=Transform3D(Basis(Vector3.FORWARD,slope*side),Vector3(w*.25*side,height+rise*.5-.056,0))
  collision(frame*roof,Vector3(w*.5/cos(slope)+.1,.18,d+.18))
 var entry:=frame*Vector3(-w*.22,.105,d*.5+.04)
 footbridge(lane+Vector3.UP*.15,entry)
 if lot.kind=="depot":
  depot=frame*Vector3(w*.21,.76,d*.5+.30)
  collision(frame.translated_local(Vector3(w*.21,.324,d*.5+.18)),Vector3(1.13,.65,.36))

func footbridge(lane:Vector3,door:Vector3)->void:
 var line:=Basis.looking_at(door-lane,Vector3.UP,true)
 var frame:=Transform3D(line,(door+lane)*.5)
 var size:=Vector3(.878,.103,lane.distance_to(door))
 collision(frame,size)
 model(owner,frame.scaled_local(Vector3(.55,.56,size.z)),"road",ink)

func boardwalk(vertices:Array)->void:
 var path:PackedVector3Array=preload("plan.gd").lanes
 for i in range(1,vertices.size()):
  var a:=path[i-1]
  var b:=path[i]
  var frame:=Transform3D(Basis.looking_at(b-a,Vector3.UP,true),(a+b)*.5+Vector3.UP*.11)
  var run:=a.distance_to(b)+.035
  collision(frame,Vector3(1.60,.18,run))
  model(owner,frame.scaled_local(Vector3(1.,1.,run)),"road",ink)

# The parent writes both signs in the same frames and registers their lights.
# Their physical enclosures are already part of the corresponding baked mesh.
func part(_frame:Transform3D,_offset:Vector3,_size_m:Vector3,_tint:String,_roof:=false)->void:pass
func round_part(_frame:Transform3D,_tint:String,_oval:=false)->void:pass
