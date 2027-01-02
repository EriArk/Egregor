# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Surface excursions resolve back to the exact free-flight anchor. No extra
## berth, freight slot or network position is created for a private visit.
const Shops=preload("districts/workshop_visit.gd")
const Descent=preload("frontier_descent.gd")
const Observation=preload("frontier_observation.gd")
const Finder=preload("frontier_finder.gd")
const Settlers=preload("frontier_settlers.gd")
const LaunchDesk=preload("fares/launch_desk.gd")
const SettlementDesk=preload("fares/settlement_desk.gd")
const Exchange=preload("frontier_exchange.gd")
const Lines=preload("frontier_lines.gd")
const Shore=preload("frontier_field.gd")
const Log=preload("frontier_log.gd")
const Loader=preload("port_pay/dock_repair.gd")
const HUD=preload("frontier_panel.gd")
const ORIGIN:=Vector3(0.,2400.,0.)
const ARRIVAL:=5.6
var harbour:=preload("skyharbour/visit.gd").new()
var supper:=preload("plaza/visit.gd").new()
var guild:=preload("firstshift/visit.gd").new()
var ward:=preload("ward_council/desk.gd").new()
var tidal:=preload("tidelands/visit.gd").new()
var hydro:=preload("copper/visit.gd").new()
var waterfront:=preload("moorings/visit.gd").new()
var conversation:=preload("moorings/dialogue.gd").new()
var garden:=preload("transfers/garden_visit.gd").new()
var platform:=preload("transfers/stop_visit.gd").new()
var under:=preload("aquifer/visit.gd").new()
var touch:=preload("frontier_touch.gd").new()
var commission:=preload("districts/commission.gd").new()
var descent:=Descent.new()
var recording:=Observation.new()
var active:=false
var visiting:=false
var ship
var id:=-1
var entry:Dictionary
var shore:Shore
var room
var shop:Shops.Room
var portrait_far:=0.
var porch_view:=Vector2.ZERO
var lift_time:=0.
var ride
var film:Settlers
var shot:Transform3D
var angle:=0.
var stop:=-1
var guide:=""
var panel:HUD
var elapsed:=0.
var saved:Dictionary
var message:=""
var decay:=0.
var menu:=[]
var menu_stamp:=0
var cursor:=0
var confirm:=false
var contact:=""


static func t(s:String)->String:return Log.t(s)

func begin(h)->bool:
 var f=h.flight
 var trip=f.expedition
 if active or h.paused or not h.walker.seated or not trip.holding(f) or not trip.can_land(f):return false
 if h.fighter.active or h.harbour.active or not h.store.frontier.available(h):
  f.avionics.say(t("Solo flight required"));return false
 var candidate:Dictionary=trip.plan.echoes[trip.selected]
 var marker:=Log.site(trip.region,trip.selected)
 var code:int=h.store.frontier.studies.get(marker,0)
 if (candidate.kind=="relic" and not Shore.Relic.valid(candidate,code)) or (candidate.kind in ["tear","knot"] and not Shore.Fold.valid(candidate,code)):
  f.avionics.say(t("Can’t read the last measurement. Your log is intact."));return false
 if not h.store.save(h.rows):f.avionics.say(t("Save failed. Nothing changed."));return false
 descent=Descent.new()
 ship=h;id=marker;entry=candidate
 active=true;visiting=false;elapsed=0.;decay=0.;message="";menu=[];confirm=false
 contact="";guide=""
 f.velocity=Vector3.ZERO;f.turn_rate=Vector3.ZERO;f.throttle=0.;f.avionics.boost=0.;f.avionics.cruise=false
 trip.close_line()
 trip.following=false
 var w=ship.walker
 saved={"point":w.standing_position,"yaw":w.standing_yaw,"pitch":w.standing_pitch,
  "far":w.camera.far,"mask":w.camera.cull_mask,"env":w.camera.environment,
  "field":w.field_controls,"arm":w.arm.position,"arm_mask":w.arm.collision_mask,
  "train":ship.training.is_processing()}
 ship._reset_helm_input();ship.foot.reset()
 ship.training.hide();ship.training.set_process(false)
 ship.instruments.clear();ship.instruments.tick(0.,false)
 for node in [ship.station_key,ship.suit_hud,ship.dot,ship.status,ship.job_tracker,ship.beacons]:node.hide()
 ship.prompts.clear_world();ship.prompts.actions([])
 w.stationary=true;w.walking=false
 shore=Shore.new();ship.add_child(shore);shore.position=ORIGIN;shore.mount(ship,entry)
 var book=ship.store.frontier
 under.attach(self)
 if book.springs.value(id)==Log.Springs.BOTH:shore.awaken_bank()
 platform.refresh(self)
 waterfront.attach(self)
 hydro.attach(self)
 tidal.attach(self)
 supper.attach(self)
 guild.attach(self)
 harbour.attach(self)
 shore.launch(book.towing)
 panel=HUD.new();panel.visit=self
 ship.game_hud.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 ship.sound.cue("approach",-9.)
 approach()
 shore.stir(ship,0.,shore.lens)
 return true

