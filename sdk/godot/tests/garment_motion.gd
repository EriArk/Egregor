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
 return read_channel(layer._fabric[0],index)

func read_channel(output:Layer.Channel,index:int) -> float:
 var i:int=output.indices[index]
 if output.proxy!=null:return output.proxy.values[i]
 return output.instance.get_blend_shape_value(i)

func check_valance(layer:Layer,rig:Skeleton3D) -> void:
 var cloth:=layer._valance
 check(cloth!=null,"Both sundress cuts need the extra cloth channels")
 if cloth==null:return
 rig.reset_bone_poses()
 layer.apply()
 var start:=read_channel(cloth,Layer.Valance.BREEZE)
 for i in 12:layer.apply(1./60.)
 var breeze:=read_channel(cloth,Layer.Valance.BREEZE)
 check(breeze==start if layer._cpu else absf(breeze-start)>.01,"Free hem movement and CPU rest")
 for side in 2:
  rig.reset_bone_poses()
  var shin:=rig.find_bone(["shin.L","shin.R"][side])
  var bent:=rig.get_bone_global_pose(shin)
  bent.origin=Vector3(.20 if side==0 else -.20,.54,.145)
  rig.set_bone_global_pose(shin,bent)
  layer.apply()
  for slot in [Layer.Valance.KNEEL,Layer.Valance.STRIDE]:
   check(read_channel(cloth,slot+side)>.9 and read_channel(cloth,slot+1-side)<.1,"Independent leg clearance")
  check(rig.get_bone_global_pose(shin).is_equal_approx(bent),"Garment cannot move the skeleton")
  var hand:=cloth.hands[side]
  for raised in [false,true]:
   for joint in [hand.x,hand.y]:
    var pose:=rig.get_bone_global_pose(joint)
    pose.origin=Vector3(.12 if side==0 else -.12,.53 if raised else .36,.02)
    rig.set_bone_global_pose(joint,pose)
   layer.apply()
   var free:=read_channel(cloth,Layer.Valance.PALM+side)
   check(free>.9 if raised else free<.1,"Fold must tuck at rest and open when the hand lifts")
 rig.reset_bone_poses()
 layer.apply()
 check(read_channel(cloth,Layer.Valance.KNEEL+1)==0.,"No stale seated folds")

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
 if "--valance" in args:check_valance(layer,rig)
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
