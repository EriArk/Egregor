# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Standalone exterior for other ships. Only the owner's instance needs split-view layers and physics.
const Flight=preload("res://scripts/egregore_flight.gd")
const CABIN_LAYER:=1 << 17
const OWNER_HULL_LAYER:=1 << 18
const HULL_COLLISION:=16
const Wayfarer=preload("res://scripts/wayfarer_hull.gd")
const BAY_SILL:=Wayfarer.BAY_SILL
const BAY_RUN:=Wayfarer.BAY_RUN
var local_ship:=false
var detailed_ship:=false
var wayfarer:Wayfarer
var emitters:=MultiMeshInstance3D.new()
var hardpoint_travel:=0.0
var hardpoints_out:=false
const EMITTERS = ["GravityForePort", "GravityForeStarboard", "GravityAftPort", "GravityAftStarboard"]
const RINGS_PER_EMITTER := 4
var gravity := MultiMeshInstance3D.new()
var exhaust := preload("res://scripts/drive_plumes.gd").new()
var ring_material := ShaderMaterial.new()
var plume_material:ShaderMaterial:
 get:return exhaust.plume_material
var cycle := 0.0
var hover_amount := -1.0
var drive_power := -1.0

static func configure_camera(camera:Camera3D,aboard:bool) -> void:
 camera.set_cull_mask_value(18,aboard)
 camera.set_cull_mask_value(19,not aboard)

func _ready() -> void:
 var ring := TorusMesh.new()
 ring.inner_radius=0.45;ring.outer_radius=0.55;ring.rings=40;ring.ring_segments=8
 ring_material.shader=preload("res://shaders/gravity_rings.gdshader")
 var pulses:=MultiMesh.new()
 pulses.transform_format=MultiMesh.TRANSFORM_3D;pulses.use_custom_data=true;pulses.mesh=ring
 pulses.instance_count=EMITTERS.size()*RINGS_PER_EMITTER
 for e in EMITTERS.size():
  var port:Node3D=$Hull.find_child(EMITTERS[e],true,false)
  var origin:=to_local(port.global_position)
  for r in RINGS_PER_EMITTER:
   var index:=e*RINGS_PER_EMITTER+r
   pulses.set_instance_transform(index,Transform3D(Basis.IDENTITY,origin))
   pulses.set_instance_custom_data(index,Color((r+e*0.18)/RINGS_PER_EMITTER,0,0,1))
 # Include the shader-displaced rings and plumes in frustum culling.
 pulses.custom_aabb=AABB(Vector3(-5,Flight.GROUND_Y,-5),Vector3(10,4.1,10.4))
 gravity.multimesh=pulses;gravity.material_override=ring_material
 gravity.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(gravity)

 add_child(exhaust);exhaust.mount($Hull)
 set_propulsion(1.0,0.0)
 var pods:=MultiMesh.new();pods.transform_format=MultiMesh.TRANSFORM_3D
 var emitter:=CylinderMesh.new();emitter.top_radius=0.16;emitter.bottom_radius=0.27;emitter.height=2.2
 var brass:=StandardMaterial3D.new();brass.albedo_color=Color("ca9565");brass.metallic=0.64
 emitter.material=brass;pods.mesh=emitter;pods.instance_count=2
 emitters.multimesh=pods;emitters.visible=false;add_child(emitters)
 if local_ship or detailed_ship:
  wayfarer=Wayfarer.new()
  wayfarer.mount($Hull)
  _drive_finish(false)
 if local_ship:_local_hull()
 set_bay(0.,0.)
 set_inner_door(0.)

# Keep the drives and marker transforms shared. Only the active
# Wayfarer gets the thin gravity filaments and feathered exhaust.
func _drive_finish(heavy:bool) -> void:
 if not wayfarer:return
 wayfarer.projectors(emitters,heavy)
 if reply_lamps and reply_lamps.visible:answer_lights(_reply_pulse)
 ring_material.shader=preload("res://shaders/gravity_rings.gdshader") if heavy else preload("res://shaders/wayfarer_hull_lift.gdshader")
 plume_material.shader=preload("res://shaders/drive_exhaust.gdshader") if heavy else preload("res://shaders/wayfarer_hull_drive.gdshader")
 ring_material.set_shader_parameter("travel",lerpf(1.08,-1.49-Flight.GROUND_Y-.06,hover_amount))
 ring_material.set_shader_parameter("cycle",cycle)
 plume_material.set_shader_parameter("power",exhaust.power)

