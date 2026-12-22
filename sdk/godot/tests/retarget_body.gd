# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise the resolved rig, including GPU weight delivery and GLES fallback.
const Presenter=preload("../avatar_presenter.gd")
const Motion=preload("../avatar_locomotion.gd")
const Shapes=preload("../avatar_correctives.gd")
var failed:=false
func check(ok:bool,why:String) -> void:
 if not ok and not failed:failed=true;push_error(why)
func _initialize() -> void:run.call_deferred()
func relative(sk:Skeleton3D,bone:String) -> Quaternion:
 var id:=sk.find_bone(bone)
 return sk.get_bone_rest(id).basis.get_rotation_quaternion().inverse()*sk.get_bone_pose_rotation(id)
func roll(q:Quaternion) -> float:return absf(wrapf(2*atan2(q.y,q.w),-PI,PI))
func run() -> void:
 var path:=""
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--descriptor="):path=arg.trim_prefix("--descriptor=")
 if not FileAccess.file_exists(path):quit(2);return
 var descriptor:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
 for cpu in [false,true]:
  var avatar:=Presenter.from_descriptor(descriptor)
  root.add_child(avatar)
  if cpu:avatar._prepare_cpu_correctives(avatar.facial_rig.get("controls",[]),true)
  var m:=Motion.new();root.add_child(m)
  if not m.bind(avatar):push_error("Rig");quit(1);return
  var sk:=m.target
  var shapes:=Shapes.new();shapes.bind(avatar,sk)
  check(shapes._groups.size()==6 and shapes._cpu==cpu,"Complete arm, elbow and hip shape tracks")
  var top:=0.0;var spine:=0.0;var chest:=0.0;var max_knee:=0.0;var max_arm:=0.0
  for clip in ["Idle","Walk","Sprint","Jump","Crouch_Idle","Sitting_Idle","Interact","PickUp_Table","Roll","mobility/slide","mobility/bullet_jump"]:
   m.player.play(clip,0)
   for frame in 19:
    m.player.seek(m.player.current_animation_length*frame/18,true)
    m.player.advance(0)
    m.balance_joints=false;m.apply_pose(0)
    var original:=sk.get_bone_global_pose(sk.find_bone("chest")).basis
    var ankle:=sk.get_bone_global_pose(sk.find_bone("foot.L"))
    m.balance_joints=true;m.apply_pose(0)
    var result:=sk.get_bone_global_pose(sk.find_bone("foot.L"))
    check(result.origin.distance_to(ankle.origin)<.0001 and result.basis.is_equal_approx(ankle.basis),"Preserve ankle position and sole orientation")
    check(sk.get_bone_global_pose(sk.find_bone("chest")).basis.is_equal_approx(original),"Preserve upper body heading")
    if clip=="Crouch_Idle":
     spine=maxf(spine,relative(sk,"spine").angle_to(Quaternion.IDENTITY))
     chest=maxf(chest,relative(sk,"chest").angle_to(Quaternion.IDENTITY))
    for side in [".L",".R"]:
     max_knee=maxf(max_knee,roll(relative(sk,"shin"+side)))
     max_arm=maxf(max_arm,roll(relative(sk,"forearm"+side)))
    shapes.apply()
    for group in shapes._groups:
     for channel in group.outputs:
      for j in channel.indices.size():
       var idx:int=channel.indices[j]
       if idx<0:continue
       var actual:float=channel.proxy.values[idx] if cpu else channel.instance.get_blend_shape_value(idx)
       check(is_finite(actual) and actual>=0 and actual<=1.001 and absf(group.last[j]-actual)<.0001,"Valid body and clothing weights")
       top=maxf(top,actual)
  check(spine>.3 and chest<.8,"Share crouch bend along spine")
  check(max_knee<.261 and max_arm<1.311 and top>.65,"Twist constraints and active correctives")
  sk.reset_bone_poses();shapes.apply()
  for group in shapes._groups:check(group.last.count(0.0)==group.last.size(),"Rest clears shapes")
  print("cpu=",cpu," crouch %.1f / %.1f, axial knee %.1f arm %.1f, corrective peak %.3f"%[rad_to_deg(spine),rad_to_deg(chest),rad_to_deg(max_knee),rad_to_deg(max_arm),top])
  m.free();avatar.free()
 quit(1 if failed else 0)
