# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/population.gd"

var story:=preload("res://scripts/story_finish.gd").new()

func complexion(visual:Node3D,tone:int) -> void:
 super(visual,tone)
 for part:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
  for surface in part.mesh.get_surface_count():
   var src:=part.get_active_material(surface)
   var mat:=story.finish(src)
   if mat!=src:part.set_surface_override_material(surface,mat)

# Shopkeepers work at the storefronts. Keep the same identities, dialogue and
# rental projections as the Crates square, without its off-island room teleports.
func merchant(species:String,at:Vector3,yaw:float,title:String,detail:String,approach:Vector3) -> void:
 if world.counters.has(title):
  var desk:Dictionary=world.counters[title]
  at=desk.seller;yaw=desk.yaw;approach=desk.position
 super(species,at,yaw,title,detail,approach)

func ground(at:Vector3) -> Vector3:
 at.y=.145 if at.z>=59. else .03
 return at
