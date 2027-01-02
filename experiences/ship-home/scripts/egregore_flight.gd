# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Navigation is in sector metres. Keep the furnished, walkable cabin in its local physics frame.
enum Mode { BERTH, DEPARTING, FLYING, LANDING }
const GROUND_Y:=Regions.GROUND_Y
const WALK_LAYER:=8
const DriftSpace=preload("drift_space.gd")
const ISLAND_CENTER:=Regions.ISLAND_OFFSET
const Regions:=preload("res://scripts/egregore_regions.gd")
const LanternExterior=preload("res://scripts/lantern/outer.gd")
var lantern_apron:Node3D
var lantern_near:=false
var BERTHS:Array[Vector3]=[]
var NAMES:Array[String]=[]
var guidance:=preload("res://scripts/flight_assist.gd").new()
var autopilot:=preload("res://scripts/passage_pilot.gd").new()
var remote_helm:=false
var crew_interlock:Callable
var yard_interlock:Callable
var traffic:=preload("res://scripts/regional_traffic.gd").new()
var expedition:=preload("atlas_expedition.gd").new()
var mode:=Mode.BERTH
var berth:=0
var destination:=1
var location:=Vector3.ZERO
# Keep the fraction of a step that cannot be represented at this sector's
# coordinates. Without it gentle lateral thrust can round to zero every tick.
var _step_anchor:=Vector3.INF
var _step_rest:=Vector3.ZERO
var attitude:=Basis.IDENTITY
var velocity:=Vector3.ZERO
var throttle:=0.0
var stick:=Vector2.ZERO
var turn_rate:=Vector3.ZERO
var transition:=0.0
var assisted:=true
var assisted_approach:=false
var landing:=preload("landing_control.gd").new()
var deeds = preload("pilot_deeds/sortie.gd").new()
var from:=Transform3D.IDENTITY
var obstacles_by_berth:Array[Array]=[]
var obstacle_bounds:Array[AABB]=[]
var building_berth:=0
const Shoreline=preload("res://scripts/island_coast.gd")
var coast := Shoreline.new()
var air_zones: Array[Vector4] = []
var cloud_banks:Array[MultiMeshInstance3D]=[]
var cloud_densities: Array[float] = []
const Village:=preload("pier03/village.gd")
const Settlement:=preload("res://scripts/island_settlement.gd")
const Plan:=preload("res://scripts/island_plan.gd")
var settlement_catalog:=Settlement.catalog()
const Harbor=preload("res://scripts/bazaar_harbor.gd")
var harbor:Harbor
var skyport:Node3D
var market
const MARKET_SCRIPT:="res://market/boardwalk/district.gd"
var district_loader:=Thread.new()
const Pier03=preload("pier03/harbour.gd")
const OrchardGarden=preload("pier03/garden/garden.gd")
var orchard_park:=preload("pier03/squares.gd").new()
var orchard_weather:=preload("pier03/weather.gd").new()
const Quay:=preload("res://scripts/district_quay.gd")
var quay_workers:Dictionary={}
const Workroom=preload("res://scripts/port_workroom.gd")
var workrooms:Dictionary[int,Workroom]={}
const Fishery=preload("res://scripts/reedwater_harbor.gd")
var fishery:Fishery
var fishery_berth:=-1
var lodge
var lodge_berth:=-1
var research
var research_berth:=-1
var council
var council_berth:=-1
var atoll
var atoll_berth:=-1
var ranch
var ranch_berth:=-1
var kiln
var kiln_berth:=-1
var terraces
var terrace_berth:=-1
var quay_desks:Dictionary[int,Vector3]={}
var island_depots:Dictionary[int,Vector3]={}
const Grounds=preload("nearshore/grounds.gd")
const Parks=preload("city_gardens/parks.gd")
const CityCover=preload("city_gardens/cover.gd")
var nearshore:Grounds
var fishing_spots:Dictionary[int,Vector3]={}
var chart_islands:Dictionary[int,Array]={}
const Roots=preload("res://scripts/root_formation.gd")
const City=preload("res://scripts/city_formation.gd")
const Hollow=preload("res://scripts/hollow_formation.gd")
const Trail=preload("res://scripts/island_trail.gd")
const Machine=preload("res://scripts/relic_machine.gd")
var machines:Array[Machine]=[]
const Ark=preload("res://scripts/ruin_ark.gd")
var arks:Array[Ark]=[]
const Dig=preload("res://scripts/cluster_fields.gd")
var digs:Array[Dig]=[]
var trails:Dictionary[int,Trail]={}
const Fen=preload("res://scripts/fen_layout.gd")
const Groves=preload("res://scripts/biome_groves.gd")
const Biome=preload("res://scripts/island_biome.gd")
var climates:Dictionary[int,Biome]={}
var air_contact:=-1
var last_height:=0.
var light_tick:=-1
var cloud_sheet:=MeshInstance3D.new()
var cloud_ink:=ShaderMaterial.new()
var air_detail:=-1
var cloud_eye:=Vector3.INF
var space_sun:=Basis.from_euler(Vector3(deg_to_rad(-25.),deg_to_rad(-28.),0.))
var sunlight:=space_sun
var island_ids:Array[int]=[]
var island_depths: Array[float] = []
var cloud_cover := -1.0
var local_air := -1.0
var last_location:=Vector3.INF
var last_attitude:=Basis.IDENTITY
var sky_sector:=-1
var vista:=preload("res://scripts/field_sky.gd").new()
var field_drift:=Node3D.new()
var drift_regions:Array[Node3D]=[]
var passage:=preload("res://scripts/shift_passage.gd").new()
var avionics:=preload("res://scripts/ship_avionics.gd").new()
var sector_nodes:Array[Node3D]=[]
var station_rooms:Dictionary={}
var lab:=preload("res://scripts/biostation.gd").new()
var art:ShipInterior
var shafts:=preload("res://scripts/solar_shafts.gd").new()

# The hub provides the shared Bazaar, mission lab and concourse. Outlying
# sectors keep their atlas and quest anchors while heavy visits can expire.
var residency:=preload("region_residency.gd").new()
const Cover=preload("region_foliage.gd")
class RegionStep:
 var work:Callable
 var dependency:Cover
 var site:int
 func _init(action:Callable,after:Cover,berth:int):
  site=berth
  work=action
  dependency=after

var active_site:=-1
var pending_regions:Dictionary[int,Array]={}
var assembling:=""
var chart_ready:=false
var stream_frame:=-1
var streaming_region:=-1
var stream_on_jump:=false

# Physics can catch up with several ticks before a draw. Leave at least one
# rendered frame between scene jobs, even when a previous batch ran long.
func stream_destination(region:int) -> bool:
 if streaming_region!=region:return true
 var frame:=Engine.get_process_frames()
 if stream_frame==frame:return false
 stream_frame=frame
 residency.approach(self,region,Regions.ORIGINS[region]+avionics.ENTRY_OFFSET)
 var sky_ready:=art.field_streams.prepare(region)
 if pending_regions.has(region):
  if not advance_region(region,false) or not avionics.arrivals.is_empty():return false
 elif not avionics.stage_contact():return false
 if not sky_ready:return false
 streaming_region=-1
 return true

func stage_region(region:int,work:Callable,after:Cover=null,site:=-1) -> void:
 if not pending_regions.has(region):pending_regions[region]=[]
 pending_regions[region].append(RegionStep.new(work,after,site if site>=0 else active_site))

func _process(delta:float) -> void:
 if stream_on_jump and sky_sector>=0:residency.update(self,delta)

func forget_berth(site:int) -> void:
 if site==Regions.Channel.BERTH and nearshore:
  nearshore.unmount()
  nearshore=null
 if site==1:
  orchard_park.places.clear();orchard_weather.village=null;orchard_weather.cedar=null
 station_rooms.erase(site)
 quay_workers.erase(site);workrooms.erase(site)
 quay_desks.erase(site);island_depots.erase(site)
 var contact:int=Regions.BERTH_CONTACT[site]
 if climates.has(contact):
  climates[contact].clear_lights()
  climates[contact].foliage=null
  climates[contact].vapour=null
 if lodge_berth==site:lodge=null;lodge_berth=-1
 if research_berth==site:research=null;research_berth=-1;trails.erase(site)
 if fishery_berth==site:fishery=null;fishery_berth=-1
 if council_berth==site:council=null;council_berth=-1
 if atoll_berth==site:atoll=null;atoll_berth=-1
 if ranch_berth==site:ranch=null;ranch_berth=-1
 if kiln_berth==site:kiln=null;kiln_berth=-1
 if terrace_berth==site:terraces=null;terrace_berth=-1

# A site job can append work of its own. Publish the assembled root only
# once its last dependency has completed. -1 selects sector-wide jobs only.
const ALL_JOBS:=-2
func advance_region(region:int,blocking:=true,only:=ALL_JOBS) -> bool:
 if not pending_regions.has(region):return true
 residency.begin(self,region)
 var jobs:Array=pending_regions[region]
 # Unrelated rooms can advance while an island survey is still running.
 var index:=0
 while index<jobs.size():
  var step:RegionStep=jobs[index]
  if only!=ALL_JOBS and only!=step.site:
   index+=1;continue
  if not step.dependency or step.dependency.collect(blocking):break
  # A single survey feeds groves, banks and meadow in that order. Do
  # not pick up a later phase if the worker finishes during this scan.
  while index<jobs.size() and jobs[index].dependency==step.dependency:index+=1
 if index==jobs.size():
  # The scene budget is still unused. Prepare one ship or creature.
  if blocking:return true
  if streaming_region==region:avionics.stage_contact()
  return false
 var job:RegionStep=jobs.pop_at(index)
 var previous:=active_site
 active_site=job.site
 job.work.call()
 active_site=previous
 if job.site>=0 and not jobs.any(func(step:RegionStep):return step.site==job.site):
  residency.reveal(job.site)
 if jobs.is_empty():pending_regions.erase(region)
 return jobs.is_empty()

