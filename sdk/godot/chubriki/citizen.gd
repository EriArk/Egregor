# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Cast an existing NPC. No simulation, save keys or multiplayer authority live here.
const Identity=preload("identity.gd")
const Rig=preload("rig.gd")
const MOTION={"none":preload("parts/pose_none.res"),"ticket":preload("parts/pose_ticket.res"),
 "case":preload("parts/pose_case.res"),"sprout":preload("parts/pose_sprout.res")}
const Portrait=preload("portrait.gd")
const Fabric=preload("fabric.gdshader")
const GARMENTS={
 "bread":preload("parts/bread.res"),
 "kerchief":preload("parts/kerchief.res"),"ribbon":preload("parts/ribbon.res"),
 "pin":preload("parts/pin.res"),"lenses":preload("parts/lenses.res"),
 "purser":preload("parts/purser.res"),"garden":preload("parts/garden.res"),
 "smock":preload("parts/smock.res"),"tweed":preload("parts/tweed.res"),
 "socks":preload("parts/socks.res"),"capri":preload("parts/capri.res"),
 "breeches":preload("parts/breeches.res"),
 "shoe_oxford":preload("parts/shoe_oxford.res"),"shoe_garden":preload("parts/shoe_garden.res"),
 "shoe_deck":preload("parts/shoe_deck.res"),
 "hands_none":preload("parts/hands_none.res"),"hands_ticket":preload("parts/hands_ticket.res"),
 "hands_case":preload("parts/hands_case.res"),"hands_sprout":preload("parts/hands_sprout.res")}
var rig:Skeleton3D
var head:Node3D
var player:AnimationPlayer
var look:Dictionary
var hold:=""
var basket:MeshInstance3D
var clock:=.0
var talking:=.0
var _next_face:=.0

func _outfit() -> ShaderMaterial:
 var material:=ShaderMaterial.new()
 material.shader=Fabric
 material.set_shader_parameter("skin",look.skin)
 material.set_shader_parameter("linen",look.shirt)
 material.set_shader_parameter("main_dye",look.main)
 material.set_shader_parameter("trim",look.trim)
 material.set_shader_parameter("trousers",look.pants)
 material.set_shader_parameter("leather",look.leather)
 return material

func build(id:String,model:String,uniform:Color,height:float,role:="",hands_free:=false,skin_tone:=Color.TRANSPARENT) -> void:
 look=Identity.describe(id,model,uniform,role)
 if skin_tone.a>0.:look.skin=skin_tone
 name="Chubrik"
 clock=float(look.seed%131)*.056
 hold="none" if hands_free else look.prop
 rig=Rig.create();add_child(rig)
 var skin:=rig.create_skin_from_rest_transforms()
 var material:=_outfit()
 var pieces:=[look.coat,look.bottom,"shoe_"+look.shoe,"hands_"+hold]
 if look.accessory!="none":pieces.append(look.accessory)
 if look.role=="courier":pieces.append("bread")
 for part:String in pieces:
  var item:=MeshInstance3D.new()
  item.name=part
  item.mesh=GARMENTS[part]
  item.material_override=material
  item.skin=skin
  item.skeleton=NodePath("..")
  item.custom_aabb=AABB(Vector3(-.48,-.12,-.38),Vector3(.96,1.04,.88))
  rig.add_child(item)
  if part=="bread":
   basket=item;basket.hide()
 var neck:=BoneAttachment3D.new()
 neck.name="Neck"
 rig.add_child(neck)
 neck.bone_name="Head"
 head=Portrait.new()
 head.name="Portrait"
 neck.add_child(head)
 head.position=Vector3(0,.116,.015)
 head.build(look)
 # Preserve the same eyeline across headwear. Broader shoulders do not stretch the face.
 rig.scale=Vector3(look.shape,1.,look.shape)
 head.scale=Vector3(1.04/look.shape,1.02,1.04/look.shape)
 scale=Vector3.ONE*height
 player=AnimationPlayer.new()
 player.name="AnimationPlayer"
 add_child(player)
 player.add_animation_library("",MOTION[hold])
 player.play("Idle")
 player.seek(fposmod(clock,player.get_animation("Idle").length),true)

func speak(duration:=3.6) -> void:
 talking=maxf(talking,duration)

func _process(delta:float) -> void:
 clock+=delta
 talking=maxf(0.,talking-delta)
 if clock<_next_face:return
 if not player.active or not is_visible_in_tree():
  _next_face=clock+.2
  return
 var camera:=get_viewport().get_camera_3d()
 var dist_sq:=global_position.distance_squared_to(camera.global_position) if camera else .0
 _next_face=clock+(.0 if dist_sq<18. else .075 if dist_sq<96. else .35)
 var joy:float=look.joy+.055*sin(clock*1.9)
 if player.current_animation=="Wave":joy=.98
 head.emote(clock,smoothstep(0.,.26,talking),joy)
