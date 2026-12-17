# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run against a fresh staging directory, after import. No pilot or SDK session.
const Regions=preload("res://scripts/egregore_regions.gd")
const Store=preload("res://scripts/layout_store.gd")
const Hollow=preload("res://scripts/hollow_formation.gd")
const Coast=preload("res://scripts/island_coast.gd")

func _initialize() -> void:
 if DirAccess.make_dir_recursive_absolute("res://data/coasts")!=OK:
  quit(1);return
 var coast:=Coast.new()
 coast.market_district=FileAccess.file_exists("res://market/boardwalk/district.gd")
 for contact in Regions.ISLANDS:
  var spec:Array=Regions.ISLANDS[contact]
  var key:String=Store.BERTH_KEYS[Regions.CONTACTS[contact].site]
  var cut:=Rect2()
  if Hollow.enabled(key,spec[2],Regions.frontier.terrain.has(contact)):
   var cave:=Hollow.new()
   cave.build(key,spec[2])
   cut=cave.cut
  var path:=coast.shore_file(spec[0],64.,spec[1],spec[2],cut)
  var site:=Node3D.new()
  var ground:=coast._generate_shore(site,spec[0],64.,spec[1],spec[2],cut)
  var water:Mesh=site.get_node("Water").mesh
  var bundle:=Resource.new()
  ground.mesh.surface_set_material(0,null)
  water.surface_set_material(0,null)
  bundle.set_meta("ground",ground.mesh)
  bundle.set_meta("water",water)
  var ok:=ResourceSaver.save(bundle,path,ResourceSaver.FLAG_COMPRESS)==OK
  var copy:=Node3D.new()
  var restored:=coast._read_shore(copy,path) if ok else null
  if not restored or restored.mesh.get_faces()!=ground.mesh.get_faces() or copy.get_node("Water").mesh.get_faces()!=water.get_faces():
   push_error("Coast round trip failed for "+key)
   quit(1);return
  var levels:Array=restored.mesh.get_meta(&"relief_levels",[])
  if levels.size()!=2:
   push_error("Missing relief for "+key)
   quit(1);return
  var count:=ground.mesh.get_faces().size()
  for i in levels.size():
   var faces:PackedVector3Array=levels[i].get_faces()
   if faces.is_empty() or faces.size()>=count or faces!=ground.mesh.get_meta(&"relief_levels")[i].get_faces():
    push_error("Invalid relief level "+str(i)+" for "+key)
    quit(1);return
   count=faces.size()
  site.free()
  copy.free()
 print("Verified baked shores: ",Regions.ISLANDS.size())
 quit()
