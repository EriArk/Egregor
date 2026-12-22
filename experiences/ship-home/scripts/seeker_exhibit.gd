# SPDX-License-Identifier: GPL-3.0-or-later
extends SubViewportContainer
## One isolated display case. Reuse the same SDK creatures, tools and catch
## meshes as the game, without instancing an island, AI or scan targets.
const Animal=preload("res://addons/avatar/fauna/animal.gd")
const Field=preload("field_catalogue.gd")
const Fauna=preload("field_fauna.gd")
const Gene=preload("res://addons/avatar/fauna/genome.gd")
const Reef=preload("reef_fish.gd")
var viewport3d:SubViewport
var turntable:Node3D
var actor
var held:=false
var spin:=0.
var clock:=0.

func clear():
 actor=null;turntable=null;held=false;spin=0.
 if viewport3d:
  remove_child(viewport3d);viewport3d.queue_free();viewport3d=null
 hide();set_process(false)

func display(row:Dictionary,ship)->bool:
 clear()
 var key:String=row.get("specimen","")
 var kinds=Field.Species
 if not (row.has("tool") or key in kinds.KINDS or key in kinds.LABELS.values() or key in Field.Fish.SPECIES or key in Field.Garden.PLANTS or key in Field.Mine.ORES):return false
 viewport3d=SubViewport.new()
 viewport3d.transparent_bg=true;viewport3d.own_world_3d=true
 viewport3d.size=Vector2i(540,400);viewport3d.msaa_3d=Viewport.MSAA_2X
 add_child(viewport3d);stretch=true
 viewport3d.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 var camera:=Camera3D.new();viewport3d.add_child(camera)
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.position.z=4.;camera.size=2.3
 camera.environment=Environment.new()
 camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 camera.environment.ambient_light_color=Color("e2ecff");camera.environment.ambient_light_energy=.68
 for i in 2:
  var lamp:=DirectionalLight3D.new();viewport3d.add_child(lamp)
  lamp.rotation_degrees=Vector3(-38,-35 if i==0 else 145,0)
  lamp.light_energy=1.35 if i==0 else 2.
  lamp.light_color=Color("fff0d8") if i==0 else Color("94d2ff")
 turntable=Node3D.new();viewport3d.add_child(turntable)
 var model:=Node3D.new();turntable.add_child(model)
 if row.has("tool"):
  model.add_child(ship.kit.ITEMS[int(row.tool)].model.instantiate())
 elif key in Field.Fish.SPECIES:
  Reef.mount(model,key,Color(Field.Fish.SPECIES[key][5]))
 elif key in Field.Garden.PLANTS:
  Field.Garden.flower_head(model,Field.Garden.PLANTS.find(key),true,oval)
  oval(model,Vector3(0,-.122,0),Vector3(.022,.266,.022),Color("5caa73"))
  for i in [-1,1]:
   oval(model,Vector3(.06*i,-.14,0),Vector3(.17,.04,.076),Color("79d48c")).rotation.z=i*.5
 elif key in Field.Mine.ORES:
  var metal:=Field.Mine.ORES.find(key)
  var slab:=MeshInstance3D.new();model.add_child(slab)
  slab.mesh=Field.Mine.specimen_mesh([Color("944e38"),Color("3f5061")][metal])
  var material:=StandardMaterial3D.new();material.vertex_color_use_as_albedo=true;material.cull_mode=BaseMaterial3D.CULL_DISABLED
  slab.material_override=material
  for p in Field.Mine.SEAM:oval(model,Vector3(p.x,p.y,.32),Vector3(.16,.12,.08),[Color("fac080"),Color("adc2db")][metal])
 else:
  var spec:Dictionary
  if key in kinds.KINDS:spec=kinds.specimen(key,"seeds")
  else:
   var rig:String=kinds.LABELS.find_key(key)
   for biome in Fauna.RANGES:
    if rig in Fauna.RANGES[biome]:
     for candidate in Fauna.species(biome,"seeds"):
      if candidate.key==key:spec=candidate;break
     break
  if spec.is_empty():clear();return false
  var rig:String=spec.rig
  actor=Animal.new();model.add_child(actor)
  actor.configure(Gene.create(spec,"field-guide",0),load("res://addons/avatar/fauna/models/"+rig+".scn") if rig in Animal.BODIES else null)
  actor.ground.hide();actor.animate(.1,0.)
 var bounds:=AABB()
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if not mesh.mesh or not mesh.visible:continue
  var region:AABB=mesh.global_transform*mesh.get_aabb()
  bounds=bounds.merge(region) if bounds.size!=Vector3.ZERO else region
 if bounds.size==Vector3.ZERO:clear();return false
 model.position=-bounds.get_center()
 var span:=maxf(bounds.size.y,maxf(bounds.size.x,bounds.size.z)*.81)
 turntable.scale=Vector3.ONE*1.74/maxf(.001,span)
 turntable.rotation=Vector3(.26,-.45 if key in Field.Mine.ORES else .88,0)
 show();set_process(true);return true

func oval(parent:Node3D,at:Vector3,dimensions:Vector3,tint:Color)->MeshInstance3D:
 var piece:=MeshInstance3D.new()
 var mesh:=SphereMesh.new();mesh.radial_segments=16;mesh.rings=8
 mesh.height=1.;mesh.radius=.5
 var paint:=StandardMaterial3D.new();paint.albedo_color=tint
 piece.mesh=mesh;piece.material_override=paint
 parent.add_child(piece);piece.position=at;piece.scale=dimensions
 return piece

func _gui_input(e:InputEvent):
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:held=e.pressed
 if e is InputEventMouseMotion and held:turntable.rotation.y+=e.relative.x*.014
 if e is InputEventScreenDrag:turntable.rotation.y+=e.relative.x*.014

func _process(dt:float):
 if not is_visible_in_tree() or not turntable:return
 clock+=dt
 if clock<1./30.:return
 if not held:turntable.rotation.y+=clock*spin*2.6
 if actor:actor.animate(clock,0.)
 clock=0.
