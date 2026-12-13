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
static var outfits:Dictionary[String,StandardMaterial3D]={}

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
    part.set_surface_override_material(surface,outfits[key])
 var factor:=height/maxf(bounds.size.y,0.01)
 visual.scale=Vector3.ONE*factor;visual.position.y=-bounds.position.y*factor
 var animator:AnimationPlayer=visual.find_child("AnimationPlayer",true,false)
 animator.get_animation("Idle").loop_mode=Animation.LOOP_LINEAR;animator.play("Idle")