func approach()->void:
 if descent.applied():
  if descent.rising:
   descent.pose_hull(self,1.-clampf(elapsed/Descent.LIFT_TIME,0.,1.))
   if elapsed>=Descent.LIFT_TIME:descent.depart(self)
  else:
   descent.pose_hull(self,clampf(elapsed/ARRIVAL,0.,1.))
   if elapsed>=ARRIVAL:land()
  return
 var t0:=elapsed/ARRIVAL
 var dock:=smoothstep(.08,1.,t0)
 var lens:=shore.lens
 var island:bool=entry.kind=="island"
 var point:=Vector3(0.,-ship.flight.GROUND_Y,0.)
 var h:=28.*(1.-dock)
 shore.hull.position=point+Vector3(0,h,(1.-dock)*15. if island else 0.)
 shore.hull.set_propulsion(dock,.66*(1.-dock))
 lens.position=Vector3(-28.,39.,54.).lerp(Vector3(15.,8.5,22.),smoothstep(0.,.99,t0))
 if not island:lens.position.x=lerpf(-36.,-9.,dock)
 lens.fov=lerpf(74.,61.,dock)
 if shore.relic:
  lens.position=Vector3(-32.,44.,-56.).lerp(Vector3(15.,10.,-21.),dock)
  lens.look_at(ORIGIN+shore.hull.position+Vector3(0.,2.,7.))
 else:lens.look_at(ORIGIN+shore.hull.position+Vector3(2.,-1.,-3.))
 if elapsed>=ARRIVAL:land()

func land()->void:
 if visiting or descent.aiming or descent.rising:return
 visiting=true
 descent.abort_pointer()
 ship.prompts.clear_world()
 if descent.applied():descent.settle(self)
 else:
  shore.hull.position=-Vector3.UP*ship.flight.GROUND_Y
  shore.hull.set_propulsion(1.,0.)
  if shore.pad:shore.pad.tick(shore.age,1.)
 var w=ship.walker
 w.camera.environment=shore.env;w.camera.far=shore.lens.far
 w.camera.cull_mask=Shore.SKY_LAYER|ship.Exterior.CABIN_LAYER
 w.arm.position.x=.56;w.arm.collision_mask=Shore.FLOOR
 w.stand(ORIGIN+shore.spawn)
 w.collision_mask=Shore.FLOOR
 w.walking=true;w.stationary=false;w.field_controls=true
 w.require_neutral=true;w.reset_physics_interpolation()
 ward.attach(self)
 freight_direction()
 w.yaw=arrival_yaw()
 if w.get(&"visual"):w.visual.rotation.y=w.yaw+PI
 w.pitch=-.11
 ship._capture_gameplay()
 if not descent.applied():ship.sound.cue("touch",-6.)

# The settlement is already saved. The arrival neither spends money nor
# consumes a second crew. Do not mount the duplicate dock shift until the
# last passenger has stepped out of view, including on a skipped shot.
func welcome(charter:bool)->void:
 reset_position()
 var w=ship.walker
 w.stop_maneuvers();w.walking=false;w.stationary=true
 ship.prompts.clear_world();ship.prompts.actions([])
 message="";decay=0.
 shore.launch(false)
 shot=shore.lens.transform;angle=shore.lens.fov
 film=Settlers.new()
 shore.add_child(film);film.build(shore,charter)
 Shore.layer(film)
 film.step(0.,shore.lens)
 shore.lens.reset_physics_interpolation();shore.lens.make_current()
 ship.sound.cue("approach",-10.,1.16)

func watch_arrival(dt:float)->void:
 var start:=film.elapsed
 film.step(dt,shore.lens)
 shore.stir(ship,dt,shore.lens)
 var stop_time:=film.elapsed
 if stop_time>=film.duration:
  disembark()
  return
 # Prefer the most recent event if a slow frame crosses two cues.
 if start<7.1 and stop_time>=7.1:ship.sound.cue("grass1",-14.,.98)
 elif start<5.1 and stop_time>=5.1:ship.sound.cue("deck1",-13.,1.12)
 elif start<4.04 and stop_time>=4.04:ship.sound.cue("latch",-11.,.85)
 elif start<2.92 and stop_time>=2.92:ship.sound.cue("pressure",-9.,1.12)
 elif start<2.48 and stop_time>=2.48:ship.sound.cue("touch",-8.,1.13)
 elif start<.82 and stop_time>=.82:ship.sound.cue("lift",-13.,.91)

func disembark()->void:
 if not film:return
 film.hide();film.queue_free();film=null
 shore.lens.transform=shot;shore.lens.fov=angle
 var book=ship.store.frontier
 shore.rebuild(book,id,ship.art);shore.launch(book.towing)
 var w=ship.walker
 w.stationary=false;w.walking=true;w.camera.make_current()
 reset_position()
 ship.foot.reset();ship._capture_gameplay()
 notify(LaunchDesk.result(book,id))
 ship.sound.cue("mast",-9.)

func release_shore()->void:
 if panel and panel.working():panel.radio.clear()
 conversation.drop()
 ward.drop()
 harbour.release(self)
 guild.release(self)
 supper.release(self)
 tidal.drop()
 hydro.release(self)
 waterfront.drop()
 touch.reset(self)
 recording.drop(self)
 commission.drop(self)
 garden.drop(self)
 platform.drop(self)
 under.release(self)
 Shops.drop(self)
 descent.discard();descent=Descent.new()
 film=null;room=null;lift_time=0.
 var w=ship.walker
 var trip=ship.flight.expedition
 ship.prompts.clear_world();ship.prompts.actions([])
 w.arm.position=saved.arm;w.arm.collision_mask=saved.arm_mask
 w.field_controls=saved.field;w.walking=true;w.stationary=false
 w.camera.environment=saved.env;w.camera.far=saved.far;w.camera.cull_mask=saved.mask
 if visiting and shore.relic:shore.relic.cancel(w)
 if visiting:w.sit()
 visiting=false
 w.standing_position=saved.point;w.standing_yaw=saved.yaw;w.standing_pitch=saved.pitch
 w.pilot_camera.make_current();w.require_neutral=true;w.reset_physics_interpolation()
 shore.release(trip)
 shore.queue_free();shore=null
 guide=""

