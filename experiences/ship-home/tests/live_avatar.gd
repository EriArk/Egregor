extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 var deadline=Time.get_ticks_msec()+20000
 while home.profile.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
 if home.profile!="ship-check" or not home.walker.visual.has_method("play_action"):
  printerr("Live host avatar was not loaded");quit(1);return
 var presenter=home.walker.visual
 if presenter.find_children("*","MeshInstance3D",true,false).size()<3:
  printerr("Shared avatar meshes missing");quit(1);return
 if home.walker.skeleton==null or not is_instance_valid(home.walker.motion) or not home.walker.motion.ready_to_animate:
  printerr("Shared locomotion rig is incomplete");quit(1);return
 var skeleton:Skeleton3D=home.walker.skeleton
 var thigh:=skeleton.find_bone("thigh.L")
 if thigh<0:
  printerr("Shared rig is missing the left thigh");quit(1);return
 var initial_pose:=skeleton.get_bone_pose_rotation(thigh)
 home.walker.velocity=Vector3(0,0,-2.7);home.walker._locomotion(0.1,2.7)
 if skeleton.get_bone_pose_rotation(thigh).is_equal_approx(initial_pose):
  printerr("Walking did not pose the shared rig");quit(1);return
 var layout=home.rows.duplicate(true)
 # Same-owner appearance notifications may not reset furniture/undo state.
 home.has_undo=true
 home.avatar_client._request("avatar.subscribe")
 for i in 20:await process_frame
 if home.rows!=layout or not home.has_undo:
  printerr("Appearance refresh reset the home");quit(1);return
 home.avatar_client._fail("Test host disconnected")
 if not home.profile.is_empty() or not home.paused:
  printerr("Disconnected identity remained active");quit(1);return
 print("LIVE SHIP AVATAR PASSED");quit(0)
