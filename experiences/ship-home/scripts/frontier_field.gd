# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## The ship rests at local zero. Borrow one existing Atlas landmark, even
## its vegetation and triangle soup, while leaving the return anchor intact.
# One real foot strike feeds the surface, plumes and local sound together.
# Positions and normals are in the non-rotating field frame.
signal tread(material:String,at:Vector3,up:Vector3,land:bool,crouch:bool,speed:float,right:bool)

const Hollow=preload("hollows/portal.gd")
const Overlook=preload("frontier_overlook.gd")
const Underfoot=preload("frontier_underfoot.gd")
const Flock=preload("thermals/flock.gd")
const Meadow=preload("irises/meadow.gd")
const Shoals=preload("shoallife/shoals.gd")
const Littoral=preload("littoral/littoral.gd")
const Air=preload("frontier_weather.gd")
const Ecology=preload("frontier_ecology.gd")
const Pad=preload("frontier_pad.gd")
const District=preload("frontier_district.gd")
const Fold=preload("frontier_fold.gd")
const Relic=preload("frontier_relic.gd")
const Ports=preload("anchorages/port.gd")
const Actor=preload("lantern/performer.gd")
const Quay=preload("frontier_quay.gd")
const Landscape=preload("biome_landscape.gd")
const Biome=preload("island_biome.gd")
const LittoralLife=preload("tidelands/shore.gd")
var coast_life:LittoralLife
const EdgeWater=preload("spillways/wake.gd")
const V=preload("lumi_vessels.gd")
const Form=V.Form
const PAD:=Vector3(-30,0,48)
const SKY_LAYER:=1<<15
const FLOOR:=1<<19
const DECK:=Color("324352")
const WHITE:=Color("ece4cf")
const RIM:=Color("bb8058")
const AXIS:=Vector3.UP
const EAST:=Vector3.RIGHT
const NORTH:=Vector3.FORWARD
const QUAY:=Vector3(7.5,0.,0.)
const OFFICE:=QUAY+Quay.CONSOLE
const LIFT:=Vector3(5.85,0,3.85)
var budget:=preload("frontier_budget.gd").new()
var fruit:=preload("fruit_focus.gd").new()
var lens:=Camera3D.new()
var sun:=DirectionalLight3D.new()
var env:Environment
var sky:ShaderMaterial
var climate:Biome
var water:ShaderMaterial
var terrain:MeshInstance3D
var body:=StaticBody3D.new()
var child:Node3D
var borrowed:=[]
var home_transform:Transform3D
var prior_index:int
var obstacles:Node
var hull
var away:=false
var soil:ShaderMaterial
var prior_soil:Material
var overlook:Overlook
var portal:Hollow
var underfoot:Underfoot
var flock:Flock
var littoral:Littoral
var wake:EdgeWater
var shoals:Shoals
var meadow:Meadow
var wildlife:Ecology
var air:Air
var town:District
var quay:Node3D
var shuttle:V
var pad:Pad
var marks:={}
var spawn:=Vector3(7.52,.1,1.95)
var gate:=LIFT
var desk:=OFFICE
var entry:Dictionary
var age:=0.
var light_time:=0.
var shade_materials:Array[ShaderMaterial]=[]
var survey:=true
var agent:Actor
var relic
var restore_visibility:=false
var last_pose:=-1.

static func layer(root:Node)->void:
 for node in root.find_children("*","VisualInstance3D",true,false):
  node.layers=SKY_LAYER
  if node is Light3D:node.light_cull_mask=SKY_LAYER|(1<<17)

func acquire(trip)->void:
 prior_index=trip.selected
 child=trip.model.get_child(prior_index)
 home_transform=child.transform
 trip.model.hide()
 child.reparent(self,false)
 child.transform=Transform3D.IDENTITY
 for node in child.find_children("*","VisualInstance3D",true,false):
  borrowed.append([node,node.layers])
  node.layers=SKY_LAYER
 if child is VisualInstance3D:
  borrowed.append([child,child.layers])
  child.layers=SKY_LAYER

