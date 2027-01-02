# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Navigation, sensors and cockpit panels all read the same sector catalogue.
signal show_fragment
signal contact_options
signal course_set(contact:int)
signal manual_course
signal impact_received(direction:Vector3,hull_hit:bool)
signal contact_scanned(key:String,region:int)
const Tales=preload("signal_tales/words.gd")
const ShipCall=preload("ship_call_radio.gd")
const Director:=preload("res://scripts/region_director.gd")
var sky
var watch:=preload("encounter_watch.gd").new()
var evade_point:=Vector3.INF
var designation:=0.
var world:=Director.new()
const Rescue:=Director.Rescue
const Cat:=Director.Cat
const CutterHull=preload("siskin/courier.gd")
var save_campaign:Callable
var visible_sector:=-1
var line_leg:=-1
var assisting:=-1
var transfer_time:=0.0
const Regions:=preload("res://scripts/egregore_regions.gd")
var optical:=Regions.Optical.new()
static var SECTORS:=Regions.NAMES
static var ORIGINS:=Regions.ORIGINS
const ENTRY_OFFSET:=Vector3(0,6,700)
const JUMP_COST := 22.0
const WorkshopBill=preload("ship_service/bill.gd")
const TANK:=float(WorkshopBill.CAPACITY)
const HAIL_RANGE := 850.0
const MODULES = ["Thrusters","Shields","Sensors","Comms","Shift drive","Emitter bank"]
const MODULE_MW:=[4,3,1,1,3,2]
const REACTOR_MW:=16
const BUSES = ["SYS","ENG","WEP"]
static var CATALOG:Array=Regions.CONTACTS
enum Group { PULSE, LASER, MISSILES }
const GROUP_NAMES:=["Pulse cannon","Beam laser","Seeker rack"]
const WARDEN:=5
const Hulls:=preload("res://scripts/traffic_hulls.gd")
const Snare=preload("cruise_snare.gd")
var raid:=Snare.new()
var hostile_id:int:
 get:
  if raid.active(self) and sector!=2 and sector<Regions.legacy_regions.size():return Regions.RAID_START+sector
  return {1:WARDEN,2:Regions.JACKAL}.get(sector,-1)
var shield_by_region:Array[float]=[]
var recovery_by_region:Array[float]=[]
var pirate_warning:=false
var received_from:=-1
var received_waypoint:=-1
var observed:=-1
var receiver:=AudioStreamPlayer.new()
const RACK_SIZE:=WorkshopBill.MAGAZINE
const SEEK_TIME:=1.4
const FLIGHT_TIME:=1.25
const WARNING_TIME:=4.0
var traffic_plumes:Dictionary={}
var feeder:=preload("residents/relay_view.gd").new()
const YardParts=preload("res://scripts/yard_catalog.gd")
var installed:Array=[]
var fittings:Array=[]

func with_fittings(modules:Array) -> Array:
 var combined:=modules.duplicate()
 for slot in fittings:
  if slot not in combined:combined.append(slot)
 return combined
var group:=Group.PULSE
var gimballed:=true
var missiles:=RACK_SIZE
var seeker:=0.0
var missile_time:=0.0
var incoming:=0.0
var retaliation:=0.0
var defence_cooldown:=0.0
var burst_from:=Vector3.ZERO
var burst_to:=Vector3.ZERO
var shot_group:=Group.PULSE
var burst_span:=0.0
var missile_from:=Vector3.ZERO
var incoming_from:=Vector3.ZERO
var flare_time:=0.0
var flare_at:=Vector3.ZERO
var f
var sector:=0
var target:=1
var itinerary=preload("passage_plan.gd").new()
var route:=-1
var arrival_target:=-1
var permit:=-1
var lock_id:=-1
var deployed:=false
var cruise:=false
var boost:=0.0
var charge:=0.0
const SHIFT_TIME:=4.0
# The passage is opaque at handover. A slow region extends only the middle,
# leaving the entire exit available for the pilot to see the actual approach.
const HANDOVER:=.56
var holding_shift:=false
var transit:=0.0
var shift_elapsed:=0.0
var fuel:=TANK
var pips: Array[int]=[2,2,2]
const CRITICAL_POWER=[4,1,1]
const DEPLOYED_POWER=[2,1,3]
const DRIVE_POWER=[2,4,0]
const LOCAL_POWER=[3,2,1]
var manual_allocation:Array[int]=[]
var power_override:=false
var enabled: Array[bool]=[true,true,true,true,true,true]
var plant:=preload("ship_plant.gd").new()
# Short peaks are harmless. A hot bus slows recovery until the radiators catch up.
var heat:=0.
var shield_delay:=0.
func radiators()->float:
 return ((6.+1.5*pips[0])*plant.factor(plant.BUS)+(4. if not deployed else 0.))*(1.25 if "radiator" in installed else 1.)

func load_bus(amount:float):
 var old:=heat
 heat=minf(100.,heat+amount)
 if heat>=80 and old<80:say("Heat high  ·  Divert to SYS")

func cooldown(dt:float):
 shield_delay=maxf(0,shield_delay-dt)
 heat=maxf(0.,heat-radiators()*dt)

var shield:=100.0
var hull:=100.0
var tow:=preload("recovery_tow/recovery.gd").new()
var airlock_busy:=false
var debris:Dictionary={}
var engine:=100.0
var weapon:=100.0
var npc_shield:float:
 get:return shield_by_region[sector]
 set(value):shield_by_region[sector]=value
var disabled_time:float:
 get:return recovery_by_region[sector]
 set(value):recovery_by_region[sector]=value
var pulse_time:=0.0
var orbit_time:=0.0
var reply:=""
var reply_time:=0.0
var bodies: Dictionary={}
var path_line:=MeshInstance3D.new()
var line_target:=-2

func _init() -> void:
 shield_by_region.resize(SECTORS.size());shield_by_region.fill(100.0)
 recovery_by_region.resize(SECTORS.size());recovery_by_region.fill(0.0)

func configure(flight) -> void:
 f=flight
 receiver.bus=&"Effects";f.add_child(receiver);receiver.volume_db=-14
 f.add_child(path_line)
 var ink:=StandardMaterial3D.new();ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;ink.albedo_color=Color("78b6b3")
 path_line.material_override=ink
 update_traffic(0)

# Prepare only the next leg. Models stay hidden and outside the active
# contact and exhaust tables until the destination becomes authoritative.
var arrival_models:Dictionary={}
var arrival_plumes:Dictionary={}
var arrivals:Array[int]=[]
var arrival_sector:=-1
var reveal_frame:=-1

func _traffic_ids(region:int) -> Array[int]:
 var ids:Array[int]=[]
 for i in range(3,CATALOG.size()):
  var item:Dictionary=CATALOG[i]
  if not item.has("site") and item.sector==region:ids.append(i)
 return ids

func _discard_arrival() -> void:
 for node in arrival_models.values():node.queue_free()
 arrival_models.clear();arrival_plumes.clear();arrivals.clear()
 arrival_sector=-1;reveal_frame=-1;holding_shift=false
 if f:f.streaming_region=-1