func _exit_tree() -> void:
 expedition.stop_build()
 if district_loader.is_started():district_loader.wait_to_finish()
 # Retire worker handles even if the ship is closed in mid-passage.
 for jobs:Array in pending_regions.values():
  for step:RegionStep in jobs:
   if step.dependency:step.dependency.collect(true)

func enter_region(region:int) -> void:
 # Saved berths, crew transfers and ferries can bypass the shift drive.
 while not advance_region(region,true,-1):pass

func ensure_place(site:int) -> void:
 if not residency.recipes.has(site):return
 residency.request(self,site)
 var place:=residency.places[site]
 place.idle=0.
 if place.root.visible:return
 while not advance_region(place.region,true,site):pass

func build(interior:ShipInterior,staged:=false) -> void:
 art=interior
 stream_on_jump=staged
 get_parent().add_child(passage)
 coast.market_district=FileAccess.file_exists(MARKET_SCRIPT)
 # Read the optional district while we chart the other islands. The main
 # thread still mounts it in its original berth, in registration order.
 if staged and coast.market_district and district_loader.start(ResourceLoader.load.bind(MARKET_SCRIPT,"Script"))==OK:
  preload("res://assets/transit/transit.gd").guard_import(district_loader)
 add_child(shafts);shafts.configure(art.sun)
 cloud_sheet.name="CloudOverflight"
 cloud_sheet.mesh=PlaneMesh.new()
 cloud_sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 cloud_ink.shader=preload("res://shaders/cloud_overflight.gdshader")
 cloud_ink.set_shader_parameter("eddies",preload("field_noise.gd").texture())
 cloud_sheet.material_override=cloud_ink
 cloud_sheet.hide()
 add_child(cloud_sheet)
 for label:String in Regions.NAMES:
  var cluster:=Node3D.new();cluster.name=label.replace(" ","");add_child(cluster);sector_nodes.append(cluster)
 preload("beacon_model.gd").install(self)
 for id in Regions.BERTH_CONTACT:
  var item:Dictionary=Regions.CONTACTS[id]
  residency.index_berth(item.sector,BERTHS.size())
  BERTHS.append(Regions.ORIGINS[item.sector]+item.p);NAMES.append(item.name)
 for i in BERTHS.size():
  if staged and art.build_slice_due():await art.yield_build(get_tree())
  if staged:
   var progress:="Charting islands and stations  %d / %d"
   if ProjectSettings.get_setting("application/egregore/desktop",false):progress=preload("res://scripts/game_language.gd").t(progress,"transit")
   assembling=progress%[i+1,BERTHS.size()]
  building_berth=i;obstacles_by_berth.append([]);obstacle_bounds.append(AABB(BERTHS[i],Vector3.ZERO))
  var region:int=Regions.CONTACTS[Regions.BERTH_CONTACT[i]].sector
  var site:=Node3D.new();sector_nodes[region].add_child(site);site.position=BERTHS[i]+Vector3.UP*(GROUND_Y+3.9)
  var id:int=Regions.BERTH_CONTACT[i]
  var spec:Dictionary=Regions.CONTACTS[id]
  if spec.kind!="relic":add_cradle(site,i)
  var deck:=landing_deck(site,i)
  var surface:=deck.position
  if spec.get("style")=="excavation":
   var dig:=Dig.new()
   dig.generate(spec)
   if not dig.navigable():
    push_error("Unreachable strata: "+dig.key)
    continue
   digs.append(dig);trails[i]=dig
   var strata:=preload("res://scripts/strata_mesh.gd").new()
   chart_islands[id]=strata.make(dig,site,WALK_LAYER)
   for box:AABB in dig.hulls:solid(BERTHS[i]+Vector3.UP*GROUND_Y+box.get_center(),box.size)
  elif Regions.Relics.is_ark(spec):
   var ark:=Ark.new()
   ark.generate(spec)
   if not ark.navigable():
    push_error("Unreachable habitat: "+ark.key)
    continue
   arks.append(ark);trails[i]=ark
   var ruins:=preload("res://scripts/ark_masonry.gd").new()
   chart_islands[id]=await ruins.make(ark,site,WALK_LAYER,art if staged else null)
   for box:AABB in ark.hulls:solid(BERTHS[i]+Vector3.UP*GROUND_Y+box.get_center(),box.size)
  elif spec.kind=="relic":
   var machine:=Machine.new()
   machine.generate(spec)
   machines.append(machine);trails[i]=machine
   var builder:=preload("res://scripts/relic_mesh.gd").new()
   chart_islands[id]=builder.construct(machine,site,WALK_LAYER)
   for box:AABB in machine.hulls:solid(BERTHS[i]+Vector3.UP*GROUND_Y+box.get_center(),box.size)
  elif spec.kind=="station":
   if i==0:
    await art.batch_static(site,staged);continue
   var port_kit=preload("res://scripts/anchorages/port.gd")
   if port_kit.supports(i):
    # Retain the existing walk mesh, pad obstacle, datum and clearance cues.
    deck.set_meta("collision_only",true);deck.hide()
    port_kit.mount(site,self,i)
    await art.batch_static(site,staged);continue
   var pad_number:=Label3D.new();pad_number.text="01";pad_number.font_size=72;pad_number.pixel_size=0.016
   pad_number.modulate=Color("f1d49d");pad_number.outline_size=0;pad_number.rotation.x=-PI/2
   pad_number.position=surface+Vector3(0,0.22,-6.3);site.add_child(pad_number)
   if Regions.frontier.rooms.has(i):build_receiver_array(site)
   if i in [lab.SITE,7,8] or Regions.frontier.rooms.has(i) or Regions.nearshore.rooms.has(i):
    await art.batch_static(site,staged);continue
   for side in [-1,1]:
    var p:=Vector3(side*14,-6,2)
    var tower=art.cylinder(site,p,3.4,13,Color("45596a"),2.8)
    walk_surface(tower)
    var bridge=art.box(site,Vector3(side*10.0,-4.05,2),Vector3(7.0,0.30,2.3),Color("637580"))
    walk_surface(bridge)
    for edge in [-1,1]:
     var rail=art.box(site,Vector3(side*10.6,-3.5,2+edge*1.08),Vector3(6.3,0.8,0.09),Color("a87953"))
     walk_surface(rail)
    art.cylinder(site,p+Vector3.UP*5.6,4.1,2.5,Color("a87953"))
    art.cylinder(site,p+Vector3.UP*7.0,3.7,0.5,Color("90dcca"))
    # The tower braces terminate beneath the walking and capture plane.
    art.beam(site,p+Vector3.DOWN*3,surface+Vector3.DOWN*.95,0.85,Color("56536b"))
    solid(site.position+p,Vector3(8,16,8))
  else:
   var contact:int=Regions.BERTH_CONTACT[i]
   var terrain:Array=Regions.ISLANDS[contact]
   # Keep the shared marketplace. The orchard registers its navigation
   # anchors immediately and can free the scenery after a long crossing.
   var defer_site:=staged and contact!=Regions.BAZAAR_CONTACT
   await island(site,ISLAND_CENTER-Vector3.UP*(GROUND_Y+3.9),terrain[0],64,contact,true,defer_site)
   if Regions.frontier.terrain.has(contact):build_survey_marker(site,contact)
   if i==3:build_fishing_pier(site,i)

  if id==Regions.BAZAAR_CONTACT:
   harbor=Harbor.new();site.add_child(harbor);harbor.position=Vector3.DOWN*3.9
   harbor.build(self)
  await art.batch_static(site,staged)
  if id==Regions.BAZAAR_CONTACT:
   await harbor.open()
   if coast.market_district:
    if staged and art.build_slice_due():await art.yield_build(get_tree())
    while district_loader.is_alive():await get_tree().process_frame
    var district:Script=district_loader.wait_to_finish() if district_loader.is_started() else null
    if not district:district=load(MARKET_SCRIPT)
    market=district.new()
    market.mount(self,harbor)
    climates[id].bind_lights(market)
    climates[id].canopies.assign(market.canopies)
    skyport=market.port
 assembling="";chart_ready=true
 # Keep each station in its own render bounds, including its dockside equipment.
 for i in preload("res://scripts/station_rooms.gd").PORTS:
  var sector:int=Regions.CONTACTS[Regions.BERTH_CONTACT[i]].sector
  if sector==0 or i==lab.SITE or not staged:await build_rooms(i,staged)
  else:residency.register_place(i,build_rooms.bind(i,false,true))
 add_child(traffic)
 traffic.bind(self)
 avionics.configure(self)
 add_child(field_drift)
 for region in Regions.NAMES.size():
  var group:=Node3D.new();field_drift.add_child(group);drift_regions.append(group)
  var sites:Array[Vector3]=[]
  for site:int in residency.berths.get(region,[]):sites.append(BERTHS[site])
  if staged and region!=0:residency.register(self,region,build_drift.bind(group,sites,region))
  else:stage_region(region,build_drift.bind(group,sites,region))
  if not staged:enter_region(region)
 if staged and residency.recipes.has(1):
  # Ready for the existing first landing warm-up. Keep preloading work
  # within the boarding screen, including the asynchronous meadow pass.
  residency.request(self,1)
  var orchard:=residency.places[1]
  while not orchard.root.visible:
   advance_region(orchard.region,false,1)
   if not orchard.root.visible:await art.yield_build(get_tree())
 reset(0)

func build_drift(group:Node3D,sites:Array[Vector3],region:int) -> void:
 if residency.live.has(region):group=residency.live[region].current
 preload("res://scripts/field_drift.gd").build(group,sites,region,Regions.TINTS[region])

