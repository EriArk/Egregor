# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run with two distinct SDK appearances in a disposable game project.
const Story=preload("res://scripts/story_finish.gd")
var failed:=false

func check(ok:bool,why:String) -> void:
 if not ok:failed=true;push_error(why)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var outfits:=[]
 for key in ["SHIP_TEST_DESCRIPTOR","SHIP_TEST_ALTERNATE"]:
  var file:=OS.get_environment(key)
  if not FileAccess.file_exists(file):push_error("Set "+key);quit(1);return
  var desc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(file))
  desc.profile="test"
  outfits.append(desc)
 check(outfits[0].sha256!=outfits[1].sha256,"Need two different outfits")
 var w=preload("res://scripts/walker.gd").new()
 root.add_child(w)
 var saved:Node3D
 var skin:Material
 for index in [0,1,0]:
  if not w.install_avatar(outfits[index]):push_error("Missing outfit");quit(1);return
  var body:MeshInstance3D=w.visual.find_child("Trainer_Body",true,false)
  var face:=body.get_active_material(0) as ShaderMaterial
  check(face!=null and face.get_shader_parameter("role")==Story.SKIN,"Skin response")
  check(body.mesh.surface_get_material(0) is StandardMaterial3D,"Source mesh changed")
  check(w.shadow.rig==w.skeleton and w.shadow.material_override!=null,"Stale foot rig")
  if not saved:saved=w.visual;skin=face
  elif index==1:check(w.visual!=saved and face!=skin,"Independent pilot palette")
  else:check(w.visual==saved and face==skin,"Reusing an outfit rebuilt the finish")
  var seen:=false
  for part:MeshInstance3D in w.visual.find_children("*","MeshInstance3D",true,false):
   if not part.name.begins_with("eyes-") or not part.name.ends_with("-iris"):continue
   seen=true
   check(part.get_active_material(0)==part.mesh.surface_get_material(0),"Iris paint overwritten")
  check(seen,"Use a pilot with painted eyes")
 w.anonymous()
 check(w.shadow.material_override==null and not w.shadow.rig,"Guest retained old contacts")
 w.free()
 var style:=Story.new()
 for property in ["emission_enabled","metallic","transparency","uv1_triplanar"]:
  var mat:=StandardMaterial3D.new()
  mat.set(property,true if property.ends_with("enabled") or property=="uv1_triplanar" else 1)
  check(style.finish(mat)==mat,"Overrode "+property)
 if not failed:print("PILOT FINISH: PASS")
 quit(int(failed))
