# SPDX-License-Identifier: GPL-3.0-or-later
extends SubViewport
## Only simulation geometry lives in this world. It never joins the ship's layers.
const Course=preload("academy_flight.gd")
var camera:=Camera3D.new()
var sky_mat:=ShaderMaterial.new()
var fixtures:=Node3D.new()
var contact:Node3D
var glow:StandardMaterial3D
var clock:=0.
const TEAL:=Color("57ebec")
const WARM:=Color("ffce79")
const BODY:=Color("263b51")

func _ready():
 world_3d=World3D.new();gui_disable_input=true;handle_input_locally=false
 render_target_update_mode=UPDATE_ALWAYS
 add_child(camera);camera.fov=62;camera.far=3200.
 var sky:=Sky.new();sky.radiance_size=Sky.RADIANCE_SIZE_32
 sky_mat.shader=preload("res://assets/transit/sky.gdshader")
 sky_mat.set_shader_parameter("eddies",preload("field_noise.gd").texture())
 sky_mat.set_shader_parameter("source_bearing",Vector3(.68,.26,-.81).normalized())
 sky_mat.set_shader_parameter("sector_shift",.7)
 sky.sky_material=sky_mat
 var env:=Environment.new();env.background_mode=Environment.BG_SKY;env.sky=sky
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("95bce0");env.ambient_light_energy=.85
 var world:=WorldEnvironment.new();world.environment=env;add_child(world)
 var sun:=DirectionalLight3D.new();add_child(sun)
 sun.rotation_degrees=Vector3(-35,-24,0);sun.light_energy=2.3
 add_child(fixtures)

func piece(base:Node3D,mesh:Mesh,at:Vector3,tint:Color,lit:=false)->MeshInstance3D:
 var part:=MeshInstance3D.new()
 var mat:=StandardMaterial3D.new();mat.albedo_color=tint
 if lit:
  mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 else:mat.metallic=.42;mat.roughness=.35
 part.mesh=mesh;part.material_override=mat;part.position=at;base.add_child(part)
 return part

func band(base:Node3D,r:float,width:float,tint:Color,z:=0.,lit:=true)->MeshInstance3D:
 var ring:=TorusMesh.new();ring.inner_radius=r-width;ring.outer_radius=r+width
 ring.rings=72;ring.ring_segments=10
 var n:=piece(base,ring,Vector3.BACK*z,tint,lit);n.rotation.x=PI/2.
 return n

func block(base:Node3D,pos:Vector3,extent:Vector3,tint:Color,lit:=false):
 var shape:=BoxMesh.new();shape.size=extent
 return piece(base,shape,pos,tint,lit)

func portal(at:Vector3,r:float,tone:Color):
 var arch:=Node3D.new();fixtures.add_child(arch);arch.position=at
 band(arch,r*1.055,r*.05,BODY,0,false)
 band(arch,r,r*.012,tone);band(arch,r*1.12,r*.009,tone)
 for i in 12:
  var brace:=Node3D.new();arch.add_child(brace);brace.rotation.z=i*TAU/12.
  block(brace,Vector3.UP*r*1.08,Vector3(.11,.153,.14)*r,BODY)
  block(brace,Vector3(0,1.08,.08)*r,Vector3(.065,.068,.018)*r,WARM if i%3==0 else tone,true)

func build(model):
 for child in fixtures.get_children():child.free()
 contact=Node3D.new();fixtures.add_child(contact);glow=null
 match model.drill:
  "rings_sim":
   for i in Course.GATES.size():portal(Course.GATES[i],9.,TEAL if i==0 else WARM)
  "dock_sim":
   portal(model.goal,24.,TEAL);portal(model.goal+Vector3.FORWARD*45,48.,WARM)
   for i in 6:
    var arm:=Node3D.new();contact.add_child(arm);arm.rotation.z=i*PI/3.
    block(arm,Vector3(0,42,-55),Vector3(12,69,18),BODY)
    block(arm,Vector3(0,72,-55),Vector3(25,27,52),Color("7789a2"))
    block(arm,Vector3(0,72,-28),Vector3(22,3,1),TEAL,true)
  "rescue_sim","duel_sim":
   var rescue:bool=model.drill=="rescue_sim"
   var sphere:=SphereMesh.new();sphere.radius=2.5;sphere.height=5.
   piece(contact,sphere,Vector3.ZERO,Color("dee0ca") if rescue else BODY)
   var tone:=WARM if rescue else Color("ff8085")
   glow=band(contact,3.6,.15,tone).material_override
   for side in [-1,1]:
    block(contact,Vector3(side*4,0,0),Vector3(6,1.4,1.2),BODY)
    block(contact,Vector3(side*6,0,.7),Vector3(1,3,.2),tone,true)
   band(contact,1.25,.12,tone,2.21)
  _:portal(model.goal,27.,TEAL)
 # Fixed beacons provide parallax without a screen overlay.
 var dust:=MultiMeshInstance3D.new();fixtures.add_child(dust)
 var mesh:=MultiMesh.new();mesh.transform_format=MultiMesh.TRANSFORM_3D
 var seed_mesh:=SphereMesh.new();seed_mesh.radius=.085;seed_mesh.height=.17;seed_mesh.radial_segments=6;seed_mesh.rings=3
 mesh.mesh=seed_mesh;mesh.instance_count=520
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color("8abfd8");mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 dust.material_override=mat
 var rng:=RandomNumberGenerator.new();rng.seed=177
 for i in mesh.instance_count:
  mesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(-65,65),rng.randf_range(-48,48),rng.randf_range(-1400 if model.drill=="dock_sim" else -285,10))))
 dust.multimesh=mesh
 update_pose(model,0.)

func update_pose(model,dt:float):
 clock+=dt;camera.transform=Transform3D(model.basis,model.at)
 contact.position=model.goal
 if model.drill=="duel_sim":
  contact.rotation.z=.15*sin(clock*1.8);contact.visible=model.target>0
  glow.albedo_color=Color.WHITE if model.hit>0 else Color("ff8085")
 if model.drill=="route_sim":
  sky_mat.set_shader_parameter("sector_shift",.7+model.sector)
 sky_mat.set_shader_parameter("jump_glow",sin(PI*model.transition/2.25) if model.drill=="route_sim" else .018)
 sky_mat.set_shader_parameter("field_time",clock)
