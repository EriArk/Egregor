# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local beams follow the interior layer, service shutter and pilot dimmer.
## One shared volume mesh. Dust drifts in the vertex stage without a CPU tick.
var volume:=BoxMesh.new()
var upper:=Node3D.new()
var lower:=Node3D.new()
var dust:Array[MultiMeshInstance3D]=[]
var video
var amount:=0.
var finishes:Array[ShaderMaterial]=[]
var windows:Array[ShaderMaterial]=[]
var ports:ShaderMaterial
var tank:ShaderMaterial
var aquarium:SpotLight3D
var tank_gain:=-1.
var deck:ShaderMaterial
var plate:ShaderMaterial
var diffusers:Array[StandardMaterial3D]
var lights:Array[Light3D]=[]
var beams:Array[Array]=[]
var lower_cones:Array[MeshInstance3D]=[]
var previous:=Vector4(-1.,-1.,-1.,-1.)
var sun:DirectionalLight3D
const BASE_WINDOW:=Color("86d8ec")
const LAMP_ENERGY:=Vector4(ShipInterior.WINDOW_KEY,ShipInterior.RING_KEY,ShipInterior.WORK_KEY,ShipInterior.WORK_KEY)

func build(service:Node3D,art,flight) -> void:
 video=get_node_or_null("/root/GameDisplay")
 volume.size=Vector3.ONE*2.
 diffusers=art.diffusers
 sun=art.sun
 lights=[art.return_light,art.ring_lamp,art.work_lamps[0],art.work_lamps[1]]
 beams=[[],[],[],[]]
 deck=art.deck_finish;plate=art.service_finish
 ports=art.ports;tank=art.tank_glass;aquarium=art.tank_light
 finishes=[deck,plate,flight.coast.water,ports,tank]
 finishes.append_array(art.finishes.stocks)
 windows.assign([art.wayfarer.paint,art.wayfarer.pane])
 finishes.append_array(windows)
 for pane in [ports,tank]:pane.set_shader_parameter("grain",art.finishes.MASKS)
 for climate in flight.climates.values():finishes.append(climate.ground)
 add_child(upper);service.add_child(lower)
 # Two raked shafts from the panoramic panes and a soft pool under the ring.
 for side in [-1.,1.]:
  var axis:=Vector3(-side*1.52,-1.42,1.74)
  var direction:=Basis.looking_at(axis.normalized(),Vector3.UP)*Basis(Vector3.RIGHT,PI*.5)
  shaft(0,upper,Vector3(2.20*side,1.32,-3.26),direction,Vector3(.99,1.63,.56),Vector3(.12,.24,.33),.44)
 shaft(1,upper,Vector3(0,2.34,art.HULL_CENTER.y),Basis.IDENTITY,Vector3(1.65,.61,1.65),Vector3(.20,.12,.052))
 for index in 2:
  var z:float=[-3.3,3.5][index]
  var tone:=Vector3(.08,.33,.39) if z<0 else Vector3(.27,.14,.062)
  var emitter:=lights[2+index].global_position+Vector3.UP*.13
  shaft(2+index,lower,emitter-Vector3.UP*.63,Basis.IDENTITY,Vector3(1.69,1.03,.86),tone)
  shaft(2+index,lower,emitter-Vector3.UP*.075,Basis.IDENTITY,Vector3(1.42,.19,.42),tone*1.24)
 motes(upper,Vector3(0,1.49,-2.50),Vector3(3.25,.85,1.6),false)
 motes(lower,Vector3(0,art.LOWER_Y+1.57,.55),Vector3(1.28,.70,.83),true)
 if video:video.changed.connect(refresh)
 refresh()

func shaft(id:int,parent:Node3D,center:Vector3,axes:Basis,radii:Vector3,tone:Vector3,baffles:=0.) -> void:
 var part:=MeshInstance3D.new()
 var surface:=ShaderMaterial.new()
 surface.shader=preload("res://shaders/fixture_air.gdshader")
 surface.set_shader_parameter("radiance",tone)
 surface.set_shader_parameter("baffles",baffles)
 beams[id].append(surface)
 part.mesh=volume;part.material_override=surface
 part.transform=Transform3D(axes*Basis.from_scale(radii),center)
 part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(part)
 if id>=2 and beams[id].size()==1:lower_cones.append(part)