func finish(depart:=true)->void:
 if not active:return
 active=false
 if ride:
  ship.prompts.clear_world();ship.prompts.actions([])
  ride.end();ride.queue_free();ride=null;stop=-1
  ship.walker.pilot_camera.make_current()
 else:release_shore()
 panel.visit=null;panel.queue_free();panel=null
 ship.training.set_process(saved.train)
 ship.foot.reset();ship._reset_helm_input();ship._capture_gameplay()
 ship.flight.avionics.say(Log.address(id)+"   ·   "+t("Back at the helm"))
 if depart:ship.sound.cue("launch",-7.)
 ship=null;id=-1;entry={};menu=[];saved={}

func local()->Vector3:return ship.walker.global_position-ORIGIN

func level()->int:
 if entry.has("district"):return 2
 return ship.store.frontier.stage(id)

func nearby()->String:
 if film or under.lens or not visiting or descent.aiming or recording.watching or commission.busy():return ""
 if waterfront.on_deck():return waterfront.nearby(self)
 if waterfront.sailing:return ""
 var at:=local()
 if harbour.inside():return harbour.nearby(self)
 if guild.inside():return guild.nearby(self)
 if supper.inside():return supper.nearest(self)
 if hydro.inside():return hydro.nearby(self)
 if hydro.network and hydro.on_lift(self,at):return hydro.LIFT
 if garden.room:return garden.nearby(self)
 if under.room:return under.room.nearby(at-under.room.position)
 if shop:return Shops.near(self,at)
 if room:return Exchange.nearby(self,at)
 if shore.relic and shore.relic.riding:return ""
 if harbour.on_plate(self,at):return harbour.LIFT
 if at.distance_to(shore.gate)<2.06:return "ship"
 if shore.relic:
  var target:int=shore.relic.nearby(at)
  return "study/"+str(target) if target>=0 else ""
 if at.distance_to(shore.desk)<2.43:return "desk"
 if shore.town:
  if supper.porch(self,at):return supper.PORCH
  if Shops.near(self,at)=="workshop":return "workshop"
  if at.distance_to(shore.town.desk)<2.36:return "town"
 if shore.survey and level()<2:
  for key:String in shore.marks:
   if at.distance_to(shore.marks[key])<2.24:return key
 if shore.overlook and shore.overlook.near(at):return "watch"
 if under.ready(self) and shore.portal.nearby(at):return "hollow"
 if shore.coast_life and tidal.stop_at(self)>=0:return tidal.SPOT
 return ""

func freight_direction(include_spring:=true)->void:
 if guide==harbour.LIFT and harbour.ready(self):return
 if guide==supper.PORCH and supper.ready(self):return
 if guide==hydro.LIFT and hydro.ready(self):return
 if include_spring and under.ready(self) and ship.store.tracked_job==Log.Springs.key(id) and ship.store.frontier.springs.value(id) in [1,2]:
  guide="hollow";return
 if not shore.town:return
 var escort:=ward.guide(self,ship.store.tracked_job)
 if escort!="":guide=escort;return
 if Log.Ticket.tracked(id,ship.store.tracked_job)>=0 and guild.ready(self):
  guide="town";return
 if ship.store.tracked_job==Log.Moorings.key(id) and waterfront.phase(self) in [Log.Moorings.EXPECTED,Log.Moorings.LANDED]:
  guide="town";return
 var party=ship.store.frontier.passengers
 if party.goal(party.target)==id and (party.arrived or party.follow==party.target or ship.store.tracked_job==Log.Passengers.key(party.target)):
  guide="town";return
 var production=ship.store.frontier.yards
 if production.aboard() and production.order==id or production.ready(id):
  guide="workshop";return
 var freight=ship.store.frontier.freight
 if freight.bill.is_empty() or freight.bill.source!=id:return
 # Collection and a local return ride share one counter. A regional
 # shipment still needs a walk back to the ship and a jump at the helm.
 var local_ride:bool=floori(float(freight.bill.receiver)/6.)==ship.flight.expedition.region
 guide="town" if not freight.loaded or local_ride else "ship"

func arrival_yaw()->float:
 if guide==hydro.LIFT and hydro.ready(self):
  var bearing:Vector3=shore.spawn-hydro.access
  return atan2(bearing.x,bearing.z)
 if shore.relic:return shore.relic.yaw
 var target:=goal()
 var at:Vector3=shore.marks.get(target,shore.desk if target=="desk" else shore.gate)
 if target in ["town","watch","workshop","hollow",supper.PORCH,harbour.LIFT] or shore.away:at=location(target)
 var facing:=shore.spawn-at
 return atan2(facing.x,facing.z)

func reset_position()->void:
 if shore.coast_life:shore.coast_life.clear()
 close_menu();harbour.drop(self);guild.drop(self);supper.drop(self);hydro.drop(self);waterfront.reset(self);garden.drop(self);Exchange.drop(self);Shops.drop(self);under.drop(self)
 var w=ship.walker
 if shore.relic:shore.relic.cancel(w)
 w.stop_maneuvers();w.velocity=Vector3.ZERO;w.global_position=ORIGIN+shore.spawn
 w.yaw=arrival_yaw();w.pitch=-.1;w.require_neutral=true
 if w.get(&"visual"):w.visual.rotation.y=w.yaw+PI
 w.reset_physics_interpolation()
 ship.prompts.clear_world()

func observed()->bool:
 return recording.accepting and recording.valid(self) and not shore.overlook.active and shore.overlook.progress>=1.

