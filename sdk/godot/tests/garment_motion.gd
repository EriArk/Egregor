# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Supply a resolved SDK look with a skirt or workshop coat.
const Presenter=preload("../avatar_presenter.gd")
const Layer=preload("../avatar_correctives.gd")
var errors:Array[String]=[]

func check(ok:bool,reason:String) -> void:
 if not ok and reason not in errors:
  errors.append(reason)
  push_error(reason)

func sample(layer:Layer,index:int) -> float:
 var output=layer._fabric[0]
 var i:int=output.indices[index]
 if output.proxy!=null:return output.proxy.values[i]
 return output.instance.get_blend_shape_value(i)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var args:=OS.get_cmdline_user_args()
 if args.is_empty():quit(2);return
 var avatar=Presenter.from_descriptor(JSON.parse_string(FileAccess.get_file_as_string(args[0])))
 if not avatar:quit(2);return
 root.add_child(avatar)
 avatar.animation_player.stop()
 if "--cpu" in args and avatar._cpu_correctives.is_empty():
  avatar._prepare_cpu_correctives(avatar.facial_rig.get("controls",[]),true)
 var rig:Skeleton3D=avatar.find_children("*","Skeleton3D",true,false)[0]
 rig.reset_bone_poses()
 var layer:=Layer.new()
 layer.bind(avatar,rig)
 if layer._fabric.is_empty():push_error("No fabric targets");quit(1);return
 var outputs:Array[float]=[]
 for hz:int in [30,60]:
  var dt:=1.0/hz
  avatar.transform=Transform3D.IDENTITY
  layer.apply()
  for frame in hz/2:
   avatar.position.z+=2.0*dt
   layer.apply(dt)
  outputs.append(sample(layer,2))
  check(sample(layer,2)>.4 and sample(layer,3)==0,"Forward movement deflects the back")
  avatar.position.x+=5.0
  layer.apply(dt)
  check(sample(layer,2)==0 and sample(layer,0)==0,"Teleport does not kick cloth")
  for frame in hz/2:
   avatar.rotate_y(dt*3.0)
   layer.apply(dt)
  check(sample(layer,0)>.1,"Turn response")
  for frame in hz:layer.apply(dt)
  check(sample(layer,0)==0,"Rest settles")
 check(absf(outputs[0]-outputs[1])<.06,"30 and 60 Hz response agree")
 for side in 2:
  rig.reset_bone_poses()
  var thigh:=rig.find_bone(["thigh.L","thigh.R"][side])
  var pose:=rig.get_bone_global_pose(thigh)
  pose.basis=Basis(Vector3.RIGHT,-1.1)*pose.basis
  rig.set_bone_global_pose(thigh,pose)
  layer.apply()
  check(sample(layer,4+side)>.6 and sample(layer,5-side)<.1,"Only bent knee lifts its panel")
 print("GARMENT MOTION ", "CPU" if layer._cpu else "GPU", " ",outputs," ",errors)
 avatar.free()
 quit(0 if errors.is_empty() else 1)