func build_rooms(i:int,staged:bool,in_passage:=false) -> void:
 var sector:int=Regions.CONTACTS[Regions.BERTH_CONTACT[i]].sector
 var rooms:=preload("res://scripts/station_rooms.gd").new()
 var root:Node3D=residency.places[i].root if in_passage else sector_nodes[sector]
 root.add_child(rooms)
 rooms.position=BERTHS[i]+Vector3.UP*GROUND_Y
 rooms.pressure_hull(self,i)
 # Release the berth index after every phase. Other islands and station
 # interiors may register obstacles between two frames of this build.
 for phase:Callable in [rooms.fit_deck,rooms.fit_hall,rooms.fit_services]:
  if in_passage:stage_region(sector,fit_room.bind(i,phase))
  else:fit_room(i,phase)
 if in_passage:
  stage_region(sector,assemble_rooms.bind(i,rooms,sector))
  return
 if i==lab.SITE:
  rooms.add_child(lab);fit_room(i,lab.build)
 await art.batch_static(rooms,staged)
 open_rooms(i,rooms)

func fit_room(index:int,phase:Callable) -> void:
 var previous:=building_berth
 building_berth=index
 phase.call(self)
 building_berth=previous

func assemble_rooms(index:int,rooms,region:int,batch:ShipInterior.StaticBatch=null) -> void:
 if not batch:batch=ShipInterior.StaticBatch.new(rooms)
 if not art.advance_static(batch,3500):
  stage_region(region,assemble_rooms.bind(index,rooms,region,batch))
  return
 open_rooms(index,rooms)

func open_rooms(index:int,rooms) -> void:
 rooms.mount_doors()
 station_rooms[index]=rooms

func landing_deck(site:Node3D,i:int) -> MeshInstance3D:
 var surface:=Vector3.DOWN*4.1
 var deck=art.cylinder(site,surface,9.0,0.4,Color("535e68"))
 walk_surface(deck)
 if i==0:
  # Keep the same 9 m walk surface, landing transform and obstacle below it.
  deck.set_meta("collision_only",true);deck.hide()
  lantern_apron=Node3D.new();lantern_apron.name="LanternApron"
  site.add_child(lantern_apron);lantern_apron.position=Vector3.DOWN*3.9
  LanternExterior.mount(lantern_apron,self)
  preload("res://scripts/lantern/lead_in.gd").build(lantern_apron)
 elif i==1:
  deck.set_meta("collision_only",true);deck.hide()
  Village.pad(site,surface+Vector3.UP*.20,true)
 elif i==Regions.Channel.BERTH:
  # The original cylinder already supplied the walk mesh. Only dress its face.
  preload("res://scripts/arrival_art/watch_replay_deck.gd").new().fit(deck)
 else:
  for j in 20:
   var a:=TAU*j/20.0;var b:=TAU*(j+0.72)/20.0
   art.beam(site,surface+Vector3(cos(a)*7.7,0.23,sin(a)*7.7),surface+Vector3(cos(b)*7.7,0.23,sin(b)*7.7),0.085,Color("ffca71"),true)
 solid(site.position+Vector3(0,-6.3,0),Vector3(17,4,17))
 return deck

func add_cradle(site:Node3D,i:int) -> void:
 var mooring:Vector3=BERTHS[i]+avionics.Director.MOORING
 var cradle:=mooring-site.position+Vector3.DOWN*2.5
 service_berth(site,cradle)
 solid(site.position+cradle,Vector3(11,0.75,13))

func build_receiver_array(site:Node3D) -> void:
 # The antennas flank the pressure hall. Nothing crosses the landing approach.
 for side in [-1,1]:
  var foot:=Vector3(side*10.5,-3.9,20)
  art.beam(site,foot+Vector3(-2,0,0),foot+Vector3(0,7,0),0.26,Color("50656b"))
  art.beam(site,foot+Vector3(2,0,0),foot+Vector3(0,7,0),0.26,Color("50656b"))
  var dish:=Node3D.new();site.add_child(dish);dish.position=foot+Vector3.UP*7;dish.rotation.z=side*0.45
  art.scope_arc(dish,Vector3.ZERO,3.65,0,TAU,Color("bd956e"),0.16)
  art.scope_arc(dish,Vector3.DOWN*0.75,1.8,0,TAU,Color("78b5bb"),0.10)
  for i in 8:
   var angle:=TAU*i/8
   art.beam(dish,Vector3.DOWN,Vector3(cos(angle)*3.65,0,sin(angle)*3.65),0.075,Color("92a9ad"))
  art.beam(dish,Vector3.DOWN,Vector3.UP*1.35,0.11,Color("99ddcc"),true)
  solid(site.position+foot+Vector3.UP*4,Vector3(7.6,9.5,7.6))

func build_survey_marker(site:Node3D,id:int) -> void:
 # Keep instruments on the flat edge of the landing apron, outside the lift path.
 var base:=Vector3(6.8,-3.90,1)
 art.cylinder(site,base+Vector3.UP*0.19,0.57,0.36,Color("40585b"))
 art.beam(site,base,base+Vector3.UP*1.22,0.075,Color("b58a61"))
 var head:=base+Vector3.UP*0.98
 var marker:Dictionary=Regions.frontier.markers[id]
 match marker.type:
  "gauge":
   for i in 4:art.beam(site,head+Vector3.UP*i*0.12,head+Vector3(0.22,i*0.12,0),0.025,Color("93c9bd"))
  "receiver":
   for side in [-1,1]:
    art.beam(site,head,head+Vector3(side*0.22,0.18,0),0.055,Color("bdd5d2"))
    art.beam(site,head+Vector3(side*0.22,0.18,0),head+Vector3(side*0.22,0.47,0),0.055,Color("bdd5d2"))
  "datum":
   for i in 3:art.cylinder(site,head+Vector3.UP*i*0.09,0.24-i*0.048,0.1,Color("b47255"))
 preload("res://scripts/scan_target.gd").attach(site,marker.key,head)

func build_fishing_pier(site:Node3D, index:int) -> void:
 # Follow the flat path out from the lift (+Z). Find the real beach at its end.
 var terrain:Array=Regions.ISLANDS[Regions.BERTH_CONTACT[index]]
 var beach:=Quay.coast_z(coast,terrain[0],terrain[1])
 var point:=Vector3(0,-3.90,beach+3.6)
 var deck:=art.box(site,Vector3(0,-3.87,beach),Vector3(2.35,0.16,10.4),Color("a98662"))
 walk_surface(deck)
 var ramp:=art.box(site,Vector3(0,-3.944,beach-6.15),Vector3(2.35,0.11,2.2),Color("a98662"))
 ramp.rotation.x=-0.10
 walk_surface(ramp)
 for side in [-1,1]:
  for offset in [-4,0,4]:
   if offset==0 or (offset==4 and side==1):continue # Ferry and wharf crossings
   var pos:=Vector3(side*1.1,-4.37,beach+offset)
   art.cylinder(site,pos,0.09,1.85,Color("4a635d"))
   art.cylinder(site,pos+Vector3.UP*0.96,0.10,0.10,Color("c1e8ca"))
 art.label(site,"FISHING PIER",Vector3(1.5,-2.65,7.2),PI,40,Color("f7dda6"))
 art.beam(site,Vector3(1.5,-3.9,7.2),Vector3(1.5,-2.8,7.2),0.045,Color("885e42"))
 # Reed beds mark orchard shallows; basalt stacks mark the deeper Table Isle inlet.
 var water_level:float=-3.902+coast.SEA_Y
 if index==1:
  for j in 5:
   for k in 7:
    var base:=Vector3(-3.2-j*1.08+0.42*sin(k*3.1),water_level,beach+1.4+j*1.7+0.48*cos(k*4.2))
    var tip:=base+Vector3(0.12*sin(k),0.52+0.27*cos(j+k),0.08)
    art.beam(site,base-Vector3.UP*0.10,tip,0.016,Color("729975"))
    art.beam(site,tip,tip+Vector3.UP*0.13,0.026,Color("91693d"))
 else:
  for j in 8:
   var h:=0.52+0.22*(j%4)
   var rock:=art.cylinder(site,Vector3(4.9+1.23*(j%3),water_level,beach+6+j*0.80),0.72,h,Color("526d79"),0.49)
   rock.rotation.z=0.14*sin(j)
   art.cylinder(site,rock.position+Vector3.UP*(h*0.49),0.49,0.08,Color("96a6a0"),0.46).rotation.z=rock.rotation.z
 preload("res://scripts/scan_target.gd").attach(site,"orchard-pier" if index==1 else "table-pier",point+Vector3(1.1,0.55,0.4))
 fishing_spots[index]=site.position+point

func solid(center:Vector3,size_m:Vector3) -> void:
 # Conservative hull clearance, including the service deck beneath the ship.
 var box:=AABB(center-size_m*0.5,size_m).grow(3.1)
 obstacles_by_berth[building_berth].append(box)
 obstacle_bounds[building_berth]=obstacle_bounds[building_berth].merge(box)

func hits_structure(start:Vector3,end:Vector3,carrier:=true) -> bool:
 if carrier:
  if avionics.world.siskin.stranded():
   var stop:Vector3=avionics.world.Cutter.HOLD
   var shell:=preload("siskin/courier.gd").SHELL.grow(7.)
   if shell.intersects_segment(start-stop,end-stop)!=null and not shell.has_point(start-stop):return true
  for row in Regions.fields:
   var offset:Vector3=Regions.ORIGINS[row.sector]
   if DriftSpace.obstructed(row,start-offset,end-offset):return true
 for i in obstacle_bounds.size():
  if not obstacle_bounds[i].has_point(start) and obstacle_bounds[i].intersects_segment(start,end)==null:continue
  for box:AABB in obstacles_by_berth[i]:
   if box.has_point(end) or box.intersects_segment(start,end)!=null:return true
 return false