func step(dt:float)->void:
 conversation.tick(self,dt)
 harbour.fade(dt)
 guild.fade(dt)
 elapsed+=dt;decay=maxf(0.,decay-dt);lift_time=maxf(0.,lift_time-dt)
 ship.flight.avionics.world.advance(dt,ship.flight.avionics.sector)
 if panel and panel.working():
  panel.radio.watch()
  return
 if ride:
  ride.step(dt)
  if ride.elapsed>=ride.duration:Lines.arrive(self)
  return
 if shore.coast_life and (supper.inside() or guild.inside() or hydro.inside() or waterfront.busy() or commission.busy()):shore.coast_life.hush()
 if harbour.inside():harbour.tick(self,dt);return
 if guild.inside():guild.tick(self,dt);return
 if supper.inside():supper.tick(self,dt);return
 if hydro.inside():hydro.tick(self,dt);return
 if waterfront.busy():waterfront.motion(self,dt);return
 if under.room:
  shore.stir(ship,dt,ship.walker.camera,under.room)
  under.tick(self,dt,local())
  return
 if descent.applied() and not descent.rising:descent.path.tick()
 if commission.busy():commission.step(self,dt);return
 if film:watch_arrival(dt);return
 if recording.watching:recording.tick(self,dt);return
 if descent.aiming:
  descent.tick(self,dt)
  shore.stir(ship,dt,shore.lens)
  return
 var descending:=not visiting
 if descending:approach()
 if not active:return
 var eye:Camera3D=ship.walker.camera if visiting and portrait_far<=0. else shore.lens
 var at:=local() if visiting else Vector3.INF
 shore.stir(ship,dt,eye,shop,at)
 supper.daylight(self,dt,eye)
 guild.daylight(self)
 if not waterfront.on_deck():platform.tick(self,dt,eye)
 if not shop and not room and not garden.room:waterfront.tick(self,dt,eye)
 if descending:return
 if ward.street:ward.tick(self,dt,at)
 if shore.coast_life:tidal.tick(self,dt)
 if shore.relic and menu.is_empty():shore.relic.tick(dt,ship.walker)
 var cutoff:float=shore.entry.land.radius*3.1 if shore.climate else 154.
 var outside:bool=shore.relic.outside(at) if shore.relic else at.y< -1.12 or at.y>485. or at.length()>cutoff
 if waterfront.on_deck():outside=waterfront.pier.outside(at)
 elif shop:outside=not Shops.tick(self,dt,at)
 elif garden.room:outside=not garden.tick(self,dt,at)
 elif room:outside=not Exchange.tick(self,dt,at)
 if outside:
  reset_position();notify(Descent.t("Back at your ship") if shore.away else t("Back on the landing pad"))
 if contact!="" and nearby()!=contact:close_menu()

func goal()->String:
 if film or not visiting:return ""
 var book=ship.store.frontier
 if harbour.inside() or (guide==harbour.LIFT and harbour.ready(self)):return harbour.goal(self)
 if guild.inside():return guild.goal(self)
 if supper.inside() or (guide==supper.PORCH and supper.ready(self)):return supper.goal(self)
 if hydro.inside() or (guide==hydro.LIFT and hydro.ready(self)):return hydro.goal(self)
 if waterfront.on_deck():return waterfront.goal(self)
 if shore.relic:return "waypoint"
 if under.room:return under.goal(self)
 if shop:return "street" if guide=="street" else "worker"
 if garden.room:return "lift" if guide=="lift" else "garden"
 if room:return "lift" if guide=="lift" else "exchange"
 if entry.kind=="station":
  if garden.waiting(self)>=0:return "desk"
  if book.passengers.aboard() and book.passengers.origin==id:return "ship"
  if book.yards.office==id and (not book.yards.aboard() or book.Yards.tram(book,id,book.yards.order)):return "desk"
  if book.freight.goal()==id:return "desk"
  return "ship" if guide=="ship" or book.towing else "desk"
 if guide in [tidal.SPOT,tidal.HOME]:
  var tide_goal:=tidal.goal(self)
  if tide_goal!="":return tide_goal
 if guide=="hollow" and under.ready(self):return "hollow"
 if guide=="watch" and Observation.ready(self):return "watch"
 if shore.away and guide=="ship":return "ship"
 if guide==ward.GUIDE and ward.walk:return ward.walk.direction(local())
 if level()==2:return guide if guide in ["ship","town","workshop"] else "desk"
 if book.order==id and not book.towing:return "ship"
 var n:int=book.state(id)
 if n==7 and guide=="ship" and book.settlement.filed(id):return "ship"
 if (n&3)==0:
  return "right" if local().distance_squared_to(shore.marks.right)<local().distance_squared_to(shore.marks.left) else "left"
 if not (n&1):return "left"
 if not (n&2):return "right"
 return "desk"

func location(key:String)->Vector3:
 var at:=local()
 if key.begins_with("shift_"):return guild.location(key)
 if key.begins_with("sky_"):return harbour.location(key)
 if key.begins_with("meet_") or (key=="ship" and supper.walking_back(self)):return supper.location(self,key,at)
 if key in [tidal.SPOT,tidal.HOME]:return tidal.location(self,key)
 if key.begins_with("water_"):return hydro.location(key)
 if waterfront.on_deck():return waterfront.location(key)
 if garden.room:return garden.location(at,key)
 if under.room:return under.location(key,at)
 if shop:return shop.position+(shop.gate if key=="street" else shop.desk)
 if room:return room.position+(room.gate if key=="lift" else room.desk)
 if shore.relic:return shore.relic.next_goal(at)
 if shore.away and descent.path.ready():return descent.path.turn(shore,key,at,Traits.current(ship))
 if under.on_bank(self,key,at):return under.apron.turn(shore,key,at,Traits.current(ship))
 if key=="hollow" and under.ready(self):return shore.portal.guide(at)
 if key=="watch":return Observation.route(self)
 if key=="workshop" and shore.town:return Lines.turn(shore.town,at,true,shore.town.threshold.origin,false,true)
 if key=="town":return Lines.turn(shore.town,at,true,shore.town.desk)
 if key=="ship" and shore.away:return shore.gate
 if key=="ship" and guide=="ship" and shore.town:return Lines.turn(shore.town,at,false,shore.gate,true)
 if key=="desk" and guide in ["desk",ward.GUIDE] and shore.town:return Lines.turn(shore.town,at,false,shore.desk)
 return shore.marks.get(key,shore.desk if key=="desk" else shore.gate)