func release(trip)->void:
 if coast_life:coast_life.drop();coast_life=null
 budget.release()
 fruit.release()
 hide()
 if not is_instance_valid(child) or not is_instance_valid(trip.model):return
 if climate:
  Landscape.Fallow.apply(terrain,false)
  reset_sky()
 if obstacles and is_instance_valid(obstacles):
  obstacles.get_parent().remove_child(obstacles);obstacles.queue_free()
 if restore_visibility:child.show()
 for row in borrowed:row[0].layers=row[1]
 borrowed.clear()
 child.reparent(trip.model,false);child.transform=home_transform
 trip.model.move_child(child,prior_index)
 trip.model.show()

func clear_ground_light()->void:
 if not soil:return
 if is_instance_valid(terrain) and terrain.material_override==soil:
  terrain.material_override=prior_soil
 if is_instance_valid(terrain) and terrain.has_meta(&"biome_scrub"):
  terrain.get_meta(&"biome_scrub").set_shader_parameter("downdraft",Vector3.ZERO)
 shade_materials.erase(soil)
 soil=null;prior_soil=null

func reset_sky()->void:
 clear_ground_light()
 for mat in shade_materials:mat.set_shader_parameter("light_filter",Vector3.ONE)
 shade_materials.clear()
 if water:child.get_node("Water").material_override=null