# The autonomous freight cradle is usually seen from underneath on final.
# Keep its navigation footprint and landing plane identical at every port.
func service_berth(site:Node3D,at:Vector3) -> void:
 var steel:=Color("56686b")
 var strip:=Color("94efe5")
 art.box(site,at,Vector3(11,.75,13),steel)
 var number:=Label3D.new()
 number.text="02";number.font_size=96;number.pixel_size=.022
 number.outline_size=1;number.modulate=Color("f1d49d")
 number.rotation.x=-PI*.5;number.position=at+Vector3(0,.42,4.93)
 site.add_child(number)
 for side in [-1,1]:
  art.beam(site,at+Vector3(side*5.2,.5,-5.9),at+Vector3(side*5.2,.5,5.9),.12,Color("d5b67a"),true)
  art.box(site,at+Vector3(side*4.6,-.48,0),Vector3(1.65,.57,12.9),art.NIGHT)
  for end in [-1,1]:
   var hub:=at+Vector3(side*4.25,-.82,end*4.85)
   art.cylinder(site,hub,1.03,.56,steel,1.24)
   art.cylinder(site,hub+Vector3.DOWN*.32,.89,.09,strip).material_override=art.material(strip,true)
   art.cylinder(site,hub+Vector3.DOWN*.39,.56,.12,art.NIGHT)
   art.box(site,at+Vector3(side*3.4,-.02,end*6.5),Vector3(2.6,.19,.05),strip,false,true)
 art.cylinder(site,at+Vector3.DOWN*.6,2.53,.46,art.NIGHT,3.3)
 art.cylinder(site,at+Vector3.DOWN*.90,2.3,.14,strip).material_override=art.material(strip,true)
 art.cylinder(site,at+Vector3.DOWN*1.02,1.84,.14,steel)

func walk_surface(mesh:MeshInstance3D) -> void:
 mesh.create_trimesh_collision()
 var body:=mesh.get_child(mesh.get_child_count()-1) as StaticBody3D
 body.collision_layer=WALK_LAYER;body.collision_mask=0

func island(parent:Node3D,center:Vector3,radius:float,depth:float,contact:int,walkable:=false,defer_site:=false) -> void:
 var sector_center := center if parent==self else parent.position+center
 var terrain:Array=Regions.ISLANDS[contact]
 var seed_angle:float=terrain[1]
 var form:String=terrain[2]
 island_ids.append(contact)
 var key:String=ShipLayoutStore.BERTH_KEYS[Regions.CONTACTS[contact].site]
 var frontier:bool=Regions.frontier.terrain.has(contact)
 var hollow:Hollow
 if walkable and Hollow.enabled(key,form,frontier):
  hollow=Hollow.new()
  hollow.build(key,form)
 var cut:=hollow.cut if hollow else Rect2()
 var crown := coast.build(parent,center,radius,depth,seed_angle,form,cut)
 chart_islands[contact]=[crown.mesh,crown.get_node("../Water").mesh,crown.get_node("../Waterfalls").mesh]
 var climate:=Biome.new(key,form)
 climates[contact]=climate
 climate.bind(crown.mesh,null)
 if key=="orchard":orchard_weather.install(self,crown,climate)
 preload("scenery_lod.gd").terrain(crown,radius)
 # The atlas needs the actual coast, relief and landmark meshes from the start.
 # Keep their identity stable even when the atlas is opened before a jump.
 if contact==Regions.Channel.HOME and walkable:
  trails[Regions.Channel.BERTH]=Grounds.Plan.new()
 elif hollow:
  trails[Regions.CONTACTS[contact].site]=hollow
  preload("res://scripts/hollow_cavern.gd").new().build(crown.get_parent(),hollow,WALK_LAYER)
 elif walkable and City.enabled(key,form,frontier):
  var city:=City.new()
  city.build(key,coast,terrain)
  if city.valid():
   trails[Regions.CONTACTS[contact].site]=city
   var register:=func(p:Vector3,extent:Vector3):solid(sector_center+p,extent)
   var model:=preload("res://scripts/city_shard.gd").new().build(crown.get_parent(),city,climate,register,WALK_LAYER)
   chart_islands[contact].append(model)
  else:push_error("No connected street layout for "+key)
 elif walkable and Roots.enabled(key,form,frontier):
  var chain:=Roots.new()
  chain.build(key,coast,terrain)
  trails[Regions.CONTACTS[contact].site]=chain
  var register:=func(p:Vector3,extent:Vector3):solid(sector_center+p,extent)
  var groves:=preload("res://scripts/root_groves.gd").new()
  var model:=await groves.build(crown.get_parent(),chain,climate,register,WALK_LAYER,art if stream_on_jump else null)
  chart_islands[contact].append(model)
 if stream_on_jump and art.build_slice_due():await art.yield_build(get_tree())
 air_zones.append(Vector4(sector_center.x,sector_center.y,sector_center.z,radius))
 island_depths.append(depth)
 cloud_densities.append(-1.0)
 cloud_banks.append(coast.cloud_boundary(parent,center,shell_radius(radius),seed_angle))
 if walkable:
  walk_surface(crown)
  crown.get_child(crown.get_child_count()-1).add_to_group(&"island_ground")
 if walkable and contact==1:
  var pad:=BERTHS[1]+coast.MEADOW_PAD+Vector3.UP*GROUND_Y-parent.position
  Village.pad(parent,pad,false)
 var region:int=Regions.CONTACTS[contact].sector
 if defer_site:
  if key=="orchard":
   fishing_spots[building_berth]=sector_center+Pier03.Plan.LOCAL*Pier03.Plan.FISH
  elif key=="reedwater-delta":
   # Training and navigation can target this pier from any sector.
   var run:=Quay.offshore(coast,radius,seed_angle,avionics.Director.districts[contact].id)
   fishing_spots[building_berth]=sector_center+quay_position(radius,seed_angle,run)+Vector3(0,0,4.39)
  residency.register_place(building_berth,visit_island.bind(building_berth,crown,sector_center,contact,key,cut,region))
 else:
  var shore:=crown.get_parent() as Node3D
  var layout:=populate_island(building_berth,shore,sector_center,contact,key,walkable)
  finish_island(layout,building_berth,shore,crown,contact,walkable,cut,region)

func visit_island(index:int,crown:MeshInstance3D,sector_center:Vector3,contact:int,key:String,cut:Rect2,region:int) -> void:
 # Replicate the two coordinate frames without placing temporary meshes or
 # collisions under the permanent map. The shore origin seeds all generators.
 var site:=residency.places[index].root
 var shore:=Node3D.new();site.add_child(shore)
 shore.position=crown.get_parent().position
 site.position=crown.get_parent().get_parent().position
 var layout:=populate_island(index,shore,sector_center,contact,key,true)
 stage_region(region,finish_island.bind(layout,index,shore,crown,contact,true,cut,region))
 stage_region(region,art.batch_static.bind(site))

func quay_position(radius:float,seed_angle:float,run:float) -> Vector3:
 return Vector3(-30,.112,48.+Quay.coast_z(coast,radius,seed_angle)+run)

static func port_plots(square:bool,skyport:bool)->Array:
 var lots:=[Rect2(-52,27,30,30),Rect2(-36,57,18,18),Rect2(-22,51,9,10)]
 if square:lots.append_array(Shoreline.MARKET_PLOTS)
 elif skyport:lots.append_array([Rect2(7,57,12,6),Rect2(17,37,20,46),Rect2(35,44,30,32)])
 return lots