func action_for(key:String)->String:
 if key.begins_with("sky_"):return harbour.label(key)
 if key.begins_with("shift_"):return guild.label(key)
 if key.begins_with("meet_"):return supper.label(key)
 if key in [tidal.SPOT,tidal.HOME]:return tidal.label(key)
 if key.begins_with("water_"):return hydro.label(key)
 if key in ["boat","partner","winch"]:return waterfront.caption(self,key)
 if key=="hollow" or under.room:return under.caption(key)
 if key in ["street","worker","workshop"]:return Shops.caption(self,key)
 if key=="watch":
  if nearby()!="watch":return Observation.t("Lookout")
  return Observation.t("Observe again") if Observation.known(self) else Observation.t("Record the sound")
 if key=="garden":return garden.t("Meet the passenger" if garden.visitor else "Departure garden")
 if key=="exchange":return t("Freight exchange")
 if key=="lift":return t("Lift to the pad")
 if key=="town":
  var trip=ship.flight.expedition
  return t("Village office" if ship.store.frontier.lines(trip.plan,trip.selected).is_empty() else "Tram stop")
 if key=="waypoint":return shore.relic.hint(local())
 if key.begins_with("study/"):return shore.relic.caption(int(key.get_slice("/",1)))
 if key=="ship":return t("Return to helm")
 if key=="desk":
  if entry.kind=="station":return t("Flight office")
  return t(["Survey beacon","Field camp","Trade post"][level()])
 if key in ["left","right"]:
  var i:=0 if key=="left" else 1
  if ship.store.frontier.state(id)&(i+1):return t("Checked")
  if level()==1:return t("Align west relay" if i==0 else "Align east relay")
  return t(Log.SAMPLES[entry.habitat.biome][i])
 return ""

func cue()->String:
 if waterfront.sailing:return "frontier/boat"
 if waterfront.operating:return ""
 if garden.touring:return "frontier/gallery"
 if under.lens:return "frontier/duet"
 if commission.opening:return "frontier/commission"
 if commission.bench:return ""
 if recording.watching:return "frontier/abort_recording"
 if descent.aiming:return ""
 if descent.rising:return "frontier/ascent"
 if ride:return "frontier/tram"
 if film:return "frontier/settlers"
 if not visiting:return "frontier/skip"
 if not menu.is_empty():return ""
 var key:=nearby()
 return "frontier/"+key if key!="" else ""

func use(label:String)->void:
 if not active or label=="" or label!=cue():return
 touch.reset(self)
 ship.prompts.clear_world()
 if waterfront.sailing:waterfront.arrive(self,true);return
 if garden.touring:garden.resume(self);return
 if under.lens:under.resume(self);return
 if commission.opening:commission.finish(self);return
 if recording.watching:recording.drop(self);return
 if ride:Lines.arrive(self);return
 if film:disembark();return
 if descent.rising:descent.depart(self);return
 if not visiting:land();return
 var key:=nearby()
 if key=="ship":
  if descent.applied():descent.takeoff(self)
  else:finish()
  return
 if key.begins_with("sky_"):harbour.use(self,key);return
 if key.begins_with("shift_"):guild.use(self,key);return
 if key.begins_with("meet_"):supper.use(self,key);return
 if key==tidal.SPOT:tidal.observe(self);return
 if key.begins_with("water_"):hydro.use(self,key);return
 if waterfront.on_deck():waterfront.Story.at_rail(self,key);return
 if key=="hollow":under.enter(self);return
 if under.room:
  if key=="exit":under.leave(self)
  else:under.play(self,key)
  return
 if key=="watch":recording.start(self);return
 if key=="workshop":Shops.enter(self);return
 if key=="worker":Shops.counter(self);return
 if key=="street":Shops.leave(self);return
 if garden.room:
  if key=="lift":garden.leave(self)
  elif key=="garden":garden.counter(self)
  return
 if key=="lift":Exchange.leave(self);return
 if key=="exchange":Exchange.open_counter(self);return
 if key in ["desk","town"]:desk_menu(key);return
 if key.begins_with("study/"):
  var site=shore.relic
  var i:=int(key.get_slice("/",1))
  var response:String=site.activate(i,ship.walker,write_study)
  if response!="":notify(response)
  if site.feedback!="":ship.sound.cue(site.feedback,-9.)
  return
 if key in ["left","right"] and ship.store.frontier.state(id)&(1 if key=="left" else 2):
  notify(t("Checked"));return
 commit(key)

func write_study(value:int)->bool:
 return ship.store.frontier.record(ship,id,value)

func trade_counter(where:String)->bool:return entry.kind=="station" and room!=null and where=="exchange"

func trade_rows(book,rows:Array)->void:
 var wait:int=book.waiting(ship,id)
 if wait>0:rows.append(["wait",t("Next shipment in %d s")%wait])
 else:rows.append(["trade",Log.exchange(entry)])

# The radio is available on foot even where there is no trade counter.
# Posting it last keeps seats and story choices independent of menu limits.
func loader_call(rows:Array)->void:
 var order:=Loader.offer(ship.computer,true)
 if not order.is_empty():
  rows.insert(mini(1,rows.size()),["loader_call",order.name+"   ·   "+Log.t("%d cr")%order.pay,order])