func set_helm_occupied(occupied:bool) -> void:
 if wayfarer and wayfarer.pilot.visible!=occupied:
  wayfarer.pilot.visible=occupied

func set_inner_door(open:float) -> void:
 if wayfarer:wayfarer.set_inner_door(0. if industrial else open)

static func bay_height(z:float,ground_y:float=Flight.GROUND_Y) -> float:
 return Wayfarer.bay_height(z,ground_y)

func set_bay(doors:float,ramp:float,ground_y:float=Flight.GROUND_Y) -> void:
 if wayfarer:
  wayfarer.set_bay(0. if industrial else doors,ramp,ground_y)

var reply_lamps:MeshInstance3D
var glass:StandardMaterial3D
var _stock_lamp:Mesh
var _reply_pulse:=0.

func answer_lights(pulse:float)->void:
 if pulse<=0.:
  if reply_lamps:reply_lamps.hide()
  return
 if not reply_lamps:
  reply_lamps=MeshInstance3D.new()
  reply_lamps.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  reply_lamps.layers=OWNER_HULL_LAYER
  add_child(reply_lamps)
 _reply_pulse=pulse
 reply_lamps.show()
 if wayfarer and not industrial:
  wayfarer.optical_reply(reply_lamps,pulse)
  return
 if not _stock_lamp:
  var glass_shape:=preload("res://addons/avatar/lumi/form.gd").new()
  for s in [-1.,1.]:
   glass_shape.oval(Vector3(3.7*s,.16,-5.22),Vector3(.34,.18,.26),Color.WHITE)
  _stock_lamp=glass_shape.bake()
  glass=StandardMaterial3D.new()
  glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  glass.emission_enabled=true;glass.emission=Color("81fff2")
 if reply_lamps.mesh!=_stock_lamp:
  reply_lamps.mesh=_stock_lamp
  reply_lamps.material_override=glass
  reply_lamps.extra_cull_margin=0.
 glass.emission_energy_multiplier=pulse*5.

func set_propulsion(hover:float,forward_thrust:float,plume_scale:=1.0) -> void:
 var strength:=clampf(hover,0,1)
 if hover_amount!=strength:
  hover_amount=strength
  ring_material.set_shader_parameter("travel",lerpf(1.08,-1.49-Flight.GROUND_Y-0.06,strength))
 drive_power=clampf(forward_thrust,0,1)
 exhaust.set_power(drive_power*plume_scale)

# Older exterior callers supply only a landing fraction.
func set_gear_deployment(amount:float) -> void:
 set_propulsion(amount,maxf(0.0,drive_power))

func _process(delta:float) -> void:
 var travel:=move_toward(hardpoint_travel,1.0 if hardpoints_out else 0.0,delta*1.4)
 if travel!=hardpoint_travel:
  hardpoint_travel=travel;emitters.visible=travel>0
  for i in 2:
   emitters.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3((2*i-1)*3.85,-0.38,-2.75-travel*2.6)))
 cycle=fmod(cycle+delta*0.46,1.0)
 ring_material.set_shader_parameter("cycle",cycle)

var field_rim:OmniLight3D
var hull_key:DirectionalLight3D
const HULL_FILL:=.74

func light_from_field(amount:float,tint:Color,bearing:Vector3) -> void:
 if not field_rim:return
 if amount<=0. and not field_rim.visible:return
 field_rim.visible=amount>0.
 hull_key.light_energy=HULL_FILL*(1.-.42*amount)
 field_rim.light_energy=5.46*amount
 if amount>0.:
  field_rim.light_color=tint
  field_rim.position=Vector3(bearing.x*7.,3.7+bearing.y*2.,bearing.z*6.)

