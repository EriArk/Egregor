# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## godot --headless --path sdk/godot --script ../tools/chubriki/build.gd
const Jackets = preload("jackets.gd")
const Hands = preload("hands.gd")
const Boots = preload("boots.gd")
const FOLDER:="res://chubriki/parts/"
var errors:=0
func save(b,name:String) -> void:
 var m:ArrayMesh=b.bake()
 var code:=ResourceSaver.save(m,FOLDER+name+".res",ResourceSaver.FLAG_COMPRESS)
 print("%s  v=%s  triangles=%s  %s"%[name,b.pos.size(),b.idx.size()/3,error_string(code)])
 if code!=OK:errors+=1
func _init() -> void:
 DirAccess.make_dir_recursive_absolute(FOLDER)
 for style in ["capri","socks","breeches"]:
  var part:=Boots.new()
  part.bottom(style);save(part,style)
 for style in ["deck","garden","oxford"]:
  var part:=Boots.new()
  part.shoe(style);save(part,"shoe_"+style)
 for style in ["tweed","garden","purser","smock"]:
  var part:=Jackets.new()
  part.cut(style);save(part,style)
 for style in ["kerchief","ribbon","pin","lenses"]:
  var part:=Jackets.new();part.personal(style);save(part,style)
 var tray:=Hands.new();tray.bread();save(tray,"bread")
 for hold in ["none","case","ticket","sprout"]:
  var part:=Hands.new()
  part.hands(hold);save(part,"hands_"+hold)
  var clips:=preload("motion.gd").new().bake(hold)
  var result:=ResourceSaver.save(clips,FOLDER+"pose_"+hold+".res",ResourceSaver.FLAG_COMPRESS)
  if result!=OK:errors+=1
 errors+=preload("portraits.gd").new().bake()
 quit(errors)