func desk_menu(where:="desk")->void:
 var book=ship.store.frontier
 var state:int=book.state(id)
 var rows:=[]
 if entry.kind=="station":
  if book.order>=0:
   if not book.towing:rows.append(["load",t("Collect the launch")+"   ·   "+Log.address(book.order)])
   else:rows.append(["cancel",t("Release launch")])
  else:
   var lead:int=book.discover(ship.flight.expedition)
   if lead>=0:rows.append(["survey",t("Survey %s")%Log.address(lead),lead])
   else:notify(t("On an uninhabited island, check both survey stakes. Then request a launch at the beacon."))
  Lines.options(self,rows,where)
  var down:=["enter_lift",t("Lift to the exchange")]
  if book.freight.goal()==id or (book.yards.office==id and not book.yards.aboard()):rows.push_front(down)
  else:rows.append(down)
 elif level()==2:
  if where=="town":Lines.options(self,rows,where)
  trade_rows(book,rows)
  if where=="desk":Lines.options(self,rows,where)
  if shore.town:rows.append(["guide_workshop",Shops.t("Find the workshop")])
 elif state>=4:
  if state<7:notify(t("Align both relays"))
 elif state<3:
  notify(t("Check both survey stakes"))
  loader_call(rows)
  if not rows.is_empty():
   rows.append(["close",t("Back")]);open_menu(rows,where)
  return
 elif book.order==id:
  if book.towing:rows.append(["land",t("Welcome the settlers")])
  else:
   rows.append(["cancel",t("Release launch")])
   notify(t("Dock at any station, then choose “Collect the launch” in your journal."))
 elif book.launches:LaunchDesk.openings(self,rows)
 else:
  if book.order<0:rows.append(["request",t("Escort the launch for free")])
  else:notify(t("The launch is bound for %s")%Log.address(book.order))
  rows.append(["charter",Log.price(id)])
 LaunchDesk.attach(book,rows)
 book.freight.rows(self,rows,where)
 platform.rows(self,rows,where)
 if entry.kind=="station" and where=="desk":garden.offer(self,rows)
 if hydro.ready(self) and rows.size()<8:rows.append(["water_show",hydro.caption()])
 if where=="desk" and entry.kind=="station":harbour.routes(self,rows)
 if where=="desk" and rows.size()<8:tidal.options(self,rows)
 if where=="town" and rows.size()<8:supper.routes(self,rows)
 if where=="town":guild.routes(self,rows,true)
 SettlementDesk.attach(self,rows,where)
 harbour.terminal_rows(self,rows,where)
 ward.rows(self,rows,where)
 loader_call(rows)
 rows.append(["close",t("Back")])
 open_menu(rows,where)

func open_menu(rows:Array,location:="",speak:=true)->void:
 touch.reset(self)
 menu_stamp+=1
 menu=rows;cursor=0;contact=location;confirm=false
 conversation.dismiss()
 if speak:conversation.greet(self)
 ship.walker.stop_maneuvers();ship.walker.walking=false;ship.walker.stationary=true
 ship.prompts.clear_world();ship.prompts.actions([])
 if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 panel.queue_redraw()

func close_menu()->void:
 if panel and panel.working():panel.radio.clear()
 ward.dismiss()
 if contact==tidal.SPOT:tidal.leave()
 if harbour.inside():harbour.shut(self)
 if guild.inside():guild.shut()
 if hydro.inside():hydro.shut()
 conversation.dismiss()
 platform.leave(self)
 if portrait_far>0.:Shops.release_portrait(self)
 if not menu.is_empty():
  ship.walker.stationary=shore.relic!=null and shore.relic.riding
  ship.walker.walking=true;ship.walker.require_neutral=true
  ship._capture_gameplay()
 contact="";menu=[];cursor=0;confirm=false
 if panel:panel.reset()