func populate_island(index:int,shore:Node3D,sector_center:Vector3,contact:int,key:String,walkable:bool) -> Dictionary:
 var previous:=building_berth
 building_berth=index
 var terrain:Array=Regions.ISLANDS[contact]
 var radius:float=terrain[0];var seed_angle:float=terrain[1]
 var climate:=climates[contact]
 var works:Array[Callable]=[]
 var layout:Dictionary=settlement_catalog.get(key,{}) if walkable else {}
 var public_square:=walkable and contact==Regions.BAZAAR_CONTACT and coast.market_district
 if public_square:layout={}
 if walkable and contact==Regions.Channel.HOME:
  layout=layout.duplicate()
  nearshore=Grounds.new()
  works=nearshore.assembly(shore,art,WALK_LAYER,trails[index],layout)
  # Crew, shipwright, cargo and tram occupy different places. The book,
  # occupancy masks and flight envelopes all refer to this same port.
  island_depots[index]=sector_center+Grounds.Site.at("quay")+Vector3(-2.86,0,1.8)
  quay_desks[index]=sector_center+Grounds.Site.at("quay")+Vector3(1.48,0,-.5)
  works.append(register_site.bind(index,sector_center,nearshore.hulls,layout))
  schedule_island(index,Regions.Channel.SECTOR,works)
 elif not layout.is_empty():
  var district:Dictionary=avionics.Director.districts[contact]
  const Atelier=preload("res://scripts/village/atelier.gd")
  var settlement:Settlement
  if key=="orchard":settlement=Village.new()
  elif Atelier.supports(key,layout,district):settlement=Atelier.new(Atelier.STYLES[key],climate,avionics,contact)
  else:settlement=Settlement.new()
  var anchor:=settlement.build(shore,layout,art,WALK_LAYER,district)
  if key=="orchard":
   orchard_weather.village=settlement.ink
   layout=layout.duplicate()
   Pier03.build(self,shore,sector_center,layout,district)
   orchard_park.install(self,shore,sector_center)
   preload("pier03/stones/rocks.gd").install(self,shore,sector_center,layout)
  elif contact!=Regions.BAZAAR_CONTACT:
   var wharf:=Quay.new()
   wharf.linked_boardwalk=key=="reedwater-delta"
   wharf.flowerbed_at_entry=key!="cinder-garden" and index in preload("botanical_garden.gd").SITES
   var legacy:=building_berth==3
   var run:=0. if legacy else Quay.offshore(coast,radius,seed_angle,district.id)
   var quay_pos:=quay_position(radius,seed_angle,run)
   var desk:=wharf.build(shore,quay_pos,art,WALK_LAYER,district,legacy,run)
   quay_desks[building_berth]=sector_center+desk
   var worker:=preload("res://scripts/shift_worker.gd").new()
   var clothes:=["OldClassy_Male","Casual_Female","Kimono_Female"]
   worker.place(wharf.parent,Quay.BACK_ROW+Quay.CLERK,.81,clothes[building_berth%3],Color(district.color),float(building_berth),
    "quay/"+key,"attendant")
   quay_workers[building_berth]=worker
   solid(sector_center+quay_pos+Vector3(4.78,1.48,1.65),Vector3(5.65,3.18,6.41))
   layout=layout.duplicate()
   layout["waterfront"]=[Rect2(-32.4,57.,4.8,quay_pos.z-50.),Rect2(-29.,quay_pos.z-1.9,10.7,7.3)]
   if avionics.world.company.office(avionics.world,contact):
    var room:=Workroom.new()
    room.install(wharf.parent,art,WALK_LAYER,contact,district)
    workrooms[building_berth]=room
    solid(sector_center+quay_pos+Workroom.OFFSET+Vector3(0,1.51,.2),Vector3(6.4,3.58,4.52))
    layout.waterfront.append(Rect2(-29.,quay_pos.z-5.22,14.6,6.44))
   if key=="crown-isle":
    lodge_berth=building_berth
    lodge=preload("res://scripts/crown_lodge.gd").new()
    layout.waterfront.append(lodge.Plan.CLEARING)
    lodge.climate=climate
    lodge.construct(shore,art,WALK_LAYER)
    for hull:AABB in lodge.bounds:solid(sector_center+hull.get_center(),hull.size)
   if key=="table":
    research_berth=building_berth
    research=preload("res://scripts/table_research.gd").new()
    layout.waterfront.append(research.Plan.AREA)
    research.climate=climate
    research.construct(shore,art,WALK_LAYER)
    for hull:AABB in research.bounds:solid(sector_center+hull.get_center(),hull.size)
    trails[building_berth]=research.trail
   if key=="meridian-rift":
    council_berth=building_berth
    council=preload("res://scripts/meridian_council.gd").new()
    layout.waterfront.append(council.Plan.AREA)
    council.climate=climate
    council.construct(shore,art,WALK_LAYER)
    for hull:AABB in council.bounds:solid(sector_center+hull.get_center(),hull.size)
   if key=="glass-atoll":
    atoll_berth=building_berth
    atoll=preload("res://scripts/glass_atoll.gd").new()
    layout.waterfront.append(atoll.Plan.AREA)
    atoll.construct(shore,art,WALK_LAYER)
    for hull:AABB in atoll.bounds:solid(sector_center+hull.get_center(),hull.size)
   if key=="ember-isle":
    ranch_berth=building_berth
    ranch=preload("res://scripts/ember_ranch.gd").new()
    layout.waterfront.append(ranch.Plan.AREA)
    works=ranch.assembly(shore,art,WALK_LAYER)
    works.append(register_site.bind(index,sector_center,ranch.bounds,layout))
   if key=="kiln-caldera":
    kiln_berth=building_berth
    kiln=preload("res://scripts/kiln_works.gd").new()
    layout.waterfront.append(kiln.Plan.PARCEL)
    works=kiln.assembly(shore,art,WALK_LAYER)
    works.append(register_site.bind(index,sector_center,kiln.bounds,layout))
   if key=="cinder-garden":
    terrace_berth=building_berth
    terraces=preload("res://scripts/cinder_garden.gd").new()
    layout.waterfront.append(terraces.PARCEL)
    works=terraces.assembly(shore,art,WALK_LAYER)
    works.append(register_site.bind(index,sector_center,terraces.bounds,layout))
   if key=="reedwater-delta":
    fishery=Fishery.new()
    fishery_berth=building_berth
    layout.waterfront.append_array([Rect2(-38.,62.,18.,19.),Rect2(-43.,80.,25.,26.)])
    fishery.construct(shore,art,WALK_LAYER,quay_pos.z,run)
    for hull:AABB in fishery.bounds:solid(sector_center+hull.get_center(),hull.size)
    fishing_spots[building_berth]=sector_center+quay_pos+Vector3(0,0,4.39)
  if anchor.is_finite():island_depots[building_berth]=sector_center+anchor
  if works.is_empty():
   register_site(index,sector_center,[],layout)
  else:schedule_island(index,Regions.CONTACTS[contact].sector,works)
 if walkable and contact==Regions.BAZAAR_CONTACT:
  layout=layout.duplicate()
  layout["waterfront"]=port_plots(public_square,false)
 building_berth=previous
 return layout

func schedule_island(index:int,region:int,works:Array[Callable]) -> void:
 if active_site==index:
  # These phases must precede this berth's trees, collision and batching.
  for j in range(works.size()-1,-1,-1):
   pending_regions[region].push_front(RegionStep.new(works[j],null,index))
 else:
  for phase in works:phase.call()

func register_site(index:int,center:Vector3,hulls:Array,layout:Dictionary) -> void:
 var previous:=building_berth
 building_berth=index
 for hull:AABB in hulls:solid(center+hull.get_center(),hull.size)
 for lot:Dictionary in layout.plots:
  var c:=absf(cos(lot.yaw));var s:=absf(sin(lot.yaw))
  solid(center+Plan.point(lot.center)+Vector3.UP,Vector3(c*lot.width+s*lot.depth,3.2,s*lot.width+c*lot.depth))
 building_berth=previous

func finish_island(layout:Dictionary,index:int,shore:Node3D,crown:MeshInstance3D,contact:int,walkable:bool,cut:Rect2,region:int) -> void:
 var previous:=building_berth
 building_berth=index
 var terrain:Array=Regions.ISLANDS[contact]
 var radius:float=terrain[0];var seed_angle:float=terrain[1];var form:String=terrain[2]
 var climate:=climates[contact]
 var parent:=shore.get_parent() as Node3D
 var trees:Array[Transform3D]
 var leaves:ShaderMaterial
 if form=="crown":
  # The fen generator owns the walkable trunks and navigation cells.
  var forest:=Groves.new()
  trees=forest.thicket(shore,coast,terrain,WALK_LAYER)
  leaves=forest.material
 else:
  trees=plant_groves(parent,shore.position,radius,seed_angle,walkable,form,layout,cut)
 if walkable:
  climate.trunks.clear()
  for tree in trees:climate.trunks.append(tree.origin-shore.position)
  climate.habitat_cut=cut;climate.habitat_layout=layout;climate.habitat_ready=true
 if climate.id in ["fen","reed"]:Groves.new().vapour_banks(parent,trees,climate)
 if walkable and not crown.has_meta(&"canopy_baked"):
  coast.bake_canopy(crown,trees,radius,layout)
  crown.set_meta(&"canopy_baked",true)
 if walkable and not trees.is_empty() and (form=="crown" or climate.recipe.trees=="orchard"):
  climate.shafts=Biome.Shafts.new()
  climate.shafts.plant(shore,trees,form=="crown")
 climate.foliage=leaves
 # Each island has a different clock. Share mesh data, never the wind or tint.
 if walkable or climate.recipe.trees in ["orchard","willow"]:climate.understory=Groves.new().material
 climate.bind_lights(parent)
 light_tick=-2
 if climate.key=="orchard" and walkable:
  # One west-coast connection, shared by walkers arriving by lift, buggy or ferry.
  var lane:=preload("fieldwalk/route.gd").new()
  var span:=lane.build(coast,terrain)
  if span:
   var base:Vector3=BERTHS[index]+ISLAND_CENTER
   span.mount(shore,WALK_LAYER,coast.SEA_Y,func(p:Vector3,size_m:Vector3):solid(base+p,size_m))
   climate.fieldwalk=lane
  else:push_error("Cannot set out the Orchard headland path")
  var garden:=OrchardGarden.new()
  garden.seed_beds(crown,layout,cut,true)
  stage_region(region,garden.mount.bind(shore,trees,climate),garden)
  building_berth=previous
  return
 if walkable and contact==Regions.Channel.HOME:
  var park_plan:=trails[index] as Grounds.Plan
  var city:=CityCover.new(park_plan.lanes)
  city.start(crown,coast,terrain,trees,climate,layout,cut)
  stage_region(region,dress_groves.bind(shore,terrain,trees,climate,layout,cut,city),city)
  for phase:Callable in city.stages(shore,climate):
   stage_region(region,phase,city)
  building_berth=previous
  return
 var cover:Cover
 if form!="crown":
  if walkable and active_site==index:
   cover=Cover.new()
   cover.start(crown,coast,terrain,trees,climate,layout,cut)
  stage_region(region,dress_groves.bind(shore,terrain,trees,climate,layout,cut,cover),cover)
  if walkable:stage_region(region,dress_banks.bind(shore,terrain,trees,climate,layout,cut,cover),cover)
 if walkable:stage_region(region,dress_meadow.bind(shore,crown.mesh,climate,layout,cut,cover),cover)
 building_berth=previous

func dress_groves(shore:Node3D,terrain:Array,trees:Array,climate:Biome,layout:Dictionary,cut:Rect2,cover:Cover) -> void:
 var parent:=shore.get_parent()
 if cover:
  for model:String in cover.patches:coast.plant_batch(shore,model,cover.patches[model],climate.understory)
 elif climate.recipe.trees in ["orchard","willow"]:
  var patches:=coast.shore_patches(terrain[0],terrain[1],terrain[2],func(p:Vector2):return Plan.occupied(layout,p,.65))
  for model:String in patches:coast.plant_batch(shore,model,patches[model],climate.understory)
 if climate.recipe.trees=="orchard":
  climate.foliage=preload("shore_woodland.gd").plant(shore,coast,terrain,trees,climate)
 else:
  var outcrop:=Groves.new()
  outcrop.outcrops(parent,trees,climate.recipe.trees)
  var frames:=cover.scatter if cover else Groves.scatter_plan(coast,terrain,climate,layout,cut)
  outcrop.batch(shore,outcrop.shape("reeds" if climate.recipe.trees=="willow" else "chips_"+climate.recipe.trees),frames,210.,0.,true)
  climate.foliage=outcrop.material