func _prepare_arrival() -> void:
 _discard_arrival()
 if not f.stream_on_jump and not f.pending_regions.has(route):return
 arrival_sector=route
 f.streaming_region=route
 # A profile reset may interrupt weaving even before the first scene step.
 f.residency.begin(f,route)
 arrivals=_traffic_ids(route)
 f.art.field_streams.prepare(route)

func stage_contact() -> bool:
 if arrivals.is_empty():return true
 var id:int=arrivals.pop_front()
 _build_contact(id,arrival_models,arrival_plumes)
 arrival_models[id].hide()
 return arrivals.is_empty()

func shift_phase() -> String:
 if sector==route:return "EMERGING"
 if not holding_shift:return "IN TRANSIT"
 if f.pending_regions.has(route):return "MAPPING LANDMARKS"
 if not arrivals.is_empty():return "SCANNING TRAFFIC"
 return "STABILISING EXIT"

func mount_region() -> void:
 if visible_sector==sector:return
 feeder.clear()
 visible_sector=sector
 for node:Node3D in bodies.values():
  node.hide();node.queue_free()
 bodies.clear();traffic_plumes.clear()
 if arrival_sector==sector:
  bodies.merge(arrival_models);traffic_plumes.merge(arrival_plumes)
  arrival_models.clear();arrival_plumes.clear();arrival_sector=-1
  reveal_frame=Engine.get_process_frames()
 for i in _traffic_ids(sector):
  if not bodies.has(i):_build_contact(i,bodies,traffic_plumes)

func _build_contact(i:int,models:Dictionary,jets:Dictionary) -> void:
 var item:Dictionary=CATALOG[i]
 if i==Regions.SISKIN:
  var cutter:=CutterHull.new()
  cutter.name="Siskin";f.add_child(cutter);cutter.setup(f.art)
  cutter.position=position_of(i);models[i]=cutter
  var glow:=preload("res://scripts/drive_plumes.gd").new()
  cutter.add_child(glow);glow.mount(cutter);jets[i]=glow
  return
 if item.has("drift"):
  var region_model=preload("drift_space.gd").new()
  region_model.art=f.art;region_model.plan=item.plan;region_model.position=position_of(i)
  f.add_child(region_model);models[i]=region_model;return
 var node:=Node3D.new();node.name=item.name.replace(" ","");f.add_child(node);models[i]=node
 if item.has("visitor"):
  var craft:=preload("lumi_vessels.gd").new()
  node.add_child(craft);craft.build(item.visitor)
 elif item.kind in ["ship","hostile","responder","stranger"]:
  if i==WARDEN:
   var hull_scene:=preload("res://assets/ship/saucer.glb").instantiate() as Node3D
   node.add_child(hull_scene)
   for side in [-1,1]:f.art.box(node,Vector3(side*3,0.45,-4.3),Vector3(0.48,0.48,3.0),Color("cf715b"),false,true)
  else:Hulls.vessel(node,f.art,item.role)
  var plumes:=preload("res://scripts/drive_plumes.gd").new()
  node.add_child(plumes);plumes.mount(node);jets[i]=plumes
 elif item.kind=="salvage":
  var crate:=MeshInstance3D.new();crate.mesh=preload("res://assets/story/cargo_container.obj")
  crate.material_override=f.art.material(Color("99775a"));crate.scale=Vector3.ONE*0.68;node.add_child(crate)
  f.art.box(node,Vector3(0,2.58,0),Vector3(1.0,0.12,0.6),Color("a0e5dc"),false,true)
 elif item.kind=="capsule":node.add_child(preload("res://assets/story/escape_pod.dae").instantiate())
 elif item.kind=="fauna":
  Hulls.ray(node);node.scale=Vector3.ONE*float(item.get("size",1.0))
 else:
  f.art.cylinder(node,Vector3.ZERO,1.7,5.5,Color("586677"),0.4)
  f.art.cylinder(node,Vector3.UP*2.7,0.65,0.4,Color("74e2d2"),0.4)


func fresh(saved:Dictionary,regional:Dictionary={}) -> void:
 heat=0.;shield_delay=0.
 optical=Regions.Optical.new();observed=-1
 raid=Snare.new()
 watch.reset();designation=0.;evade_point=Vector3.INF
 if sky:sky.reset()
 feeder.clear()
 world=Director.new()
 if not regional.is_empty():world.restore(regional)
 assisting=-1;transfer_time=0;line_target=-2
 debris.clear()
 load_systems(saved)
 shield_by_region.fill(100.0);recovery_by_region.fill(0.0);orbit_time=world.now+world.fraction
 reply="";reply_time=0

func load_systems(saved:Dictionary) -> void:
 _discard_arrival()
 itinerary.restore(saved.get("itinerary",[]))
 world.devices.fitted=Director.DeviceSlots.equipment(saved.get("device_slots",{}))
 plant.devices=world.devices
 fittings=[]
 if saved.get("fittings") is Array:
  for slot in saved.fittings:
   if slot in YardParts.KITS and slot not in fittings:fittings.append(slot)
 installed=with_fittings(saved.installed if saved.get("installed") is Array else [])
 fuel=clampf(float(saved.get("fuel",TANK)),0,TANK)
 manual_allocation.clear();power_override=false
 pips.assign(saved.get("pips",[2,2,2]));enabled.assign(saved.get("modules",[true,true,true,true,true,true]))
 group=clampi(int(saved.get("fireGroup",Group.PULSE)),Group.PULSE,Group.MISSILES)
 gimballed=bool(saved.get("gimballed",true));missiles=clampi(int(saved.get("missiles",RACK_SIZE)),0,RACK_SIZE)
 plant.restore(saved.plant if saved.get("plant") is Dictionary else {})
 # Zero is an interrupted tow, never a reason to issue a new hull.
 hull=plant.percent(saved,"hull")
 tow.restore(self,saved)
 shield=minf(plant.percent(saved,"shield"),shield_capacity()) if enabled[1] else 0.
 engine=plant.percent(saved,"drive_charge");weapon=plant.percent(saved,"tool_charge")
 heat=plant.percent(saved,"heat",0.);shield_delay=plant.percent(saved,"delay",0.)
 boost=0.;deployed=false;cruise=false;charge=0.;transit=0.

func snapshot() -> Dictionary:
 var state:={"device_slots":world.devices.fitted.duplicate(),"drive_charge":engine,"tool_charge":weapon,"heat":heat,"delay":shield_delay,"plant":plant.snapshot(),"hull":hull,"shield":shield,"installed":installed.duplicate(),"fittings":fittings.duplicate(),"fuel":fuel,"pips":(pips if manual_allocation.is_empty() else manual_allocation).duplicate(),"modules":enabled.duplicate(),"fireGroup":group,"gimballed":gimballed,"missiles":missiles}
 tow.capture(state)
 if itinerary.active() or not itinerary.saved.is_empty():state.itinerary=itinerary.snapshot()
 return state

func dock_target(site:int) -> int:
 return 1-site if site<2 else (7 if site==2 else Regions.GATE_CONTACT[sector])

func docked(site:int) -> void:
 manual_course.emit()
 _discard_arrival()
 raid.pulling=false;raid.cooldown=0.;raid.leg=-1;raid.pending=0.;raid.previous=-1
 reset_allocation()
 reply="";reply_time=0
 sector=CATALOG[Regions.BERTH_CONTACT[site]].sector
 target=dock_target(site)
 permit=-1;route=-1;arrival_target=-1;lock_id=-1;deployed=false;cruise=false;boost=0;charge=0;transit=0
 clear_ordnance()
 update_traffic(0)