func mount(ship,e:Dictionary)->void:
 entry=e
 name="FieldLanding"
 acquire(ship.flight.expedition)
 body.collision_layer=FLOOR;body.collision_mask=0
 add_child(body)
 env=ship.art.sky_environment.duplicate()
 env.sky_rotation=Vector3.ZERO
 env.sky=ship.art.sky_environment.sky.duplicate()
 sky=env.sky.sky_material.duplicate()
 env.sky.sky_material=sky
 preload("atlas_sky_frame.gd").keep(env.sky)
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
 env.fog_enabled=false
 sun.light_cull_mask=SKY_LAYER|ship.Exterior.CABIN_LAYER;sun.layers=SKY_LAYER
 add_child(sun)
 add_child(lens);lens.cull_mask=SKY_LAYER;lens.environment=env;lens.far=1850.
 if entry.kind=="island":
  child.position=-PAD-AXIS*Landscape.Apron.GAP
  terrain=child.get_node("Terrain")
  # Select two-sided contacts before uploading faces. Toggling after
  # create_trimesh_shape() builds the same acceleration tree twice.
  var floor_shape:=ConcavePolygonShape3D.new()
  floor_shape.backface_collision=true
  floor_shape.set_faces(terrain.mesh.get_faces())
  # A small visual gap keeps the decks free of flicker. Align physics
  # exactly at the lip so walking from the stakes never requires jumping.
  collider(floor_shape,-PAD+terrain.position)
  climate=Biome.new(entry.key,entry.land.form)
  obstacles=Landscape.add_obstacles(terrain,FLOOR)
  shade_materials.append(terrain.mesh.surface_get_material(0))
  for grove in child.find_children("*","MultiMeshInstance3D",false,false):
   var ink:=grove.material_override as ShaderMaterial
   if ink and ink.get_shader_parameter("light_filter")!=null and not shade_materials.has(ink):
    shade_materials.append(ink)
  var lagoon:MeshInstance3D=child.get_node("Water")
  water=lagoon.mesh.surface_get_material(0).duplicate()
  lagoon.material_override=water;shade_materials.append(water)
  sky.set_shader_parameter("local_air",1.)
  sky.set_shader_parameter("over_orchard",false)
  sky.set_shader_parameter("cloud_steps",0 if OS.get_processor_count()<=4 else 4)
  env.fog_mode=Environment.FOG_MODE_DEPTH
  env.fog_enabled=true
  survey=not entry.has("district")
  # A portable switchboard and two stakes leave room to walk round either side.
  marks=Landscape.Verge.stakes(entry.habitat.seed)
  pad=Pad.new()
  pad.dials=ship.flight.expedition.get("arrival")
  add_child(pad)
  pad.build(entry,marks if survey else {},LIFT,ship.exterior.industrial)
  footing(-AXIS*.29,Pad.RADIUS-.01,.58)
  if survey:
   for key:String in marks:footing(marks[key]+AXIS*.58,.34,2.07)
  rebuild(ship.store.frontier,ship.frontier.id,ship.art)
 else:
  env.ambient_light_color=Color("9ba6d7")
  env.ambient_light_energy=.63
  sun.rotation_degrees=Vector3(-39.,29.,-18.)
  sun.light_color=Color("ffd5aa");sun.light_energy=1.15
  survey=false
  if entry.kind=="station":station()
  elif entry.kind in ["relic","tear","knot"]:
   restore_visibility=child.visible;child.hide()
   relic=Relic.new() if entry.kind=="relic" else Fold.new()
   add_child(relic)
   relic.build(entry,FLOOR,ship.store.frontier.studies.get(ship.frontier.id,0))
   spawn=relic.spawn;gate=relic.gate
 hull=ship.ExteriorScene.instantiate()
 hull.detailed_ship=true
 add_child(hull)
 if ship.exterior.industrial:hull.switch_model(true,ship.art)
 layer(hull)
 # The unpiloted representation is separate from the real hull in the cabin.
 var shell:=StaticBody3D.new()
 shell.collision_layer=FLOOR;shell.collision_mask=0
 hull.add_child(shell)
 if not hull.industrial:hull.wayfarer.add_shell(shell)
 else:
  var shape:=BoxShape3D.new();shape.size=Vector3(9.4,5.9,12.)
  var heavy:=CollisionShape3D.new();heavy.shape=shape
  shell.add_child(heavy);heavy.position.y=-.9
 if climate:
  wildlife=Ecology.new();add_child(wildlife);wildlife.build(self,ship)
  air=Air.new();add_child(air);air.build(self,ship)
  overlook=Overlook.new();add_child(overlook);overlook.build(self)
  portal=Hollow.new();add_child(portal);portal.build(self)
  underfoot=Underfoot.new();add_child(underfoot);underfoot.build(self)
  meadow=Meadow.new();add_child(meadow);meadow.mount(self)
  littoral=Littoral.new();add_child(littoral);littoral.build(self)
  flock=Flock.new();add_child(flock);flock.mount(self)
  shoals=Shoals.new();add_child(shoals);shoals.build(self)
  wake=EdgeWater.new();add_child(wake);wake.mount(self)
  coast_life=LittoralLife.new();coast_life.mount(ship,self)
 layer(self)
 if climate:
  budget.mount(child)
  fruit.add(child,false,shade_materials)
 light_time=-1.
 lens.make_current()

func awaken_bank()->void:
 if meadow:meadow.awaken()
 if shoals:shoals.awaken()

func station()->void:
 child.transform=Ports.berth(entry).affine_inverse()
 var space:=Ports.board(self,entry,FLOOR)
 spawn=space.spawn;desk=space.desk;gate=Vector3(7.54,0.,desk.z)
 var g:=Form.new()
 g.hoop(gate+AXIS*.025,EAST*.83,NORTH*.83,.027,V.HONEY,1.4,.22,40)
 for i in [-1,0,1]:
  g.box(gate+AXIS*.025+EAST*.19*i,Vector3(.045,.018,.41-.10*absf(i)),WHITE,.3)
 # The reader stands at the centre of the counter. Keep its sightline
 # clear by giving the officer a recessed work step beside the reader.
 var platform:=Vector3(19.94,.199,desk.z+.68)
 g.box(platform,Vector3(.54,.198,.625),DECK,.32)
 g.box(platform+AXIS*.20,Vector3(.52,.014,.61),RIM,.23)
 var block:=BoxShape3D.new()
 block.size=Vector3(1.08,.413,1.25)
 collider(block,platform)
 mesh(g,"Boarding")
 agent=Actor.new();agent.name="FlightOfficer"
 add_child(agent)
 agent.position=platform+Vector3(-.18,.214,0.);agent.rotation.y=-PI*.5
 var style:=Ports.distant_style(entry)
 agent.dress("desk/"+entry.key,"Casual_Female" if style=="prism" else "Casual_Male","attendant",Ports.PIGMENT[style][1])
 footing(agent.position+AXIS*.73,.31,1.46)