func dress_banks(shore:Node3D,terrain:Array,trees:Array,climate:Biome,layout:Dictionary,cut:Rect2,cover:Cover) -> void:
 var banks:=cover.banks if cover else Cover.Banks.new()
 if not cover:banks.plan(shore.position,coast,terrain,climate,layout,cut,trees)
 banks.flush(shore,false,climate.understory)

func dress_meadow(shore:Node3D,mesh:Mesh,climate:Biome,layout:Dictionary,cut:Rect2,cover:Cover) -> void:
 var cells:=cover.meadow if cover else Cover.Meadow.plan(mesh.get_faces(),climate,layout,cut)
 climate.sward=Cover.Meadow.mount(shore,cells,climate.ground)

# Pure layout is also used to plan wildlife routes for mixed clients.
static func grove_layout(surface:Shoreline,center:Vector3,radius:float,seed_angle:float,walkable:bool,form:String,layout:Dictionary,cut:Rect2) -> Array[Transform3D]:
 if walkable and Grounds.Site.covers(radius,seed_angle,form):
  return Parks.trees(surface,center,[radius,seed_angle,form],layout,cut)
 var trees: Array[Transform3D] = []
 var rng:=RandomNumberGenerator.new();rng.seed=3412+roundi(seed_angle*100)
 for i in (96 if walkable else 44):
  var a:=float(i%10)*TAU/10+seed_angle+rng.randf_range(-0.23,0.23)
  var fraction:=rng.randf_range(0.37,0.80)
  var flat:Vector2=surface.polar(a,radius*surface.headland(a,seed_angle)*fraction)
  if cut.has_area() and cut.grow(12.).has_point(flat):continue
  if Plan.occupied(layout,flat,1.5):continue
  if walkable and absf(flat.x-surface.PAD_FROM_CENTER.x)<13 and flat.y>surface.PAD_FROM_CENTER.y-14:continue
  if walkable and seed_angle==0.0 and form=="ridge":
   var relative:=flat-surface.PAD_FROM_CENTER
   var track:Vector3=surface.track_point(relative)
   if relative.distance_to(Vector2(track.x,track.z))<4.2:continue
   if relative.distance_to(Vector2(surface.MEADOW_PAD.x,surface.MEADOW_PAD.z))<10 or relative.distance_to(Vector2(surface.SURVEY_FLAT.x,surface.SURVEY_FLAT.z))<10:continue
  var ground:float=surface.shore_height(flat,radius,seed_angle,form)
  if not is_finite(ground) or ground<0.10 or ground>radius*0.22:continue
  var p:=center+Vector3(flat.x,ground-0.10,flat.y)
  var height:=rng.randf_range(3.1,6.8)
  trees.append(Transform3D(Basis(Vector3.UP,a+sin(i*13.87)*PI).scaled(Vector3.ONE*height),p))
 if walkable and radius==94. and seed_angle==0. and form=="ridge":
  OrchardGarden.plant(trees,surface,center,layout,cut)
 return trees

func plant_groves(parent:Node3D,center:Vector3,radius:float,seed_angle:float,walkable:bool,form:String,layout:Dictionary,cut:=Rect2()) -> Array[Transform3D]:
 var trees:=grove_layout(coast,center,radius,seed_angle,walkable,form,layout,cut)
 for tree in trees:
  var p:=tree.origin
  var height:=tree.basis.y.length()
  var sector_p:=p if parent==self else p+parent.position
  if building_berth==1 and OrchardGarden.is_mother(tree,center):
   # This crown has measured, asymmetric bounds. The generic ornamental
   # tree adds another 30% and blocks the low climb above the pier.
   solid(sector_p+Vector3(-1.7,height*.5,1.14),Vector3(13.8,height,11.24))
  else:
   solid(sector_p+Vector3.UP*height*0.65,Vector3(height*0.64,height*1.3,height*0.64))
  if walkable:
   var trunk:=StaticBody3D.new()
   trunk.position=p+Vector3.UP*height*0.28
   trunk.collision_layer=WALK_LAYER;trunk.collision_mask=0
   var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new()
   cylinder.radius=.75 if building_berth==1 and OrchardGarden.is_mother(tree,center) else height*.047
   cylinder.height=height*.56
   shape.shape=cylinder;trunk.add_child(shape);parent.add_child(trunk)
 return trees

func shell_radius(radius:float) -> float:
 return radius*coast.SEA_RADIUS*1.31

func update_air(observer:=location,observer_region:=-1) -> void:
 var region:int=avionics.sector if observer_region<0 else observer_region
 if lantern_apron:
  var near_lantern:bool=region==0 and observer.distance_squared_to(BERTHS[0])<pow(140. if lantern_near else 125.,2)
  if near_lantern!=lantern_near:
   lantern_near=near_lantern
   LanternExterior.lights(lantern_apron,lantern_near)
 var before:float=vista.scatter
 var changed_sector:bool=vista.sector!=region
 if changed_sector or observer!=vista.eye_position:
  var bearing:Vector3=vista.update(art,region,observer)
  space_sun=Basis.looking_at(-bearing,Vector3.UP)
  if air_contact<0:
   sunlight=space_sun
   art.sun.basis=attitude.transposed()*sunlight
 var nearest := 1.4
 var contact:=-1
 var local:=Vector3.ZERO
 for i in air_zones.size():
  var zone:=air_zones[i]
  var offset := observer-Vector3(zone.x,zone.y,zone.z)
  offset.y/=coast.CLOUD_HEIGHT
  # The envelope is constant outside 1.4 radii. Avoid updating every distant
  # island while the pilot is moving inside one cluster.
  var radius:=shell_radius(zone.w)
  if offset.length_squared()>1.96*radius*radius and cloud_densities[i]==.17:continue
  var distance:=offset.length()/radius
  if distance<nearest:
   nearest=distance;contact=island_ids[i]
   local=observer-Vector3(zone.x,zone.y,zone.z)
  var visible_density:=.17 if distance>=1.4 else smoothstep(0.74,0.93,distance)*lerpf(1.0,0.17,smoothstep(1.04,1.40,distance))
  if not is_equal_approx(cloud_densities[i],visible_density):
   cloud_densities[i]=visible_density
   # Transparent quads still cost a full screen pass when alpha is zero.
   var bank:=cloud_banks[i]
   bank.visible=visible_density>0.001
   if bank.visible:bank.multimesh.mesh.material.set_shader_parameter("presence",visible_density)
 # From either side: cross the physical banks, change sky in the thickest part,
 # then clear the mist with daylight already established over the ocean.
 var air := 1.0-smoothstep(0.89,0.966,nearest)
 var cover := smoothstep(0.76,0.925,nearest)*(1.0-smoothstep(0.967,1.075,nearest))
 if air<=.001 and cover<=.001:contact=-1
 var tick:=floori(avionics.orbit_time*2.) if contact>=0 else -1
 # Use clearance over the local shelf, not sea level. A high terrace is
 # still under the canopy, while a ship above the trees can see the coastline.
 var clearance:=0.
 if contact>=0 and local.y>8.:
  var landform:Array=Regions.ISLANDS[contact]
  var flat:=Vector2(local.x,local.z)
  var planar:=flat/Vector2(1,.90)
  var fraction:float=planar.length()/(landform[0]*coast.headland(planar.angle(),landform[1]))
  clearance=local.y-(coast.relief(flat,landform[0],landform[1],fraction,landform[2]) if fraction<1. else 0.)
 var detail:int=shafts.detail
 if contact>=0 and climates[contact].fruit:
  climates[contact].fruit.tick(get_process_delta_time(),to_global(observer))
 var crossing:=contact>=0 and local.y>60. and local.distance_squared_to(cloud_eye)>.25
 # Camera parallax must not be quantized by the slower weather clock.
 if contact>=0 and (contact!=air_contact or local.distance_squared_to(cloud_eye)>.0625):
  cloud_eye=local
  art.sky_environment.sky.sky_material.set_shader_parameter("island_eye",local)
  cloud_ink.set_shader_parameter("island_eye",local)
 if not crossing and air_detail==detail and not changed_sector and is_equal_approx(vista.scatter,before) and light_tick==tick and air_contact==contact and is_equal_approx(air,local_air) and is_equal_approx(cover,cloud_cover) and absf(clearance-last_height)<.5:return
 air_detail=detail
 last_height=clearance
 if air_contact>=0 and contact!=air_contact:
  var old:=climates[air_contact]
  if old.fruit:old.fruit.tick(.13,to_global(observer))
  if old.key=="orchard":orchard_weather.set_weather(false)
  old.shade(old.lighting(avionics.orbit_time),0.)
 air_contact=contact;light_tick=tick
 local_air=air;cloud_cover=cover
 var env:=art.sky_environment
 var sky_material:=env.sky.sky_material as ShaderMaterial
 sky_material.set_shader_parameter("local_air",air)
 coast.water.set_shader_parameter("local_air",air)
 sunlight=space_sun
 var stars:=art.field_stars.multimesh.mesh.material as ShaderMaterial
 var visibility:float=(1.0-air)*(1.0-cover)
 stars.set_shader_parameter("visibility",visibility)
 art.field_streams.ink.set_shader_parameter("visibility",visibility)
 art.cradle_belt.ink.set_shader_parameter("visibility",visibility)
 art.field_stars.visible=visible and visibility>0.001
 var mix_air:=maxf(air,cover*.63)
 var mist:=0.
 var reach:=165.
 var haze:=Color("c0cfd0")
 var fill:=ShipInterior.SPACE_FILL
 var sunset:=0.
 var haunted:=false
 var ambient:=ShipInterior.SPACE_AMBIENT
 var sun:=ShipInterior.SPACE_TINT
 var energy:=ShipInterior.SPACE_KEY
 var tint:=Vector3.ONE
 if contact>=0:
  var climate:=climates[contact]
  var s:=climate.lighting(avionics.orbit_time)
  var weather:=climate.weather
  if climate.key=="orchard":
   # The landing opens south into the afternoon light. The wind, clouds,
   # local clock and electric lamps continue to follow the shared weather.
   s.ray=Vector3(-s.ray.x,s.ray.y,-s.ray.z).normalized()
   s.power*=lerpf(1.03,1.90,s.day)
   s.fill*=lerpf(1.17,1.28,s.day)
   s.mist*=lerpf(.71,.89,weather.rain)
   s.reach*=1.22
  var ceiling:=Biome.Weather.base_height(Regions.ISLANDS[contact][0])
  climate.shade(s,mix_air,detail,global_basis,ceiling)
  if climate.key=="orchard":orchard_weather.set_weather(true,s,mix_air,detail,local)
  sky_material.set_shader_parameter("cloud_steps",detail*4)
  cloud_sheet.visible=local.y>ceiling and air>.001
  if cloud_sheet.visible:
   var span:=ceiling*10.
   cloud_sheet.position=observer-local+Vector3.UP*ceiling
   cloud_sheet.scale=Vector3(span,span,span)
   cloud_ink.set_shader_parameter("cloud_steps",detail*4)
   cloud_ink.set_shader_parameter("local_air",air)
   cloud_ink.set_shader_parameter("field_time",coast.clock)
  Biome.Weather.reflect_lamps(coast.water,climate.porches,local,to_global(observer),global_basis,detail)
  var above:=smoothstep(6.,50.,clearance)
  var immersion:=weather.density_at(local,ceiling)*air
  mist=maxf(s.mist*air*lerpf(1.,.48,above),immersion*.88)
  reach=lerpf(s.reach,maxf(460.,Regions.ISLANDS[contact][0]*2.4),above)
  reach=lerpf(reach,66.,immersion)
  haze=s.haze
  fill=s.fill;ambient=s.ambient;sun=s.sun;energy=s.power
  sunset=s.edge;haunted=s.haunted
  tint=tint.lerp(s.light,mix_air)
  sunlight=space_sun.slerp(Basis.looking_at(-s.ray,Vector3.UP),mix_air)
  var surfaces:Array[ShaderMaterial]=[sky_material,coast.water]
  if cloud_sheet.visible:surfaces.append(cloud_ink)
  for surface in surfaces:
   weather.bind(surface,ceiling)
   weather.drift(surface,coast.clock)
   surface.set_shader_parameter("day_factor",s.day)
   surface.set_shader_parameter("twilight",s.edge)
   surface.set_shader_parameter("vault_light",s.ray)
   surface.set_shader_parameter("mist_tint",haze)
   surface.set_shader_parameter("hollow",s.haunted)
  coast.water.set_shader_parameter("shallows",Color("78d9c7").lerp(Color(climate.recipe.water),mix_air))
  coast.water.set_shader_parameter("channel",Color("1a829c").lerp(Color(climate.recipe.water).darkened(.38),mix_air))
 else:
  cloud_sheet.hide()
  coast.water.set_shader_parameter("lamp_count",0)
  coast.water.set_shader_parameter("shower",0.)
  coast.water.set_shader_parameter("shallows",Color("78d9c7"))
  coast.water.set_shader_parameter("channel",Color("1a829c"))
 for material in [coast.water,coast.falls]:material.set_shader_parameter("light_filter",tint)
 var glow:float=vista.scatter*(1.-mix_air)*shafts.field_gain
 env.ambient_light_energy=lerpf(ShipInterior.SPACE_FILL,fill,mix_air)+glow*.09
 env.ambient_light_color=ShipInterior.SPACE_AMBIENT.lerp(vista.light,.38*glow).lerp(ambient,mix_air)
 art.sun.basis=attitude.transposed()*sunlight
 art.sun.light_color=ShipInterior.SPACE_TINT.lerp(vista.light,.12+.45*glow).lerp(sun,mix_air)
 art.sun.light_energy=lerpf(ShipInterior.SPACE_KEY,energy,mix_air)
 shafts.illuminate(air,cover,sunset,haunted)
 env.fog_enabled=maxf(cover,mist)>.001
 env.fog_mode=Environment.FOG_MODE_DEPTH
 env.fog_depth_begin=lerpf(9.,3.,mist)
 env.fog_depth_end=lerpf(reach,48.,cover)
 env.fog_light_color=haze
 env.fog_light_energy=.72
 env.fog_density=maxf(cover*.92,mist)
 env.fog_sky_affect=maxf(cover,mist*.17)