func say(text:String) -> void:
 reply=text;reply_time=5

func position_of(id:int,at:float=-1) -> Vector3:
 if raid.active(self) and id==hostile_id:return raid.point(0. if at<0 else at-orbit_time)
 if sky and sky.has(id):return sky.position(id,0 if at<0 else at-orbit_time)
 if id==Regions.SISKIN or Director.FLEET.has(id) or id in Director.RESPONDERS:return world.position(id,0 if at<0 else at-orbit_time)
 var pos:=Regions.contact_position(id,orbit_time if at<0 else at)
 if id==hostile_id and id>=0 and disabled_time<=0:
  pos+=watch.offset(id,0. if at<0 else at-orbit_time)
 return pos

func trajectory(id:int,count:int) -> PackedVector3Array:
 var points:=PackedVector3Array()
 if id==Regions.SISKIN:return points
 if Director.FLEET.has(id) or id in Director.RESPONDERS:
  if sky and sky.has(id):
   var row=sky.lanes[id]
   if row[3]==1:
    for i in count+1:points.append(world.leg_position(id,row[1],row[2],1,row[5]*float(i)/count,row[5]))
   return points
  var s:Dictionary=world.vessel(id)
  if not world.underway(id):return points
  for i in count+1:points.append(world.position(id,lerpf(s.start,s.until,float(i)/count)-world.now-world.fraction))
 else:
  for i in count+1:points.append(position_of(id,i*Regions.period(CATALOG[id])/count))
 return points

func chart_contacts(region:int) -> Array[int]:
 var result:Array[int]=[]
 for i in CATALOG.size():
  var entry:Dictionary=CATALOG[i]
  # A discovered beacon is a fixed approach, even across ordinary jumps.
  if not (world.lumi and i==Regions.BEACON) and not contact_present(i):continue
  if entry.sector!=region or (not enabled[2] and not entry.has("site")):continue
  if region!=sector and Regions.moving(entry) and not eva_stop(i):continue
  result.append(i)
 return result

func contacts() -> Array[int]:
 return chart_contacts(sector)

func select(id:int) -> void:
 if not id in contacts():return
 if target!=id:received_from=-1;received_waypoint=-1;observed=-1
 if lock_id!=id:lock_id=-1;seeker=0
 target=id
 if CATALOG[id].has("site") and f.mode!=f.Mode.LANDING and f.autopilot.destination in [-1,id]:
  f.destination=CATALOG[id].site

# Explicit pilot intent replaces guidance, even on the already highlighted
# contact. Internal sensor/traffic updates still use select() and never steer.
func focus_contact(id:int) -> bool:
 if f.remote_helm or transit>0 or f.mode==f.Mode.LANDING or f.expedition.away():
  say("Helm unavailable during manoeuvre");return false
 if id not in contacts():return false
 # Charging is reversible until the tunnel opens. No jump has been paid.
 charge=0.
 if f.autopilot.active():f.autopilot.manual(f)
 if not navigate_to(id):return false
 manual_course.emit()
 return true

func nose_contact() -> void:
 var id:int=preload("contact_sight.gd").cockpit(f,f.location).contact(f,650. if deployed else 0.)
 if id<0:say("No contact in sight");return
 if not focus_contact(id):return
 if id==hostile_id and lock_id!=id and blocker("lock")=="":acquire()
 else:say(CATALOG[id].name)

func range_to(id:int) -> float:return position_of(id).distance_to(f.location)
func jump_axis() -> Vector3:
 if transit>0. and sector==route:return Vector3.FORWARD
 return corridor_axis(sector,route)

static func corridor_axis(sector:int,route:int)->Vector3:
 # The established Lantern–Prism corridor leaves through the bow and returns aft.
 if mini(sector,route)==0:return Vector3.FORWARD if sector==0 else Vector3.BACK
 return (Regions.CENTRES[route]-Regions.CENTRES[sector]).normalized() if route>=0 else Vector3.FORWARD

func supply() -> float:return plant.supply(reactor_draw(),REACTOR_MW)
func cruise_burn(thrust:float) -> float:
 return Director.Haul.CruiseLaw.burn(thrust,"economiser" in installed)

func sustained_drive() -> float:
 var power:=minf(1.,REACTOR_MW*plant.sustained(plant.BUS)/maxi(1,reactor_draw()))
 return power*(plant.sustained(plant.PORT)+plant.sustained(plant.STARBOARD))*.5

func motor_output(id:String) -> float:
 return supply()*plant.factor(id) if enabled[0] else 0.

func drive_output() -> float:
 return (motor_output(plant.PORT)+motor_output(plant.STARBOARD))*.5
func shield_capacity() -> float:return 100.*plant.factor(plant.SHIELD)

func absorb_hit(amount:float,direction:Vector3) -> void:
 if amount<=0. or hull<=0.:return
 var absorbed:=minf(shield,amount) if enabled[1] else 0.
 shield=maxf(0.,shield-absorbed)
 if absorbed>0:
  load_bus(absorbed*.28)
  if shield==0:shield_delay=3.-pips[0]*.35
 var damage:=amount-absorbed
 hull=maxf(0.,hull-damage)
 if damage>0.:
  var part:=plant.strike(f.attitude.transposed()*direction,damage)
  shield=minf(shield,shield_capacity())
  say("%s  %d%%  ·  Lower deck"%[plant.TITLES[plant.PARTS.find(part)],roundi(plant.health[part])])
 impact_received.emit(direction,damage>0.)

func reactor_draw() -> int:
 var draw:=0
 for i in MODULE_MW.size():
  if enabled[i]:draw+=MODULE_MW[i]
 return draw

# Temporary changes never replace a saved simulator or engineering-console preset.
func reset_allocation() -> void:
 if not manual_allocation.is_empty():pips.assign(manual_allocation)
 manual_allocation.clear()
 power_override=false

func auto_power() -> bool:
 return f.guidance.simple and not power_override

func balance_power() -> void:
 if not auto_power() or f.mode!=f.Mode.FLYING or f.remote_helm:return
 if manual_allocation.is_empty():manual_allocation.assign(pips)
 var plan:=LOCAL_POWER
 if incoming>0 or heat>=80 or (enabled[1] and shield<45):plan=CRITICAL_POWER
 elif deployed:plan=DEPLOYED_POWER
 elif cruise or boost>0 or charge>0 or f.autopilot.active():plan=DRIVE_POWER
 if pips!=plan:pips.assign(plan)

func distribute(bus:int,delta:int=1) -> void:
 if bus<0 or bus>=pips.size() or absi(delta)!=1:return
 if delta>0 and pips[bus]>=4:say("Maximum allocation");return
 if delta<0 and pips[bus]==0:say("Minimum allocation");return
 var partner:=(bus+1)%3
 var other:=(bus+2)%3
 if (pips[other]-pips[partner])*delta>0:partner=other
 if auto_power():
  manual_allocation.clear();power_override=true
 pips[bus]+=delta
 pips[partner]-=delta
 var source:int=partner if delta>0 else bus
 var recipient:int=bus if delta>0 else partner
 say("%s  →  %s    ·    1 unit"%[BUSES[source],BUSES[recipient]])