func choose(index:int)->void:
 if index<0 or index>=menu.size():return
 var item:Array=menu[index]
 var action:String=item[0]
 if action=="close" and ward.back(self):return
 if action=="close":close_menu();return
 if action=="loader_call":
  if contact!="" and nearby()!=contact:close_menu();return
  panel.call_loader(item[2]);return
 if action.begins_with("ward_"):ward.choose(self,item);return
 if action in ["garden_request","garden_withdraw","garden_directions"]:platform.Desk.choose(self,item);return
 if action.begins_with("sky_"):harbour.Desk.choose(self,harbour,item);return
 if action.begins_with("shift_"):guild.Desk.choose(self,guild,item);return
 if action.begins_with("meal_"):supper.Speech.choose(self,supper,item);return
 if action.begins_with("tide_"):tidal.choice(self,item);return
 if action.begins_with("water_"):hydro.Story.choose(self,hydro,item);return
 if action.begins_with("garden_"):garden.choose(self,item);return
 if action.begins_with("quay_"):waterfront.choose(self,item);return
 if action.begins_with("guest_"):platform.choose(self,item);return
 if action.begins_with("kit_") or action=="workshop_trade":Shops.choose(self,item);return
 if action=="leave":finish();return
 if action=="recover":reset_position();return
 if under.room:
  under.select(self,action);return
 if action=="guide_hollow" and under.ready(self):
  close_menu();guide="hollow";notify(under.t("Entrance to the cavern"))
  return
 if action=="guide_workshop" and shore.town and not shop:Shops.guide(self,"workshop");return
 if action=="guide_street" and shop:Shops.guide(self,"street");return
 if action=="guide_worker" and shop:Shops.guide(self,"worker");return
 if action=="street" and shop:Shops.leave(self);return
 if action=="guide_watch" and Observation.ready(self):
  close_menu()
  if guide=="watch":guide="";freight_direction()
  else:guide="watch";notify(Observation.title(self))
  return
 if action=="choose_site" and descent.can_pick(self):descent.open(self);return
 if action=="return_pad" and descent.near_ship(self):descent.return_to_pad(self);return
 if action=="guide_ship" and shore.away:
  close_menu();guide="ship";notify(Descent.t("Your ship"));return
 if action=="next":
  var f=ship.flight
  finish();f.expedition.cycle(f);return
 if contact not in ["desk","town","exchange"] or nearby()!=contact:close_menu();return
 if action=="settlement":
  if Log.Settlement.present(ship.store.frontier,ship,id):SettlementDesk.open(self)
  else:close_menu()
  return
 if action=="enter_lift":Exchange.enter(self);return
 if action=="exit_sign":
  close_menu();guide="lift";notify(action_for(guide));return
 if action=="tram":Lines.destinations(self);return
 if action=="ride":Lines.board(self,item[2]);return
 if action=="wait":
  close_menu();notify(t("Next shipment in %d s")%ship.store.frontier.waiting(ship,id));return
 if action in ["village","quay"]:
  guide="town" if action=="village" else "desk"
  close_menu();notify(action_for(guide));return
 if action=="explore":
  var f=ship.flight
  var slot:int=item[2]
  if ship.store.frontier.available(ship) and not ship.store.frontier.towing and f.expedition.plan.echoes[slot].kind=="island":
   finish();f.expedition.choose(f,slot)
  else:close_menu()
  return
 if action=="survey":
  if ship.store.frontier.mark(ship,item[2],true):notify(t("Open the atlas at the helm"))
  else:notify(t("Save failed. Nothing changed."))
  close_menu();return
 var refusal:=Log.Settlement.why(ship.flight.avionics.world,action)
 if refusal!="":
  notify(refusal);ship.sound.cue("warn",-12.);return
 if item.size()>2 and item[2] is Dictionary and item[2].has("settlement_hint") and not item[2].funded:
  notify(item[2].settlement_hint);ship.sound.cue("warn",-12.);return
 if action=="consign" and (not item[2].funded or Log.Freight.needs_fuel(self,item[2])):
  notify(ship.store.frontier.freight.counter_hint(self,item[2]))
  ship.sound.cue("warn",-12.)
  return
 if action in ["escort","charter"] and item.size()>2 and not item[2].funded:
  notify(LaunchDesk.reason(item[2]));ship.sound.cue("warn",-12.);return
 # Ordinary freight has already been described on the counter. A speech
 # reply with no inspector must still show the specific order first.
 var unseen:bool=action=="consign" and conversation.active()
 if (action in Log.Settlement.ACTIONS or action in ["escort","charter","trade","cancel","decline","return_case"] or unseen) and not confirm:
  # Put the non-spending choice first. A repeated input must do nothing.
  if action=="consign" and item[2].get("funded",false):
   item=["consign",Log.Freight.rate_text("Accept freight · +%d cr")%item[2].fee,item[2]]
  menu=[["close",t("Back")],item];cursor=0;confirm=true
  notify(t("Confirm the exchange") if action=="trade" else t("Confirm your choice"))
  panel.reset();return
 close_menu()
 if action in ["consign","collect","return_case","unload","decline"]:
  var book=ship.store.frontier
  var err:String=book.freight.change(ship,action,item[2])
  if err!="":
   notify(err);ship.sound.cue("warn",-12.);return
  if room:guide="lift"
  elif action=="return_case":guide="desk"
  else:freight_direction()
  if action=="unload":notify(book.Freight.t("Delivered  ·  +%d cr")%item[2].fee)
  elif action in ["decline","return_case"]:notify(book.Freight.t("Freight order closed"))
  else:notify(book.freight.tip(book,book.freight.bill,book.freight.loaded))
  ship.sound.cue(book.Freight.sound(action,book.freight.loaded),-7.)
  return
 var shown:Dictionary={}
 if (action in Log.Settlement.ACTIONS or action in ["charter","request","escort","load","land","cancel"]) and item.size()>2 and item[2] is Dictionary:
  shown=item[2]
 commit(action,shown)

func commit(action:String,shown:Dictionary={})->void:
 var book=ship.store.frontier
 var target:int=book.order if action in ["load","cancel"] else id
 var previous:=level()
 var error:String=book.change(ship,target,action,shown)
 if error!="":
  notify(error);ship.sound.cue("warn",-12.,.9);return
 if action in Log.Settlement.ACTIONS:
  if action=="resettle":guide="desk"
  if action=="relay_report":guide="ship"
  notify(SettlementDesk.result(book,action,shown));ship.sound.cue("freight",-7.)
  return
 if room and action=="trade":guide="lift"
 if action in ["left","right"]:
  shore.pad.set_state(book.state(id))
  ship.sound.cue("spinner" if previous==1 else "relay",-9.,1. if action=="left" else 1.09)
  notify(action_for(goal()));return
 if action in ["charter","land"]:
  welcome(action=="charter");return
 if previous!=level():
  shore.rebuild(book,id,ship.art)
  supper.attach(self)
  guild.attach(self)
  reset_position()
 shore.launch(book.towing)
 platform.refresh(self)
 var copy:={"request":"Dock at any station, then choose “Collect the launch” in your journal.",
  "load":"The crew covers one jump to the island’s region.","cancel":"Launch released",
  "connect":"Freight line open","trade":"Exchange complete"}
 if action=="load" and book.launches:notify(LaunchDesk.load_note(book))
 elif action=="escort":notify(t(copy.request))
 else:notify(t(copy[action]))
 match action:
  "escort":ship.sound.cue("pier_waybill",-7.)
  "cancel":ship.sound.cue("pier_retract",-9.)
  "trade","connect":ship.sound.cue("freight",-7.)
  "load":ship.sound.cue("moor",-7.)
  _:ship.sound.cue("clear",-10.,.89)