func collider(shape:Shape3D,point:Vector3)->void:
 var col:=CollisionShape3D.new()
 col.shape=shape
 body.add_child(col);col.position=point

func footing(point:Vector3,r:float,h:float)->void:
 var shape:=CylinderShape3D.new()
 shape.radius=r;shape.height=h
 collider(shape,point)

func mesh(g:Form,label:String)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.name=label
 node.layers=SKY_LAYER
 node.mesh=g.bake()
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)
 return node

func rebuild(book,id:int,art)->void:
 var state:int=book.state(id) if survey else 8
 var level:=state>>2
 pad.set_state(state)
 Landscape.Fallow.apply(terrain,survey and level<2 and not town)
 if not is_instance_valid(quay):
  quay=Quay.new()
  add_child(quay);quay.position=QUAY
 quay.build(level,entry.key,entry.habitat.biome,FLOOR)
 layer(quay)
 if level==2 and not town:
  town=District.new();add_child(town)
  town.build(Landscape.Apron.new(true),entry,FLOOR,art,climate)
  # The last bend leads to either the cargo desk or the boarding lift.
  town.boarding=town.waypoints.duplicate()
  town.boarding[0]=gate
  layer(town)
  fruit.add(town,true,shade_materials)
  if book.get(&"yards") and book.yards.running(id):town.show_works(1.)
  light_time=-1.

func cargo()->Vector3:
 if not quay or not quay._porter:return Vector3.INF
 return quay.position+quay._porter.motor.position

# Only a manually landed ship leaves the prepared pad. Keep its occlusion
# and the light at the cage on a field-local material until handback.
func ground_light(site:Dictionary,rise:float,deploy:float)->void:
 if not climate or not terrain:return
 if not soil:
  prior_soil=terrain.material_override
  var paint:=terrain.get_active_material(0) as ShaderMaterial
  if not paint or paint.shader!=preload("res://shaders/biome_strata.gdshader"):return
  soil=paint.duplicate()
  terrain.material_override=soil
  shade_materials.append(soil)
 var xz:Vector3=site.center+PAD-terrain.position
 soil.set_shader_parameter("starboard",Vector2(cos(site.yaw),-sin(site.yaw)))
 var lamp:=.001+smoothstep(.73,1.,deploy)*.999
 var shadow:=1.-smoothstep(.0,18.,maxf(0.,rise))
 soil.set_shader_parameter("parked",Vector4(xz.x,xz.z,shadow,lamp if hull.industrial else -lamp))
 if terrain.has_meta(&"biome_scrub"):
  var envelope:=10.8 if hull.industrial else 9.2
  terrain.get_meta(&"biome_scrub").set_shader_parameter("downdraft",Vector3(xz.x,xz.z,envelope*shadow))

