# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The bake uses shore metres. Register flight boxes only for the high
## outcrops and share one static body between all walkable ledges.
const Granite=preload("granite.gdshader")
const ASSETS:="res://assets/pier03/coast/"

static func install(f,shore:Node3D,sector_center:Vector3,_layout:Dictionary)->void:
 var masses:=load("res://assets/pier03/stones/bluffs.scn").instantiate() as Node3D
 var paint:=ShaderMaterial.new()
 paint.shader=Granite
 for source:String in ["granite","fault","ripples"]:
  paint.set_shader_parameter(source,load(ASSETS+source+".res"))
 for node in masses.get_children():
  if node is MeshInstance3D:
   node.material_override=paint
   if node.name==&"Lagoon":node.layers|=f.orchard_weather.MIRROR_LAYER
 var ledges:=masses.get_node("Ledges") as StaticBody3D
 ledges.collision_layer=f.WALK_LAYER
 ledges.collision_mask=0
 shore.add_child(masses)
 for hull:AABB in masses.get_meta("air"):
  f.solid(sector_center+hull.get_center(),hull.size)
