# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bazaar population.gd normalizes a 0.48 counter worker to 1.50 m and uses
## 0.46 for a pedestrian. Its walker displays the shared 0.799 m eye line at 1.8x.
## Carry that NPC-to-avatar proportion into the smaller ship walker's frame.
const BAZAAR_TO_DECK := ShipWalker.AVATAR_EYE_HEIGHT / (0.799 * 1.8)
const STAFF_HEIGHT := 1.50 * BAZAAR_TO_DECK
const PASSENGER_HEIGHT := STAFF_HEIGHT * (0.46 / 0.48)

# A ferry roster may be replaced before the renderer has consumed the
# previous frame. Share the small, fixed cast palette across those lifetimes.
static var story:=preload("story_finish.gd").new()
static var outfits:Dictionary[String,StandardMaterial3D]={}

# Cull only the rig. The worker's world clock, interaction anchor and
# deliveries remain live even if the observer is in a different district.
static func update_pose(display:Node3D,animator:AnimationPlayer) -> void:
 var camera:=display.get_viewport().get_camera_3d()
 if not camera:return
 var video:=display.get_node_or_null("/root/GameDisplay")
 var limit:float=112.*video.scenery_scale() if video else 112.
 if display.visible:limit+=6.
 var active:=display.global_position.distance_squared_to(camera.global_position)<limit*limit
 if display.visible!=active:display.visible=active
 if animator.active!=active:animator.active=active

static func dress(keeper:Node3D,model:String,uniform:Color,height:float=STAFF_HEIGHT) -> void:
 var visual:=(load("res://assets/residents/"+model+".glb") as PackedScene).instantiate() as Node3D
 keeper.add_child(visual)
 var bounds:=AABB()
 for part:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
  var box: AABB=(visual.global_transform.affine_inverse()*part.global_transform)*part.get_aabb()
  bounds=bounds.merge(box) if bounds.has_volume() else box
  # Match the skin/eyes treatment of the Bazaar resident cast.
  var palette={"Skin":Color("bf8869"),"Face":Color("352a26"),"Shirt":uniform}
  for surface in part.mesh.get_surface_count():
   var base=part.mesh.surface_get_material(surface)
   if base is StandardMaterial3D and palette.has(base.resource_name):
    var color:Color=palette[base.resource_name]
    var key:=model+"/"+str(base.resource_path)+"/"+str(base.resource_name)+"/"+color.to_html()
    if not outfits.has(key):
     var material:StandardMaterial3D=base.duplicate()
     material.albedo_color=color;material.roughness=.83
     outfits[key]=material
    base=outfits[key]
   var mat:=story.finish(base)
   if mat!=part.get_active_material(surface):part.set_surface_override_material(surface,mat)
 var factor:=height/maxf(bounds.size.y,0.01)
 visual.scale=Vector3.ONE*factor;visual.position.y=-bounds.position.y*factor
 var animator:AnimationPlayer=visual.find_child("AnimationPlayer",true,false)
 animator.get_animation("Idle").loop_mode=Animation.LOOP_LINEAR;animator.play("Idle")