func module_switch(index:int) -> void:
 enabled[index]=not enabled[index]
 if not enabled[index]:
  match index:
   0:cruise=false;boost=0
   1:shield=0
   2:lock_id=-1;select(Regions.BERTH_CONTACT[f.destination])
   4:charge=0;cruise=false
   5:deployed=false;lock_id=-1

func hail() -> void:
 if target==Regions.BEACON:
  if world.lumi:show_fragment.emit()
  else:optical.answer(self)
  return
 if CATALOG[target].kind=="station":
  f.landing.request(f,CATALOG[target].site)
  return
 if not permitted("hail"):return
 if target==Regions.SISKIN and not world.siskin.released():
  cutter_call();return
 if CATALOG[target].has("visitor"):
  say(Regions.Optical.REPLIES[CATALOG[target].visitor]);return
 if sky and sky.has(target):
  var leg=sky.lanes[target]
  received_from=target;received_waypoint=int(leg[2]) if leg[3]==1 else int(leg[1])
  say(("Inbound · " if leg[3]==1 else "Holding · ")+CATALOG[received_waypoint].name)
  return
 match CATALOG[target].kind:
  "capsule":
   if story_action("hail") or world.lark_phase()=="answered":say(Tales.t("Lark · Collar jammed. Room for two to Lantern Biostation?"))
  "responder":say(ShipCall.rescue(world,target))
  "ship":
   received_from=target;received_waypoint=world.destination(target)
   say(ShipCall.freighter(world,target))
  "hostile":
   if disabled_time>0:say(ShipCall.t("Transponder only · Drive offline"))
   else:say(ShipCall.t("Ash Jackal · Clear the convoy lane. Now.") if target==Regions.JACKAL else ShipCall.t("Warden · Restricted patrol zone. Stay clear."))
  "fauna":
   if receiver.stream==null:receiver.stream=ray_song()
   receiver.pitch_scale=1.0 if target==Regions.VEIL_RAY else 1.35
   receiver.play();say(CATALOG[target].name+" · Paired harmonic call")
  "island","relic":say("Open landing site · Approach at your discretion" if CATALOG[target].has("site") else "Survey contact · No landing pad")
  _:say("Beacon · Sector coordinates confirmed")

# A distress fix is a stationary rendezvous only until the tug takes over.
func eva_stop(id:int)->bool:
 if id==Regions.SISKIN:
  var incident=world.siskin
  return incident.stranded() and incident.known() and (incident.boarding or not incident.book.has("evacuated"))
 return id>=0 and id<CATALOG.size() and CATALOG[id].has("drift")

func pilot_stop(id:int)->bool:
 return id>=0 and id<CATALOG.size() and (CATALOG[id].has("site") or CATALOG[id].has("stand_off") or eva_stop(id))

func cutter_call()->void:
 if f.remote_helm or not contact_present(Regions.SISKIN) or sector!=0:return
 var h=f.get_parent()
 if h.crew.bridge.guest or not h.store.writable:return
 var prev:=world.snapshot()
 var story=world.siskin
 var changed:bool=story.meet(world) if not story.met() else story.fix(world)
 if changed and (not save_campaign.is_valid() or not save_campaign.call()):
  world.restore(prev);h.store.region_state=prev
  say(Director.Cutter.text("Radio log could not be saved."));return
 say(story.transmission())

func local_distress(id:int)->bool:
 if id==Regions.SISKIN:return world.siskin.released() and world.phase_of(id)=="distress"
 return Director.FLEET.has(id) and not (sky and sky.has(id)) and world.phase_of(id)=="distress"

func contact_present(id:int) -> bool:
 if id>=Regions.BEACON and id<Regions.Channel.GATE:return optical.visible(self,id)
 if id>=Regions.RAID_START and id<Regions.BEACON:return id==hostile_id
 if id==Regions.SISKIN:
  # Unresolved SOS is visible through the window, but does not publish
  # coordinates on the chart. A close hail can identify it by sight.
  if world.siskin.stranded() and not world.siskin.known():return f!=null and sector==0 and range_to(id)<145.
  return true
 if Director.FLEET.has(id) and f!=null and f.traffic.native_fleet:return false
 match id:
  Rescue.POD:return world.lark_phase() in ["silent","answered"]
  Cat.CACHE:return world.cat_phase() in ["silent","found"]
  Cat.CALLER:return world.cat_phase() in ["aboard","called"]
 return true

func replay_action(key:String,phase:String,deed=null)->bool:
 var before:=world.snapshot()
 if phase in ["delivered","returned","declined","left"]:
  if not world.Replay.close(world,key,phase in ["delivered","returned"]):return false
 else:world.replays[key].phase=phase
 if (deed.save() if deed else (not save_campaign.is_valid() or save_campaign.call())):return true
 world.restore(before);say("Could not save the replay");return false

func story_action(action:String,deed=null) -> bool:
 if action in ["board","decline"] and not permitted(action):return false
 if action=="land" and (f.mode!=f.Mode.BERTH or Regions.BERTH_CONTACT[f.berth]!=Rescue.INFIRMARY):return false
 var old:=world.lark_phase()
 var new_state:=Rescue.transition(old,action)
 if old==new_state:return false
 var replay:=world.replays.has(world.Replay.LARK)
 var promised:int=world.Replay.fee(world.Replay.LARK,world) if replay else 0
 if replay:
  if not replay_action(world.Replay.LARK,new_state,deed):return false
 else:
  var history:=world.record.snapshot() if action=="land" else {}
  world.rescue_story=new_state
  if action=="land":world.record.lark(world.now)
  if not (deed.save() if deed else (not save_campaign.is_valid() or save_campaign.call())):
   if action=="land":world.record.restore(world,{"record":history})
   world.rescue_story=old;say("Could not save the captain's log");return false
 if not contact_present(Rescue.POD) and target==Rescue.POD:select(Rescue.INFIRMARY)
 if action=="board":say(Tales.t("Both aboard · Next stop, Lantern Biostation"))
 elif action=="decline":say(Tales.t("Passage declined · Log filed"))
 elif action=="land":say(Tales.t("Lark crew at the clinic · +%d credits")%promised if replay else Tales.t("Lark crew at the clinic · Log filed"))
 return true

func cat_action(action:String) -> void:
 if not permitted(action):return
 var old:=world.cat_phase()
 var next:=Cat.transition(old,action)
 if old==next:return
 var replay:=world.replays.has(world.Replay.CAT)
 var promised:int=world.Replay.fee(world.Replay.CAT,world) if replay else 0
 if replay:
  if not replay_action(world.Replay.CAT,next):return
 else:
  world.cat_story=next
  if save_campaign.is_valid() and not save_campaign.call():
   world.cat_story=old;say("Could not save the captain's log");return
 match next:
  "found":say(Tales.t("Two eyes on the scope. Claws scratching at the lid."))
  "aboard":
   select(Regions.GATE_CONTACT[sector]);plot(Regions.GATE_CONTACT[CATALOG[Cat.CALLER].sector]);say(Tales.t("Cat aboard · Course set for Prism Shoal"))
  "called":say(Tales.t("Courier · That meow! That’s my cat! Pull alongside."))
  "returned":select(Regions.GATE_CONTACT[sector]);say(Tales.t("The cat is home · +%d credits")%promised if replay else Tales.t("A flash of black through the airlock. She’s home."))
  "left":select(Regions.GATE_CONTACT[sector]);say(Tales.t("Case coordinates logged"))