func hits_island(pos:Vector3) -> bool:
 for i in air_zones.size():
  var zone:=air_zones[i]
  var local:=pos-Vector3(zone.x,zone.y,zone.z)
  if local.y > zone.w*0.70+4 or local.y < -island_depths[i]*1.1-4:continue
  var flat:=Vector2(local.x,local.z)
  var planar:=flat/Vector2(1,0.90)
  var terrain:Array=Regions.ISLANDS[island_ids[i]]
  var a:=planar.angle();var seed_angle:float=terrain[1];var form:String=terrain[2]
  var edge:=zone.w*coast.rim(a,seed_angle)
  var r:=maxf(0,planar.length()-2.5)/edge
  if r>1.0:continue
  # Room for flying below the tapering shelf, including close to its spilling lip.
  var underside:=coast.SEA_Y-island_depths[i]*pow(maxf(0,1-r*r),0.72)
  if local.y<underside-3.1:continue
  var fraction:=planar.length()/(zone.w*coast.headland(a,seed_angle))
  var surface:=coast.relief(flat,zone.w,seed_angle,fraction,form) if fraction<1.0 else maxf(coast.SEA_Y,coast.seabed(flat,zone.w,seed_angle))
  if local.y<surface+3.1:return true
  if form=="crown" and local.y<surface+23.:
   var trunk:=Fen.obstruction(flat,2.75)
   if trunk.is_finite() and local.y<trunk.y+14.:return true
 return false

func landing_point(site:int) -> Vector3:
 var e:Dictionary=avionics.world.expedition
 if site==1 and e.get("rover",{}).get("pad")=="meadow" and e.phase!="done":return BERTHS[site]+coast.MEADOW_PAD
 return BERTHS[site]

const Fleet=preload("fleet.gd")
var hull_type:=Fleet.HOME
func set_model(id:String) -> void:
 hull_type=id
 avionics.world.seat_limit=Fleet.MODELS[id].seats

func reset(site:int) -> void:
 _step_anchor=Vector3.INF
 _step_rest=Vector3.ZERO
 deeds.reset_at(self,site)
 landing.reset()
 if expedition.away() or expedition.pending>=0:expedition.clear(self)
 autopilot.forget(self)
 avionics.world.survey.reset_pass()
 berth=clampi(site,0,BERTHS.size()-1);destination=1-berth if berth<2 else berth
 avionics.docked(berth)
 lab.staff_visible(berth==lab.SITE)
 mode=Mode.BERTH;location=landing_point(berth);attitude=dock_basis(berth)
 velocity=Vector3.ZERO;turn_rate=Vector3.ZERO;stick=Vector2.ZERO;throttle=0
 sync_view()

func dock_basis(site:int) -> Basis:return Basis(Vector3.UP,PI if site==1 else 0.0)

# Radius, lower and upper height over the active pad, in metres.
const ASSIST_WINDOW:=Vector3(80,-2,120)
const MANUAL_WINDOW:=Vector3(8,-0.3,9)
func in_approach(site:int,window:=ASSIST_WINDOW) -> bool:
 var offset:=location-landing_point(site)
 var planar:=Vector2(offset.x,offset.z).length_squared()
 # Above the actual deck, the hull can settle below the nominal hover
 # origin. Auto approach can lift it clear within the inner pad only.
 if window==ASSIST_WINDOW and planar<=MANUAL_WINDOW.x*MANUAL_WINDOW.x and offset.y<window.y:
  return offset.y>=GROUND_Y+3.1-.1 and not hits_island(location)
 return offset.y>=window.y and offset.y<=window.z and planar<=window.x*window.x

func pad_step() -> String:
 var window:=ASSIST_WINDOW if assisted else MANUAL_WINDOW
 var offset:=location-landing_point(destination)
 var distance:=Vector2(offset.x,offset.z).length()
 if offset.y<window.y:return landing.t("Climb to pad level")
 if distance>window.x:return landing.t("Pad offset %d m   ·   Close to %d m")%[ceili(distance),window.x]
 if offset.y>window.z:return landing.t("Height %d m   ·   Descend to %d m")%[ceili(offset.y),window.z]
 return ""

func pad_below()->int:
 if mode!=Mode.FLYING:return -1
 for id:int in avionics.contacts():
  var item:Dictionary=avionics.CATALOG[id]
  if item.has("site") and in_approach(item.site):return id
 return -1

func guiding_to_pad() -> bool:
 return avionics.target==Regions.BERTH_CONTACT[destination] and avionics.range_to(avionics.target)<=avionics.HAIL_RANGE

func relic_course() -> int:
 if autopilot.mark_sector>=0:return -1
 var id:int=Regions.BERTH_CONTACT[berth if mode==Mode.BERTH else destination]
 if mode!=Mode.BERTH:
  if autopilot.destination>=0:id=autopilot.destination
  elif avionics.arrival_target in Regions.BERTH_CONTACT:id=avionics.arrival_target
 return id if Regions.CONTACTS[id].kind=="relic" else -1

func nearby_open_pad() -> int:
 if avionics.target==Regions.BERTH_CONTACT[destination] and Regions.CONTACTS[avionics.target].kind in ["island","relic"] and in_approach(destination):return destination
 return -1

func clearance(use_assist:=assisted) -> String:
 if avionics.transit>0 or avionics.charge>0:return "Shift drive active"
 if autopilot.mark_sector>=0:return "Select a pad in Atlas or clear the waypoint"
 if avionics.target!=Regions.BERTH_CONTACT[destination]:return "Select the landing site"
 var station:bool=Regions.CONTACTS[avionics.target].kind=="station"
 if station and avionics.permit!=avionics.target:return "Request docking clearance" if guiding_to_pad() else "Approach within 850 m"
 if use_assist:
  return "" if in_approach(destination) else "Approach the pad"
 if avionics.cruise:return "Disengage cruise"
 if avionics.deployed:return "Stow hardpoints"
 if not in_approach(destination,MANUAL_WINDOW):return "Approach the pad"
 if velocity.length()>2.5:return "Slow below 2.5 m/s"
 if attitude.y.dot(Vector3.UP)<0.94:return "Level the ship"
 return ""

