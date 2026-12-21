# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared fittings keep their existing transforms, readers and rigid bodies.
## Only visual branches or surfaces marked for one model change with the hull.
const VARIANT := &"wayfarer_variant"
const SAUCER := &"wayfarer"
const HAULER := &"bison"
const WORK_DECK := preload("res://shaders/wayfarer_engine_floor.gdshader")
const ORIGINAL := preload("res://shaders/service_deck.gdshader")
var industrial := false

static func variant(node:Node, root:Node) -> StringName:
 while node != null:
  if node.has_meta(VARIANT):return node.get_meta(VARIANT)
  if node == root:break
  node=node.get_parent()
 return &""

static func mark(node:Node3D, model:StringName) -> void:
 node.set_meta(VARIANT,model)

static func original_visuals(root:Node3D) -> void:
 for part:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if part.visible and not part.get_meta("collision_only",false):mark(part,HAULER)

func select(model:StringName) -> bool:
 return model == (HAULER if industrial else SAUCER)

func apply_to(root:Node) -> void:
 for node:Node3D in root.find_children("*","Node3D",true,false):
  if node.has_meta(VARIANT):node.visible=select(node.get_meta(VARIANT))

func switch(heavy:bool, ship) -> void:
 industrial=heavy
 apply_to(ship.cabin)
 apply_to(ship.studio.exit_lift)
 reveal(upper,ship.salon_meshes.visible)
 reveal(lower,ship.service_meshes.visible)
 # These can be built lazily after the first model selection.
 for craft in [ship.fighter,ship.crew.wing,ship.rover]:apply_to(craft)
 var plate:ShaderMaterial=ship.art.service_finish
 var next:Shader=ORIGINAL if heavy else WORK_DECK
 if plate.shader!=next:
  var shared:Dictionary={}
  for key in ["grain","origin","contacts","fixture_gain","light_detail"]:
   shared[key]=plate.get_shader_parameter(key)
  plate.shader=next
  for key in shared:plate.set_shader_parameter(key,shared[key])
 ship.art.deck_finish.set_shader_parameter("wayfarer",not heavy)
 ship.art.wayfarer.aft_walls.collision_layer=0 if heavy else 1
 if ship.art.shafts:ship.art.shafts.set_hauler(heavy)

# Native LOD meshes do not go through the fixed SurfaceTool batches. Keep
# their original parents (seats, drum, moving sleds) while a deck is retired.
var upper:Array[Node3D]=[]
var lower:Array[Node3D]=[]

func bind(cabin:Node3D) -> void:
 for part:Node3D in cabin.find_children("*","Node3D",true,false):
  if part.get_meta(VARIANT,&"")!=SAUCER:continue
  if part.get_meta(&"wayfarer_lift",false):continue
  if part.global_position.y<-.14:lower.append(part)
  else:upper.append(part)
 apply_to(cabin)

func reveal(parts:Array[Node3D],open:bool) -> void:
 if not industrial:
  for part in parts:part.visible=open