func start_assistance() -> void:
 if not permitted("rescue"):return
 assisting=target;transfer_time=0;say(ShipCall.t("Hold position. Powering their drive."))

func scan_contact() -> void:
 if not permitted("scan_contact"):return
 observed=target
 contact_scanned.emit("veil-ray" if target==Regions.VEIL_RAY else "lantern-calf",sector)

func track_transmission() -> void:
 if target==received_from and received_waypoint>=0:navigate_to(received_waypoint)

func ray_song() -> AudioStreamWAV:
 var clip:=AudioStreamWAV.new();clip.format=AudioStreamWAV.FORMAT_16_BITS;clip.mix_rate=16000
 var bytes:=PackedByteArray();bytes.resize(clip.mix_rate*3)
 var phase:=0.0
 for i in bytes.size()/2:
  var t:=float(i)/clip.mix_rate
  var local:=fmod(t,0.75)
  var pitch:=lerpf(390,210,local/0.75)*(1.0 if t<0.75 else 0.77)
  phase+=TAU*pitch/clip.mix_rate
  var envelope:=sin(PI*local/0.75)
  bytes.encode_s16(i*2,roundi(17500*envelope*envelope*(sin(phase)+0.20*sin(phase*2))))
 clip.data=bytes;return clip

func hardpoints() -> void:
 if not permitted("arms"):return
 deployed=not deployed
 if deployed:permit=-1
 else:lock_id=-1;seeker=0
 say("Hardpoints deployed" if deployed else "Hardpoints stowed")

func acquire() -> void:
 if lock_id==target:lock_id=-1;seeker=0;return
 if not permitted("lock"):return
 lock_id=target;say("Target locked · "+CATALOG[target].name)
 reply_time=Traits.value(Traits.helm(f),"space","contact_time",reply_time)

func cycle_group() -> void:
 group=(group+1)%GROUP_NAMES.size()
 seeker=0

func cycle_mount() -> void:
 if group==Group.MISSILES:return
 gimballed=not gimballed

func tracking() -> bool:
 if hostile_id<0 or lock_id!=hostile_id or not deployed or disabled_time>0:return false
 var ray:Vector3=position_of(hostile_id)-f.location
 return ray.length()<=500 and (-f.attitude.z).dot(ray.normalized())>0.82

func muzzle() -> Vector3:
 return f.location+f.attitude*Vector3(1.7,0.85,-5.5)

func pulse_span() -> float:
 var distance:=minf(500,muzzle().distance_to(position_of(hostile_id))) if hostile_id>=0 else 500.0
 return lerpf(0.30,2.1,distance/500.0)

func pulse_mark() -> Vector3:
 # Sample the patrol route at the projected arrival time.
 return position_of(hostile_id,orbit_time+pulse_span())

func gun_ray() -> Vector3:
 if gimballed and tracking():
  var point:=pulse_mark() if group==Group.PULSE else position_of(hostile_id)
  return (point-muzzle()).normalized()
 return -f.attitude.z

func hit_hostile(amount:float,origin:=Vector3.INF) -> void:
 if sky and sky.strike(amount,f.location if origin==Vector3.INF else origin):
  return
 if not sky and hostile_id>=0 and disabled_time<=0.:
  impact_arc(f.location if origin==Vector3.INF else origin,position_of(hostile_id),[25,34,48,9,14].find(int(amount)))
 resolve_hostile(amount,true)

func resolve_hostile(amount:float,local:bool) -> void:
 if hostile_id<0 or disabled_time>0.:return
 var defence_before:float=npc_shield+(raid.hull if raid.active(self) else 0.)
 if raid.active(self):
  # Shield-tuned beams and hull-tuned pulses. A broken shield absorbs its final hit.
  if npc_shield>0.:
   npc_shield=maxf(0.,npc_shield-amount*(1.25 if amount in [34.,14.] else .85))
  else:
   raid.hull=maxf(0.,raid.hull-amount*(.55 if amount in [34.,14.] else 1.25))
 else:npc_shield=maxf(0.,npc_shield-amount)
 if npc_shield<=0. and (not raid.active(self) or raid.hull<=0.):
  if hostile_id==Regions.JACKAL:world.pirate_quiet_until=maxi(world.pirate_quiet_until,world.now+30)
  if disabled_time<=0 and hostile_id>=0:debris[sector]=position_of(hostile_id)
  var paid:=0
  if local and (raid.active(self) or hostile_id==Regions.JACKAL):
   paid=raid.defence_fee(self)
  designation=0.;disabled_time=30;lock_id=-1;seeker=0;retaliation=0
  say(CATALOG[hostile_id].name+" disabled"+("   ·   +%d cr"%paid if paid else ""))
  if f is Node and f.get("deeds"):f.deeds.intercept(f,local,amount,defence_before)
  if raid.active(self):raid.dead=true;raid.recover_course(self)
 else:
  if local:watch.challenge(sky.pilot() if sky else "solo",amount)
  say("%s shield  %d%%"%[CATALOG[hostile_id].name,roundi(npc_shield)] if npc_shield>0. else "Shield down  ·  Hull %d%%"%roundi(raid.hull))

func fire() -> void:
 if not permitted("fire"):return
 load_bus([14.,23.,11.][group])
 if group==Group.MISSILES:
  missiles-=1;seeker=0;missile_time=FLIGHT_TIME
  missile_from=f.location+f.attitude*Vector3(1.7,0.8,-5.5)
  say("Seeker away");return
 var cost:=20 if group==Group.PULSE else 28
 var ray:=gun_ray()
 shot_group=group;weapon-=cost
 burst_from=muzzle()
 if group==Group.PULSE:
  burst_span=pulse_span();pulse_time=burst_span
  var reach:=minf(500,burst_from.distance_to(pulse_mark())) if hostile_id>=0 else 500.0
  burst_to=burst_from+ray*reach
  return
 burst_span=0.48;pulse_time=burst_span
 burst_to=burst_from+ray*500
 if hostile_id>=0 and disabled_time<=0:
  var target_ray:Vector3=position_of(hostile_id)-burst_from
  if target_ray.length()<=500 and ray.dot(target_ray.normalized())>=0.9998:
   burst_to=position_of(hostile_id)
   hit_hostile(34)

func incoming_point() -> Vector3:
 return incoming_from.lerp(f.location,1.0-incoming/WARNING_TIME)

func designate() -> void:
 if not permitted("designate"):return
 designation=12.
 say("Patrol marked  ·  Faster tracking for 12 s")

func bypass() -> void:
 if not permitted("bypass"):return
 load_bus(18.)
 say(plant.bridge_fault())

func intercept(operator := "") -> void:
 if not permitted("defend"):return
 if f is Node and f.get("deeds"):f.deeds.watch.defend(f,false,operator)
 flare_at=incoming_point();flare_time=0.65;incoming=0;defence_cooldown=6
 say("Inbound neutralised")