func launch_blocker() -> String:
 if yard_interlock.is_valid():
  var issue:String=yard_interlock.call()
  if issue!="":return issue
 var hardware:String=avionics.world.devices.launch_blocker()
 if hardware!="":return hardware
 if crew_interlock.is_valid():
  var block:String=crew_interlock.call()
  if block:return block
 if avionics.airlock_busy:return "Recover the spacewalker first"
 if avionics.plant.deployed:return "Recover the fighter first"
 if not avionics.enabled[0]:return "Power thrusters in Engineering"
 if berth==1 and avionics.world.expedition.get("rover",{}).get("cargo","hangar") not in ["hangar","camped"]:
  return "Recover the field buggy at your landing pad"
 return ""

func request_landing(method:String)->bool:
 return landing.begin(self,method)

func interact() -> void:
 if remote_helm or avionics.raid.pulling:return
 if avionics.airlock_busy:avionics.say("Recover the spacewalker first");return
 if avionics.plant.deployed:avionics.say("Recover the fighter first");return
 if autopilot.active():
  autopilot.manual(self);return
 if mode==Mode.BERTH:
  var reason:=launch_blocker()
  if reason!="":avionics.say(reason);return
  mode=Mode.DEPARTING;lab.staff_visible(false)
  deeds.depart(self)
  landing.call_port(self,berth,"launch")
 elif mode==Mode.LANDING:
  landing.cancel(self);return
 elif mode==Mode.FLYING:
  var instruction:=clearance()
  if instruction=="Request docking clearance":
   avionics.hail();return
  if instruction!="":
   avionics.say(instruction);return
  request_landing("assisted" if assisted else "manual");return
 else:return
 from=Transform3D(attitude,location);transition=0;throttle=0;velocity=Vector3.ZERO;turn_rate=Vector3.ZERO

static func level_attitude(frame:Basis,dt:float) -> Basis:
 var forward:=-frame.z
 var bearing:=Vector3(forward.x,0,forward.z)
 if bearing.length_squared()<0.0001:bearing=Vector3.UP.cross(frame.x)
 return frame.slerp(Basis.looking_at(bearing.normalized()),1-exp(-3.0*dt)).orthonormalized()

func level_ship(dt:float) -> void:
 attitude=level_attitude(attitude,dt)

static func turn_cmd(previous:Vector3,axis:Vector2,roll:float,output:float,dt:float) -> Vector3:
 var rates:=Vector3(axis.y*.82,-axis.x*.85,-roll*1.4)*lerpf(.55,1.,output)
 return previous.move_toward(rates,dt*3.5)

func manual_drive(dt:float,axes:Vector2,roll:float,power:float,strafe:Vector2,brake:bool) -> void:
 stick=stick.move_toward(axes.limit_length(),dt*5)
 var model:Dictionary=Fleet.MODELS[hull_type]
 throttle=0 if brake else clampf(throttle+power*dt*0.8,-0.32,1)
 turn_rate=turn_cmd(turn_rate,stick*model.turn,roll*model.turn,avionics.drive_output(),dt)
 attitude=(attitude*Basis(Quaternion.from_euler(turn_rate*dt))).orthonormalized()
 if guidance.simple and is_zero_approx(roll):guidance.level_roll(self,dt)
 var speed:=Regions.NORMAL_SPEED
 if avionics.cruise:speed=Regions.CRUISE_SPEED
 elif avionics.boost>0:speed=52.0
 if brake:avionics.cruise=false;avionics.boost=0
 var drive:=1.0 if avionics.boost>0 else throttle
 var command:=Vector3(strafe.x*8,strafe.y*8,-drive*speed) if avionics.enabled[0] else Vector3.ZERO
 command=attitude*command*avionics.drive_output()
 if not expedition.away() and guidance.simple and not brake:command=guidance.approach(self,command,dt)
 velocity=velocity.move_toward(Vector3.ZERO if brake else command,dt*(maxf(15,velocity.length()*1.5) if brake else (55 if avionics.cruise else 8.0*model.thrust)))

func tick(dt:float,axes:Vector2,roll:float,power:float,strafe:Vector2,brake:bool) -> void:
 # A different pilot, autopilot, pad motion or a jump starts a new path.
 var remainder:=_step_rest if location==_step_anchor else Vector3.ZERO
 _step_anchor=Vector3.INF
 if remote_helm:return
 if expedition.pending>=0:
  var manual:=brake or not axes.is_zero_approx() or not strafe.is_zero_approx() or absf(roll)+absf(power)>.01
  if expedition.departure(self,dt,manual):return
 if expedition.away():
  expedition.tick(self,dt,axes,roll,power,strafe,brake);return
 avionics.raid.monitor(avionics,dt)
 if avionics.raid.pulling:
  avionics.advance(dt)
  stick=stick.move_toward(axes.limit_length(),dt*5)
  turn_rate=turn_cmd(turn_rate,stick,roll,avionics.drive_output(),dt)
  attitude=(attitude*Basis(Quaternion.from_euler(turn_rate*dt))).orthonormalized()
  avionics.raid.guide(avionics,dt,brake);sync_view();return
 if autopilot.active() and (brake or not axes.is_zero_approx() or absf(roll)+absf(power)>0.01 or not strafe.is_zero_approx()):
  autopilot.manual(self)
 avionics.advance(dt)
 if mode==Mode.BERTH:return
 landing.monitor(self)
 if avionics.transit>0 or avionics.charge>0:
  sync_view();return
 if autopilot.active() and mode==Mode.FLYING:
  autopilot.steer(self,dt);sync_view();return
 if mode==Mode.LANDING:
  landing.tick(self,dt,axes,roll,power,strafe,brake)
 elif mode==Mode.DEPARTING:
  transition=minf(1,transition+dt/1.5)
  location=from.origin+Vector3.UP*6*smoothstep(0,1,transition)
  stick=Vector2.ZERO
  if transition>=1:mode=Mode.FLYING
 else:
  manual_drive(dt,axes,roll,power,strafe,brake)
  var travel:=velocity*dt
  if not velocity.is_zero_approx():travel+=remainder
  var next:=location+travel
  if next.distance_to(avionics.ORIGINS[avionics.sector])>Regions.FLIGHT_RADIUS and next.distance_squared_to(avionics.ORIGINS[avionics.sector])>location.distance_squared_to(avionics.ORIGINS[avionics.sector]):
   next=location;throttle=0;velocity=Vector3.ZERO;avionics.say("Sector boundary · Use the shift drive")
  if hits_island(next) or hits_structure(location,next):
   avionics.impact(velocity.length());avionics.cruise=false
   velocity=Vector3.ZERO;throttle=0;next=location
  # Discard blocked motion. It must never be applied after a collision.
  _step_rest=Vector3.ZERO if velocity.is_zero_approx() else travel-(next-location)
  _step_anchor=next
  if deeds.watch.job!="":deeds.watch.fly(self,location,next)
  var complete:=avionics.world.survey.update_pass(self,location,next)
  location=next
  if complete:
   var order=avionics.world.survey
   var office:int=order.BRIEFS[order.active][0]
   if (autopilot.survey_entry or (autopilot.mark_sector<0 and avionics.target==order.active)) and avionics.route<0:
    if avionics.navigate_to(office):get_parent().job_tracker.pins.claim_course("chart/"+str(order.active),office)
   avionics.say("Survey complete · Return to "+Regions.CONTACTS[office].name)
   if avionics.save_campaign.is_valid() and not avionics.save_campaign.call():avionics.say("Survey aboard · Save failed; retry from Home")
 sync_view()

func sync_view() -> void:
 if expedition.away():return
 var moved:=location!=last_location
 var turned:=attitude!=last_attitude
 if moved or turned:
  transform=Transform3D(attitude,location).inverse()
 if turned:
  last_attitude=attitude
  art.sun.basis=attitude.transposed()*sunlight
  art.field_stars.basis=attitude.transposed()
  art.sky_environment.sky_rotation=attitude.transposed().get_euler()
 if moved or sky_sector!=avionics.sector:
  last_location=location
  if stream_on_jump:residency.close_in(self,avionics.sector,location)
  update_air()
 if sky_sector!=avionics.sector:
  enter_region(avionics.sector)
  sky_sector=avionics.sector
  for i in sector_nodes.size():
   drift_regions[i].visible=i==sky_sector
   sector_nodes[i].visible=i==sky_sector
   sector_nodes[i].process_mode=Node.PROCESS_MODE_INHERIT if i==sky_sector else Node.PROCESS_MODE_DISABLED
 passage.sync(self)
 # Draw the destination once under the opaque shell before the opening
 # widens, so materials are already in use when the gate comes into view.
 var obscured:bool=passage.covered and avionics.sector!=avionics.route
 if obscured==visible:
  visible=not obscured
  art.field_stars.visible=visible and (1.-local_air)*(1.-cloud_cover)>.001

func readout() -> String:
 if mode==Mode.BERTH:return NAMES[berth]+"   ·   Docked"
 if mode==Mode.DEPARTING:return "Releasing berth"
 if mode==Mode.LANDING:return "Docking   ·   "+NAMES[destination]
 var ray:Vector3=attitude.inverse()*(BERTHS[destination]-location)
 var bearing:=rad_to_deg(atan2(ray.x,-ray.z))
 var elevation:=rad_to_deg(atan2(ray.y,Vector2(ray.x,ray.z).length()))
 var text:="%s   %d m     %+.0f° / %+.0f°     %.1f m/s"%[NAMES[destination],roundi(ray.length()),bearing,elevation,velocity.length()]
 if ray.length()<14 and not clearance().is_empty():text+="   ·   "+clearance()
 return text