func _local_hull() -> void:
 for mesh:GeometryInstance3D in find_children("*","GeometryInstance3D",true,false):
  mesh.layers=OWNER_HULL_LAYER
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var body:=StaticBody3D.new();dry_body=body;body.collision_layer=HULL_COLLISION;body.collision_mask=0;add_child(body)
 wayfarer.add_shell(body)
 var key:=DirectionalLight3D.new();key.rotation_degrees=Vector3(-38,32,-12)
 key.light_color=Color("fff0d0");key.light_energy=HULL_FILL;key.layers=OWNER_HULL_LAYER;key.light_cull_mask=OWNER_HULL_LAYER;add_child(key)
 hull_key=key
 field_rim=OmniLight3D.new()
 field_rim.layers=OWNER_HULL_LAYER
 field_rim.light_cull_mask=OWNER_HULL_LAYER
 field_rim.omni_range=13.
 field_rim.light_specular=1.35
 field_rim.light_energy=0.
 field_rim.hide()
 add_child(field_rim)

const Bison=preload("bison.gd")
var industrial:=false
var freighter:Node3D
var dry_body:StaticBody3D
var hauler_body:StaticBody3D
var saved_ports:Array[Transform3D]=[]
var saved_loops:Array[Transform3D]=[]

func switch_model(heavy:bool,art) -> void:
 if industrial==heavy:return
 industrial=heavy
 _drive_finish(heavy)
 if heavy:
  set_bay(0.,0.)
  set_inner_door(0.)
 if not freighter:
  freighter=Node3D.new();freighter.name="Bison";add_child(freighter)
  Bison.new().build(freighter,art,local_ship)
  if local_ship:
   for mesh in freighter.find_children("*","GeometryInstance3D",true,false):
    mesh.layers=OWNER_HULL_LAYER;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   hauler_body=StaticBody3D.new();hauler_body.collision_mask=0;add_child(hauler_body)
   # The collar opens below this spine. Stay clear of the lift and EVA hatch.
   _bounds(Vector3(0,-.28,-.12),Vector3(4.5,2.36,11.77))
   _bounds(Vector3(0,1.04,-3.54),Vector3(3.78,1.54,4.17))
   # Same belly envelope, with the lift aperture omitted from collisions.
   _bounds(Vector3(0,-1.91,-1.47),Vector3(2.54,.95,3.62))
   _bounds(Vector3(-.76,-1.91,1.14),Vector3(1.02,.95,1.6))
   _bounds(Vector3(0,-1.91,2.61),Vector3(2.54,.95,1.34))
   for side in [-1,1]:_bounds(Vector3(side*3.93,.02,.18),Vector3(3.61,2.32,10.63))
  for i in 2:saved_ports.append(exhaust.multimesh.get_instance_transform(i))
  for i in EMITTERS.size():saved_loops.append(gravity.multimesh.get_instance_transform(i*RINGS_PER_EMITTER))
 $Hull.visible=not heavy;freighter.visible=heavy
 if local_ship:
  dry_body.collision_layer=0 if heavy else HULL_COLLISION
  hauler_body.collision_layer=HULL_COLLISION if heavy else 0
 for i in 2:
  var nozzle:=saved_ports[i]
  if heavy:nozzle.origin=Vector3((i*2-1)*Bison.POD.x,Bison.POD.y,5.96)
  exhaust.multimesh.set_instance_transform(i,nozzle)
 exhaust.multimesh.custom_aabb=AABB(Vector3(-5,-1,5),Vector3(10,4,9))
 for i in EMITTERS.size():
  var port:=saved_loops[i]
  if heavy:port.origin=Bison.FOOT*Vector3(-1 if i%2==0 else 1,1,-1 if i<2 else 1)
  for j in RINGS_PER_EMITTER:gravity.multimesh.set_instance_transform(i*RINGS_PER_EMITTER+j,port)

func _bounds(at:Vector3,extent:Vector3) -> void:
 var collider:=CollisionShape3D.new()
 var box:=BoxShape3D.new();box.size=extent
 collider.shape=box;collider.position=at
 hauler_body.add_child(collider)