func clear_ordnance() -> void:
 designation=0.;evade_point=Vector3.INF
 if not sky or not sky.networked():watch.reset()
 received_from=-1;received_waypoint=-1;pirate_warning=false;receiver.stop()
 incoming=0;missile_time=0;retaliation=0;seeker=0;flare_time=0;pulse_time=0;defence_cooldown=0

func advance_ordnance(dt:float) -> void:
 if group==Group.MISSILES and tracking():
  seeker=minf(1,seeker+dt*(1.65 if designation>0. else 1.)/SEEK_TIME)
 else:seeker=0
 defence_cooldown=maxf(0,defence_cooldown-dt)
 flare_time=maxf(0,flare_time-dt)
 if missile_time>0:
  missile_time=maxf(0,missile_time-dt)
  if missile_time==0 and disabled_time<=0:hit_hostile(48)
 if incoming>0:
  incoming=maxf(0,incoming-dt)
  if evade_point.is_finite() and f.location.distance_to(evade_point)>84.:
   if f is Node and f.get("deeds"):f.deeds.watch.defend(f,true)
   incoming=0.;say("Clear of the incoming arc")
  elif incoming==0:
   say("Missile impact")
   absorb_hit(20.,(incoming_from-f.location).normalized())
 if not sky or not sky.networked():
  watch.step(self,dt,"solo",{})

# The terminal, forward glass and command handlers read these same interlocks.
func mass_locked() -> bool:
 return f.local_air>.01 or range_to(Regions.GATE_CONTACT[sector])<75.

func recovery_blocker() -> String:
 if airlock_busy:return "Recover the spacewalker first"
 if plant.deployed:return "Recover the fighter first"
 return ""

func drive_blockers(action:String) -> PackedStringArray:
 var reasons:=PackedStringArray()
 # The same switch aborts a charge or drops out of cruise. A new
 # interlock must never prevent a cancellation that the pilot can make.
 if (action=="cruise" and (cruise or raid.pulling)) or (action=="jump" and charge>0):return reasons
 if action=="jump" and f.expedition.away():
  reasons.append("Choose a region in the atlas");return reasons
 var recovery:=recovery_blocker()
 if recovery!="":reasons.append(recovery)
 if (action!="boost" or raid.pulling) and raid.block()!="":
  reasons.append(raid.block());return reasons
 if transit>0:
  reasons.append("Shift in transit");return reasons
 var hardware:=world.devices.launch_blocker()
 if hardware!="":reasons.append(hardware);return reasons
 if action=="jump":
  if route<0:reasons.append("Plot a route first")
  elif not Regions.linked(sector,route):reasons.append("Destination outside drive range")
 if f.mode!=f.Mode.FLYING:reasons.append("Launch first")
 if action!="jump" and not enabled[0]:reasons.append("Power thrusters")
 if action!="boost" and not enabled[4]:reasons.append("Power shift drive")
 if action!="boost" and deployed:reasons.append("Stow hardpoints")
 if action=="boost":
  if cruise:reasons.append("Disengage cruise")
  if engine<boost_cost():reasons.append("Recharge engines")
 elif fuel<(JUMP_COST if action=="jump" else 1.0):
  reasons.append("Refuel · need %d"%int(JUMP_COST if action=="jump" else 1))
 if action!="jump" and charge>0:reasons.append("Cancel shift charge")
 if action=="jump" and f.mode==f.Mode.FLYING:
  if mass_locked():reasons.append("Clear the local mass shadow")
  if route>=0 and (-f.attitude.z).dot(jump_axis())<0.95:reasons.append("Align with the course diamond")
 return reasons

func equipment_blocker(action:String) -> String:
 match action:
  "blink":return optical.blocker(self)
  "hail":
   if target==Regions.BEACON:return "" if world.lumi else optical.blocker(self)
   if not enabled[3]:return "Power comms"
   if range_to(target)>HAIL_RANGE:return "Approach within 850 m"
   if CATALOG[target].kind=="station":
    if f.mode!=f.Mode.FLYING:return "Already alongside"
    if deployed:return "Stow hardpoints"
  "inspect_case","take_cat","leave_cat","answer_caller","return_cat":
   var expected:=Cat.CALLER if action in ["answer_caller","return_cat"] else Cat.CACHE
   if target!=expected or not contact_present(target):return "Contact unavailable"
   if action=="answer_caller":
    if not enabled[3]:return "Power comms"
    return "Approach within 850 m" if range_to(target)>HAIL_RANGE else ""
   if action=="inspect_case" and not enabled[2]:return "Power sensors"
   if f.mode!=f.Mode.FLYING or cruise or charge>0 or transit>0:return "Normal flight required"
   if range_to(target)>50:return "Approach within 50 m"
   if f.velocity.length()>5:return "Match speed below 5 m/s"
  "board","decline":
   if target!=Rescue.POD or world.lark_phase()!="answered":return "Hail the capsule"
   if not enabled[3]:return "Power comms"
   if action=="decline":return "Approach within 850 m" if range_to(target)>HAIL_RANGE else ""
   if world.seat_limit-world.passengers()<world.Deck.LARK_CREW:return "Two free passenger seats required"
   if f.mode!=f.Mode.FLYING or cruise or transit>0 or charge>0:return "Normal flight required"
   if range_to(target)>50:return "Approach within 50 m"
   if f.velocity.length()>5:return "Match speed below 5 m/s"
  "rescue":
   if not local_distress(target):return "No active distress call"
   if f.mode!=f.Mode.FLYING or cruise or transit>0:return "Normal flight required"
   if not enabled[3]:return "Power comms"
   if range_to(target)>90:return "Close to 90 m"
   if fuel<2:return "Need 2 fuel"
  "scan_contact":
   if CATALOG[target].kind!="fauna":return "No biological signature"
   if not enabled[2]:return "Power sensors"
   if range_to(target)>300:return "Close to 300 m"
  "arms":
   if not enabled[5]:return "Power emitter bank"
   if f.mode!=f.Mode.FLYING or cruise or charge>0 or transit>0:return "Normal flight required"
  "lock":
   if lock_id==target:return ""
   if not deployed:return "Deploy hardpoints"
   if not enabled[2]:return "Power sensors"
   if CATALOG[target].kind!="hostile" or disabled_time>0:return "No hostile signature"
   if range_to(target)>650:return "Outside tracking range"
  "fire":
   if heat>=95.:return "Cooling  ·  Divert to SYS"
   if not deployed:return "Deploy hardpoints"
   if not enabled[5]:return "Power emitter bank"
   if f.mode!=f.Mode.FLYING:return "Normal flight required"
   if group==Group.MISSILES:
    if not tracking() or seeker<1:return "Seeker has no lock"
    if missiles==0:return "Rack empty"
    if missile_time>0:return "Missile in flight"
   elif weapon<(20 if group==Group.PULSE else 28) or pulse_time>0:return "Emitter recharging"
  "designate":
   if not watch.available(self):return "Normal flight required"
   if not enabled[2]:return "Power sensors"
   if hostile_id<0 or disabled_time>0 or range_to(hostile_id)>650:return "No patrol in range"
   if designation>0.:return "Marked  ·  %d s"%ceili(designation)
  "bypass":
   if plant.boost_left>0.:return "Active  ·  %d s"%ceili(plant.boost_left)
   if plant.cooldown>0.:return "Cooling  ·  %d s"%ceili(plant.cooldown)
   if plant.weakest()=="":return "All circuits healthy"
   if heat>82.:return "Cool the reactor"
  "defend":
   if incoming<=0:return "No inbound signature"
   if not enabled[5]:return "Power emitter bank"
   if defence_cooldown>0:return "Defence recharging"
  "service":
   if f.mode!=f.Mode.BERTH or not Regions.services_hulls(Regions.BERTH_CONTACT[f.berth]):return "Dock at a station"
 return ""