func stir(ship,dt:float,camera:Camera3D,interior=null,feet:=Vector3.INF)->void:
 age+=dt
 if interior:
  if coast_life:coast_life.hush()
  # Never put particles, foliage or the travelling eye under the island.
  # Preserve time of day for the window and resume the street on exit.
  ship.flight.coast.animate(dt)
  var indoors:float=ship.flight.avionics.world.now+ship.flight.avionics.world.fraction
  if light_time<0. or indoors<light_time or indoors-light_time>=Traits.value(Traits.current(ship),"research","adapt_time",.5):
   light_time=indoors
   interior.illuminate(climate.lighting(indoors).day)
  return
 if pad:pad.tick(age,0. if away else clampf(1.-(hull.position.y+ship.flight.GROUND_Y)/28.,0.,1.))
 if wildlife:wildlife.tick(dt,camera)
 if air:air.tick(dt,camera)
 if shuttle:
  shuttle.shine(.6,age)
  shuttle.position.y=1.9+.15*sin(age*1.22)
 if agent and age-last_pose>.05:
  last_pose=age
  var greet:bool=ship.walker.global_position.distance_squared_to(global_position+desk)<18.
  agent.glance(age,.07 if greet else .24,.13*sin(age),.08,.3 if greet else 0.)
  agent.reach_pair(Vector3(19.355,.96+.021*sin(age*2.13),agent.position.z),.18)
 if not climate:return
 var coast=ship.flight.coast
 coast.animate(dt)
 var now:float=ship.flight.avionics.world.now+ship.flight.avionics.world.fraction
 if overlook:overlook.tick(dt,camera,now)
 if portal:portal.tick(dt,camera)
 if underfoot:underfoot.tick(dt,camera)
 if littoral:littoral.tick(coast.clock,camera)
 if wake:wake.tick(dt,camera.global_position)
 fruit.tick(dt,camera.global_position)
 if meadow:meadow.stir(camera.global_position,dt)
 if flock:flock.stir(camera.global_position,dt)
 if shoals:shoals.tick(dt,camera,feet)
 if coast_life:coast_life.tick(dt,camera.global_position,now,feet)
 sky.set_shader_parameter("island_eye",camera.global_position-child.global_position)
 sky.set_shader_parameter("field_time",coast.clock)
 if light_time>now:light_time=0.
 if light_time>0. and now-light_time<.5:return
 light_time=now
 var data:=climate.lighting(now)
 if coast_life:coast_life.day=data.day
 if air:air.illuminate(data,now)
 if town:town.illuminate(data.day,now)
 var height:=Biome.Weather.base_height(entry.land.radius)
 var tint:Vector3=Vector3.ONE.lerp(data.light,.83)
 for material in shade_materials:material.set_shader_parameter("light_filter",tint)
 climate.weather.bind(sky,height)
 climate.weather.drift(sky,coast.clock)
 sky.set_shader_parameter("day_factor",data.day)
 sky.set_shader_parameter("twilight",data.edge)
 sky.set_shader_parameter("vault_light",data.ray)
 sky.set_shader_parameter("mist_tint",data.haze)
 sky.set_shader_parameter("hollow",data.haunted)
 water.set_shader_parameter("haze",data.haze)
 env.ambient_light_color=data.ambient
 var book:=Traits.current(ship)
 env.ambient_light_energy=Traits.ambient(book,data.fill+.32,data.day)
 sun.basis=Basis.looking_at(-data.ray,AXIS)
 sun.light_color=data.sun;sun.light_energy=data.power+.19
 env.fog_light_color=data.haze;env.fog_sky_affect=.1;env.fog_light_energy=.72
 env.fog_density=Traits.haze(book,data.mist*.69,climate.id in ["reed","fen"],climate.weather.dry);env.fog_depth_begin=12.
 env.fog_depth_end=data.reach*1.34

func launch(value:bool)->void:
 if value and not shuttle:
  shuttle=V.new();add_child(shuttle);shuttle.build(2)
  shuttle.scale=Vector3.ONE*.59;shuttle.position=Vector3(-9,2.1,3.)
  shuttle.rotation.y=-.23;layer(shuttle)
 elif not value and shuttle:
  shuttle.hide();shuttle.queue_free();shuttle=null