func notify(line:String)->void:
 message=line;decay=5.4

func abort_contacts()->void:
 conversation.silence()
 harbour.abort(self)
 waterfront.abort()
 touch.reset(self)
 descent.abort_pointer()
 if ship:ship.prompts.cancel_pointer()
 if panel:panel.reset()
 commission.pointer=-1;commission.axis=0

func input(event:InputEvent)->void:
 if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION:return
 if event is InputEventScreenTouch or event is InputEventScreenDrag:
  if event.index<0 or event.device==InputEvent.DEVICE_ID_EMULATION:return
  if not event.position.is_finite():abort_contacts();return
 if panel and panel.working():panel.radio.radio_input(event);return
 if waterfront.operating:waterfront.drive.handle(panel,event);return
 if commission.bench:commission.input(self,event);return
 if recording.watching:recording.steer(self,event);return
 if not menu.is_empty():
  # A remapped mouse button must not choose the focused row on press.
  if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
   panel.pointer(event);return
  if event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel_ship") or event.is_action_pressed("quick_ship"):
   if ward.back(self):return
   if not tidal.cancel(self):close_menu()
   return
  if hydro.inside() and hydro.arrow(self,event):return
  if panel.dialogue_visible() and (event.is_action_pressed("ui_up",true) or event.is_action_pressed("ui_down",true) or event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true)):
   panel.reset()
   cursor=conversation.move(cursor,panel.reply_count(),event)
   return
  if event.is_action_pressed("ui_up",true):cursor=posmod(cursor-1,menu.size());return
  if event.is_action_pressed("ui_down",true):cursor=posmod(cursor+1,menu.size());return
  if event.is_action_pressed("field_interact") or event.is_action_pressed("ui_accept"):
   panel.reset()
   if panel.dialogue_visible() and conversation.consume(ship.preferences.values):return
   choose(cursor);return
  return
 if descent.aiming:
  Finder.pressed(self,event);return
 if not visiting and descent.can_pick(self) and Finder.pressed(self,event):return
 if touch.prompt(ship.prompts,event):return
 if touch.apply(self,event):return
 if event.is_action_pressed("field_interact"):use(cue());return
 if waterfront.sailing or film or not visiting or commission.opening or under.lens or garden.touring:return
 if event.is_action_pressed("quick_ship"):quick();return
 if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  ship.walker.mouse_look(event.screen_relative)
 if event is InputEventJoypadButton:ship.foot.movement(ship.walker,event.button_index,event.pressed)

func quick()->void:
 if waterfront.busy():return
 if waterfront.on_deck():waterfront.options(self);return
 if under.lens or garden.touring:return
 if harbour.inside():harbour.options(self);return
 if guild.inside():guild.options(self);return
 if supper.inside():supper.options(self);return
 if hydro.inside():hydro.options(self);return
 if garden.room:garden.options(self);return
 if under.room:under.options(self);return
 if shop:
  open_menu([["guide_worker",Shops.t("Find the workbench")],["street",Shops.t("Back to the street")],
   ["recover",Descent.t("Back to ship") if shore.away else t("Back to pad")],["leave",t("Return to helm")],["close",t("Back")]])
  return
 var choices:=[["recover",Descent.t("Back to ship") if shore.away else t("Back to pad")],["leave",t("Return to helm")],["next",t("Next signal")]]
 if descent.can_pick(self):choices.append(["choose_site",Descent.t("Choose a landing site")])
 if shore.away:choices.append(["guide_ship",Descent.t("Show my ship")])
 if descent.near_ship(self):choices.append(["return_pad",Descent.t("Fly back to the pad")])
 if shore.town:choices.append(["guide_workshop",Shops.t("Find the workshop")])
 if Observation.ready(self):
  choices.append(["guide_watch",Observation.t("Hide lookout") if guide=="watch" else Observation.t("Find the lookout")])
 if under.ready(self):choices.append(["guide_hollow",under.t("Find the cavern")])
 if hydro.ready(self) and choices.size()<8:choices.insert(1,["water_show",hydro.caption()])
 if entry.kind=="station":harbour.routes(self,choices)
 guild.routes(self,choices,false)
 tidal.options(self,choices)
 supper.routes(self,choices)
 loader_call(choices)
 choices.append(["close",t("Back")])
 open_menu(choices)
 return

func present()->void:
 panel.queue_redraw()
 if not menu.is_empty() or descent.aiming or commission.bench:return
 var p=ship.prompts
 if waterfront.operating:return
 if waterfront.sailing:p.show_focus(cue(),t("Skip the ride"),"field_interact");return
 if garden.touring or under.lens:p.show_focus(cue(),under.t("Skip view"),"field_interact");return
 if commission.opening:p.show_focus(cue(),Shops.Ledger.t("Skip opening"),"field_interact");return
 if recording.watching:p.show_focus(cue(),Observation.t("Stop watching"),"field_interact");return
 if descent.rising:p.show_focus(cue(),Descent.t("Skip takeoff"),"field_interact");return
 if film:
  p.show_focus(cue(),t("Skip arrival"),"field_interact");return
 if visiting:
  # The strip itself accepts taps on this shore. Leave the shared ship
  # shortcuts alone and only show their binding to a keyboard or controller.
  if p.touch:p.actions([[[],t("Landing options")]])
  else:p.actions([["quick_ship",t("Landing options")]])
 var tag:=cue()
 if tag=="":p.clear_world()
 else:p.show_focus(tag,action_for(nearby()) if visiting else t("Skip the ride" if ride else "Skip approach"),"field_interact")