func blocker(action:String) -> String:
 if action=="service" and recovery_blocker()!="":return recovery_blocker()
 if action in ["cruise","jump","boost"]:
  var reasons:=drive_blockers(action)
  return reasons[0] if not reasons.is_empty() else ""
 return equipment_blocker(action)

func permitted(action:String) -> bool:
 var reason:=blocker(action)
 if reason!="":say(reason);return false
 return true

func toggle_cruise() -> void:
 if raid.pulling:raid.drop(self,true);return
 if cruise:cruise=false;say("Normal flight");return
 if not permitted("cruise"):return
 cruise=true;boost=0;say("Cruise engaged")

func boost_cost() -> float:return 27.0 if "capacitor" in installed else 36.0

func boost_drive() -> void:
 if not permitted("boost"):return
 load_bus(16.);engine-=boost_cost();boost=1.8;say("Boost")

func course_vector() -> Vector3:
 if route>=0:return jump_axis()
 if f.autopilot.mark_sector==sector:
  var cell:int=world.survey.guiding_cell(f)
  if cell>=0:return world.survey.bearing(f,cell)
  return f.autopilot.endpoint(f)-f.location
 if f.autopilot.destination>=0:return position_of(f.autopilot.destination)-f.location
 return position_of(target)-f.location

func plot(waypoint:int=-1,continuing:bool=false) -> void:
 if transit>0 or charge>0:
  say("Shift drive engaged");return
 if waypoint<0:waypoint=Regions.GATE_CONTACT[1 if sector==0 else 0]
 var region:int=CATALOG[waypoint].sector
 if waypoint not in chart_contacts(region):return
 var legs:=Regions.passage(sector,region)
 if legs.is_empty():say("No shift corridor");return
 if not continuing:f.autopilot.forget(f)
 route=legs[0];arrival_target=waypoint
 say("Course plotted · "+CATALOG[waypoint].name)

func clear_course() -> void:
 if charge>0 or transit>0:say("Shift drive engaged");return
 f.autopilot.forget(f)
 itinerary.clear()
 route=-1;arrival_target=-1
 manual_course.emit()
 say("Course cleared")

func navigate_to(id:int) -> bool:
 if f.expedition.away():say("Atlas · Return to network first");return false
 if f.mode==f.Mode.LANDING:
  say("Docking in progress");return false
 if transit>0 or charge>0:
  say("Shift drive engaged");return false
 var region:int=CATALOG[id].sector
 if id not in chart_contacts(region):return false
 if region!=sector:plot(id)
 else:
  f.autopilot.forget(f)
  route=-1;arrival_target=-1;select(id)
  say("Tracking · "+CATALOG[id].name)
 if region!=sector and arrival_target!=id:return false
 course_set.emit(id)
 return true

func jump() -> void:
 if charge>0:charge=0;say("Charge cancelled");return
 if not permitted("jump"):return
 cruise=false;boost=0;f.velocity=Vector3.ZERO;f.throttle=0;charge=0.001;say("Shift drive charging")

func service() -> void:
 var result:String=f.get_parent().computer.service_hull()
 if not result.is_empty():say(result)

func repair_plant() -> void:
 heat=0.;shield_delay=0.
 plant.restore({});hull=100;shield=shield_capacity() if enabled[1] else 0

func restore_plant() -> void:
 repair_plant();fuel=TANK;missiles=RACK_SIZE

func impact(speed:float) -> void:
 if speed<5:return
 var hit:=clampf(speed*0.32,2,38)/lerpf(0.74,1.26,pips[0]/4.0)
 say("Hull contact");absorb_hit(hit,f.velocity.normalized())

# Live rates used by the cockpit and the service sockets. A tripped breaker,
# heat penalty or engineer's bypass is applied exactly once in both views.
func power_rate() -> float:
 return supply()*lerpf(1.,.65,smoothstep(72.,100.,heat))

func shield_rate() -> float:
 if not enabled[1] or shield_delay>0.:return 0.
 return pips[0]*(1.125 if "regulator" in installed else .9)*plant.factor(plant.SHIELD)

func engine_rate() -> float:
 return pips[1]*(3.5 if "inductor" in installed else 2.8)

const SHIFT_CHARGE_SECONDS:=3.
func recharge(dt:float) -> float:
 # At berth with the helm empty Home ticks only the onboard circuits.
 if hull<=0. or tow.requested>=0:
  tow.resolve(self);return 0.
 tow.announce(self)
 boost=maxf(boost-dt,0)
 cooldown(dt)
 var powered:=dt*power_rate()
 engine=minf(100,engine+powered*engine_rate());weapon=minf(100,weapon+powered*pips[2]*3.0)
 if enabled[1] and shield_delay<=0:shield=minf(shield_capacity(),shield+powered*shield_rate())
 plant.step(dt)
 shield=minf(shield,shield_capacity())
 return powered

func advance_power(dt:float) -> float:
 var powered:=recharge(dt)
 for region in recovery_by_region.size():
  if region==sector and sky and sky.current():continue
  if recovery_by_region[region]>0:
   recovery_by_region[region]=maxf(0,recovery_by_region[region]-dt)
   if recovery_by_region[region]==0:shield_by_region[region]=100
 if lock_id>=0 and range_to(lock_id)>650:lock_id=-1
 designation=maxf(0.,designation-dt)
 return powered

func advance(dt:float) -> void:
 if hull<=0. or tow.requested>=0:
  tow.resolve(self);return
 balance_power()
 raid.advance(self,dt)
 if hull<=0.:
  tow.resolve(self);return
 update_traffic(dt)
 reply_time=maxf(reply_time-dt,0)
 if pulse_time>0:
  pulse_time=maxf(0,pulse_time-dt)
  if pulse_time==0 and shot_group==Group.PULSE and hostile_id>=0 and disabled_time<=0 and burst_to.distance_to(position_of(hostile_id))<4:
   hit_hostile(25)
 var powered:=advance_power(dt)
 if hostile_id==WARDEN and disabled_time<=0 and f.mode==f.Mode.FLYING and range_to(WARDEN)<90:
  var hit:=dt*5.0/lerpf(0.74,1.26,pips[0]/4.0)
  if hit>0:absorb_hit(hit,(position_of(WARDEN)-f.location).normalized())
 advance_ordnance(dt)
 if hull<=0:
  tow.resolve(self);return
 if cruise:
  var before:=fuel
  fuel=maxf(0,fuel-dt*cruise_burn(f.throttle))
  world.burn_log(before,fuel)
  if fuel<1:cruise=false;say("Cruise reserve reached")
 if transit>0:
  _advance_shift(dt)
 elif charge>0:
  if (-f.attitude.z).dot(jump_axis())<0.95:charge=0;say("Alignment lost");return
  charge+=powered*plant.factor(plant.SHIFT)
  if charge>=SHIFT_CHARGE_SECONDS:
   charge=0;transit=SHIFT_TIME;shift_elapsed=0.;holding_shift=false
   world.burn_log(fuel,fuel-JUMP_COST)
   fuel-=JUMP_COST;clear_ordnance()
   _prepare_arrival()
   say("Shifting · "+SECTORS[route])

