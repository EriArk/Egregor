# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bazaar's 0.48 counter worker has a 1.50 m reference height. A traveller
## uses 0.46 and the shared captain's 0.799 m eyeline displays at 1.8x there.
const Citizen=preload("res://addons/avatar/chubriki/citizen.gd")
const BAZAAR_TO_DECK := ShipWalker.AVATAR_EYE_HEIGHT / (0.799 * 1.8)
const STAFF_HEIGHT := 1.50 * BAZAAR_TO_DECK
const PASSENGER_HEIGHT := STAFF_HEIGHT * (0.46 / 0.48)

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

static func dress(keeper:Node3D,model:String,uniform:Color,height:float=STAFF_HEIGHT,
   id:="",role:="",hands_free:=false) -> void:
 # Field camps and station platforms supply the same key as the on-board list.
 if id.is_empty():id=keeper.get_meta("traveller","")
 if id.is_empty():id="resident/"+model+"/"+uniform.to_html()
 var visual:=Citizen.new()
 keeper.add_child(visual)
 visual.build(id,model,uniform,height,role,hands_free)

static func speak(keeper:Node3D,duration:=3.6) -> void:
 var citizen:=keeper.get_node_or_null("Chubrik") as Citizen
 if citizen:citizen.speak(duration)
