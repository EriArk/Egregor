# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Reed 03, adapted from Pier03/ferry. Run in a staged Ship Home project
## with godot --headless --script res://tools/pier03/ferry/bake.gd
const Workshop:=preload("atelier.gd")
const Fairing:=preload("fairing.gd")
const Coach:=preload("coach.gd")
const Cabin:=preload("cabin.gd")
const OUTPUT:="res://assets/pier03/ferry/"

func field() -> ImageTexture:
 var rng:=RandomNumberGenerator.new()
 rng.seed=3781
 var tile:=PackedByteArray()
 tile.resize(128*128*2)
 for i in 128*128:tile[2*i]=rng.randi()&255
 for z in 128:
  for x in 128:
   var neighbour:=((z+17)%128)*128+(x+37)%128
   tile[2*(z*128+x)+1]=tile[2*neighbour]
 return ImageTexture.create_from_image(Image.create_from_data(128,128,false,Image.FORMAT_RG8,tile))

func _initialize() -> void:
 var boat:=Node3D.new()
 var bridge:=Node3D.new()
 boat.name="Reed03"
 bridge.name="HingedBridge"
 boat.add_child(bridge)
 var m:=Workshop.new()
 Fairing.new().build(m,boat)
 Coach.new().build(m,boat,bridge)
 Cabin.new().build(m,boat)
 var triangles:=0
 for node in boat.find_children("*","",true,false):
  node.owner=boat
  if node is MeshInstance3D:
   triangles+=node.mesh.surface_get_array_index_len(0)/3
  if node is OmniLight3D:
   node.distance_fade_enabled=true
   node.distance_fade_begin=24.
   node.distance_fade_length=12.
 var scene:=PackedScene.new()
 var result:=scene.pack(boat)
 if result==OK:result=ResourceSaver.save(scene,OUTPUT+"reed.scn",ResourceSaver.FLAG_COMPRESS)
 if result==OK:result=ResourceSaver.save(field(),OUTPUT+"field.res",ResourceSaver.FLAG_COMPRESS)
 boat.free()
 if result!=OK:push_error(error_string(result))
 else:print("Reed 03: ",triangles," near triangles, ",scene.get_state().get_node_count()," nodes")
 quit(result)