func set_hauler(heavy:bool) -> void:
 # The upper face of the lower volume must stay below the parquet even
 # during lift travel, when both decks are resident. Keep the hauler rig.
 for i in lower_cones.size():
  var lamp:=lower_cones[i]
  lamp.scale=Vector3(1.69,1.03,.86) if heavy else Vector3(1.18,.766,.76)
  var tone:=Vector3(.08,.33,.39) if i==0 else Vector3(.27,.14,.062)
  lamp.material_override.set_shader_parameter("radiance",tone*(1. if heavy else .63))

func motes(parent:Node3D,center:Vector3,spread:Vector3,service:bool) -> void:
 var patch:=MultiMeshInstance3D.new()
 var swarm:=MultiMesh.new()
 var quad:=QuadMesh.new()
 var fleck:=ShaderMaterial.new()
 fleck.shader=preload("res://shaders/fixture_motes.gdshader")
 quad.material=fleck
 swarm.transform_format=MultiMesh.TRANSFORM_3D;swarm.use_colors=true;swarm.use_custom_data=true
 swarm.mesh=quad;swarm.instance_count=88
 var rng:=RandomNumberGenerator.new();rng.seed=2086
 for i in swarm.instance_count:
  var pos:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.))*spread
  if service:pos.z+=-3.3 if i%2 else 3.5
  swarm.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
  swarm.set_instance_color(i,Color(.39,.82,1.) if pos.z<0 else Color(1.,.72,.40))
  swarm.set_instance_custom_data(i,Color(rng.randf_range(.27,.72),rng.randf()*TAU,rng.randf_range(.006,.017),0.))
 patch.position=center;patch.multimesh=swarm;patch.extra_cull_margin=.26
 patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(patch);dust.append(patch)

func pilot_dim(value:float) -> void:
 amount=value
 upper.visible=amount<.99 and (not video or video.values.Lighting!="Basic")
 previous.x=-1.;previous.y=-1.
 sync_lamps()

# Use the emitter state for both the scattering volume and its highlight.
# Cabins face local -Z. A sun behind the hull leaves only the cool return.
func sync_lamps() -> void:
 var forward:=smoothstep(.0,.83,-sun.global_basis.z.z)*clampf(sun.light_energy,0.,1.) if sun.visible else 0.
 var window:=lights[0]
 var colour:=BASE_WINDOW.lerp(sun.light_color,.81*forward)
 if not window.light_color.is_equal_approx(colour):window.light_color=colour
 var gain:=Vector4.ZERO
 for i in lights.size():
  var lamp:=lights[i]
  if lamp.is_visible_in_tree():gain[i]=lamp.light_energy/LAMP_ENERGY[i]
 gain.x*=(.70+forward*.98)*(1.-amount)
 gain.y*=1.-amount
 var active:=aquarium.light_energy/1.55 if aquarium.is_visible_in_tree() else 0.
 if not is_equal_approx(active,tank_gain):
  tank_gain=active
  tank.set_shader_parameter("lamp_gain",tank_gain)
  deck.set_shader_parameter("tank_gain",tank_gain)
  windows[0].set_shader_parameter("tank_gain",tank_gain)
 if gain.is_equal_approx(previous):return
 ports.set_shader_parameter("lamp_gain",gain.y)
 for i in lights.size():
  if is_equal_approx(gain[i],previous[i]):continue
  if i>=2:
   var panel:=diffusers[i-2]
   panel.emission_energy_multiplier=1.3*gain[i]
   panel.albedo_color=Color("394749").lerp(lights[i].light_color,minf(1.,gain[i]))
  for surface:ShaderMaterial in beams[i]:surface.set_shader_parameter("gain",gain[i])
 for coating in windows:coating.set_shader_parameter("fixture_gain",Vector2(gain.x,gain.y))
 deck.set_shader_parameter("fixture_gain",Vector2(gain.x,gain.y))
 plate.set_shader_parameter("fixture_gain",Vector2(gain.z,gain.w))
 previous=gain

func _process(_dt:float) -> void:
 sync_lamps()

func refresh() -> void:
 var level:String=video.values.Lighting if video else "Standard"
 var extra:=level=="Full"
 lower.visible=level!="Basic"
 pilot_dim(amount)
 for patch in dust:
  var density:String=video.values.Particles if video else "Normal"
  patch.visible=density!="Reduced" and extra
  patch.multimesh.visible_instance_count=88 if density=="Full" else 44
 for finish in finishes:finish.set_shader_parameter("light_detail",{"Basic":0,"Standard":1,"Full":2}[level])