func _advance_shift(dt:float) -> void:
 shift_elapsed+=dt
 if sector!=route and route>=0:
  var ready:bool=f.stream_destination(route)
  var remaining:=SHIFT_TIME*(1.-HANDOVER)
  transit=maxf(remaining,transit-dt)
  holding_shift=not ready and transit<=remaining
  if transit>remaining or not ready:return
  # One handover under full cover. Keep the helm locked and route pinned
  # until the field opens, including on a multi-leg autopilot trip.
  sector=route;permit=-1;lock_id=-1
  f.location=ORIGINS[sector]+ENTRY_OFFSET;f.attitude=Basis.IDENTITY
  f.velocity=Vector3.ZERO;f.throttle=0;f.turn_rate=Vector3.ZERO
  select(Regions.GATE_CONTACT[sector])
  update_traffic(0)
  return
 # Several physics ticks can run before a single render. Give the new sky,
 # stations and traffic one covered draw even when catching up at low FPS.
 if reveal_frame==Engine.get_process_frames():return
 transit=maxf(0.,transit-dt)
 if transit>0. or route<0:return
 route=-1
 if arrival_target>=0 and CATALOG[arrival_target].sector!=sector:
  plot(arrival_target,true)
 else:
  if arrival_target in contacts():select(arrival_target)
  arrival_target=-1
 say("Arrived · "+SECTORS[sector])

var light_gain:=1.
func impact_arc(start:Vector3,end:Vector3,kind:int,shielded:bool=npc_shield>0.):
 if not f.is_inside_tree() or start.distance_to(end)<.1 or light_gain<=0. or kind<0 or kind>4:return
 var hit=preload("hit_bloom.gd").new()
 f.add_child(hit)
 hit.ignite(bodies.get(hostile_id),start,end,kind,shielded,light_gain)

func update_traffic(dt:float) -> void:
 mount_region()
 var expecting:bool=world.siskin.met() and not world.siskin.book.has("lost")
 world.advance(dt,sector)
 if expecting and world.siskin.stranded() and not world.siskin.known():
  if target==Regions.SISKIN and not contact_present(target):select(Regions.GATE_CONTACT[sector])
  if save_campaign.is_valid() and not f.remote_helm and f.get_parent().has_method("notify"):
   f.get_parent().notify(Director.Cutter.text("Siskin fell silent. A weak carrier on the distress band."))
 orbit_time+=dt
 optical.tick(self,dt)
 if assisting>=0:
  if target!=assisting or blocker("rescue")!="":
   assisting=-1;say(ShipCall.t("Power transfer interrupted"))
  else:
   transfer_time+=dt
   if transfer_time>=5:
    var distress_start:int=world.ships.get(str(assisting),{}).get("start",-1)
    var transfer_fuel:=fuel
    if world.rescue(assisting,true):
     fuel-=2;say(ShipCall.t("Transfer complete · We’ve got thrust. Thanks!"))
     if f is Node and f.get("deeds"):f.deeds.assisted(f,assisting,transfer_fuel,distress_start)
    assisting=-1
 refresh_bodies(dt)

func refresh_bodies(dt:=0.):
 mount_region()
 feeder.refresh(self,dt)
 for id:int in bodies:
  var node:Node3D=bodies[id]
  if id==Regions.SISKIN:
   node.visible=true
   node.position=position_of(id)
   var broken:=world.siskin.stranded()
   node.track(node.position.distance_to(f.location),broken,int(world.siskin.book.get("step",0)))
   var vector:=position_of(id,orbit_time+.1)-node.position
   if broken:node.basis=Basis.IDENTITY
   elif vector.length_squared()>.0001 and Vector2(vector.x,vector.z).length_squared()>.00001:
    node.rotation.y=rotate_toward(node.rotation.y,atan2(vector.x,vector.z),dt*.9)
   if traffic_plumes.has(id):traffic_plumes[id].set_power(0. if world.siskin.towing() else minf(.6,vector.length()*.17))
   continue
  node.visible=contact_present(id)
  if not node.visible:continue
  if CATALOG[id].has("drift"):
   node.track(node.position.distance_to(f.location));continue
  if CATALOG[id].has("visitor"):
   var kind:int=CATALOG[id].visitor
   node.get_child(0).shine(optical.light(self,kind),orbit_time)
  if CATALOG[id].kind=="fauna":node.get_child(0).material_override.set_shader_parameter("tide",fposmod(orbit_time,TAU*20.))
  var pos:=position_of(id)
  if node.position!=pos:node.position=pos
  if Director.FLEET.has(id) or id in Director.RESPONDERS:
   var underway:bool=sky.lanes[id][3]==1 if sky and sky.has(id) else world.underway(id)
   var speed:Vector3=(position_of(id,orbit_time+.12)-pos)/.12
   var course:=atan2(-speed.x,-speed.z) if underway and speed.slide(Vector3.UP).length_squared()>.02 else 0.
   if not node.has_meta("oriented"):
    node.rotation.y=course;node.set_meta("oriented",true)
   elif dt>0.:node.rotation.y=rotate_toward(node.rotation.y,course,dt*1.34)
   if traffic_plumes.has(id):
    var thrust:=maxf(0.,speed.dot(-node.basis.z))
    traffic_plumes[id].set_power(minf(.62,thrust*.032))
   continue
  if traffic_plumes.has(id):traffic_plumes[id].set_power(0. if id==hostile_id and disabled_time>0 else .62)
  if id==hostile_id and raid.active(self):
   var tangent:=raid.point(.04)-pos
   if tangent.length_squared()>.00001:
    node.basis=(Basis.looking_at(tangent.normalized(),Vector3.UP)*Basis(Vector3.FORWARD,.58*cos(raid.age*.39))).scaled(Vector3.ONE*1.35)
  elif Regions.moving(CATALOG[id]):
   if id==Regions.JACKAL:node.basis=Basis.IDENTITY
   var ahead:=position_of(id,orbit_time+0.1)
   if ahead.distance_squared_to(pos)>0.0000001:node.rotation.y=atan2(pos.x-ahead.x,pos.z-ahead.z)
 f.landing.cargo.refresh(f)
 var leg:=-1
 if (Director.FLEET.has(target) or target in Director.RESPONDERS) and world.underway(target):leg=world.vessel(target).start
 if sky and sky.has(target):leg=int(sky.lanes[target][2]) if sky.lanes[target][3]==1 else -1
 if target!=line_target or leg!=line_leg:
  line_leg=leg
  line_target=target;path_line.mesh=null
  if Regions.moving(CATALOG[target]):
   var points:=trajectory(target,36)
   if points.is_empty():return
   var line:=ImmediateMesh.new();line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
   for vertex in points:line.surface_add_vertex(vertex)
   line.surface_end();path_line.mesh=line
