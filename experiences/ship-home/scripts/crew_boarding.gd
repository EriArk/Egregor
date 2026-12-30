# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Cabin coordinates stay fixed while the sky and dock move around the crew.
## Never load a foreign profile, replace personal rows, or write a guest's berth.
const Wire=preload("res://addons/avatar/world_session.gd")
const Dock=preload("dock_access.gd")
const Visitors=preload("res://scripts/crew_visitors.gd")
const Language=preload("game_language.gd")
enum {ABSENT, CABIN, LOCK, SHORE, REQUEST}
const Activity=preload("res://scripts/crew_activity.gd")
var activity=Activity.new()
var field=preload("res://scripts/crew_expedition.gd").new()
var visitors=Visitors.new()
var crew
var h
var net
var guest:=false
var waiting:=false
var wait_until:=0
var transfer_until:=0
var pending_exit:=0
var parked:={}
var ashore:=[]
var docked:=false
var epoch:=""
var visit:={}
var layout:Node3D
var current_plan:=[]
var plan_ready:=false
var next_detail:=0
var details:={}

func setup(owner):
 crew=owner;h=crew.ship;net=crew.net
 add_child(visitors);visitors.setup(self);field.setup(self)
 h.walker.performed.connect(activity.event)
 h.walker.shield_pulse.connect(func():activity.event(&"shield"))
 h.walker.suit_impact.connect(func():activity.event(&"hurt"))
 net.records.received.connect(_receive_detail)
 h.flight.crew_interlock=launch_blocker

# Profile.bind checks the personal ledger against the yard. Only handover
# publishes graduation. A later fleet change need not retain the training hull.
func personal_ship()->bool:
 var p=h.day.pilot
 if not p:return not h.get("staged_start") and not h.store.get("pilot")
 return p.course.graduated and h.day.ready() and h.flight.hull_type==h.store.model

func unavailable()->bool:
 if net.legacy:return true
 if crew.captain or not crew.group:return not personal_ship()
 return not crew.telemetry.is_empty() and not crew.telemetry.has("vessel")

func access_notice()->String:
 if net.legacy:return Language.t("This connection doesn’t support boarding.","crew-access")
 return Language.t("The crew can board once the captain has a ship of their own.","crew-access")

func cancel_on_loss():
 if waiting:decline(Language.t("Crew link lost. Boarding cancelled.","crew-access"))

func decline(reason:String):
 if guest:return_home(reason)
 elif waiting:
  waiting=false;wait_until=0;transfer_until=0
  h.notify(reason)

func ready_to_board()->String:
 if not crew.group or crew.captain:return Language.t("Only guests can board the captain’s ship.","crew-access")
 if unavailable():return access_notice()
 if guest:return ""
 if h.day.in_school() and not h.day.can_board():return h.day.pilot.course.current().hint
 if h.outside or h.riding or h.walker.seated or h.walker.helm_transfer.active or h.fighter.active or h.eva.active or h.rover.driving or h.flight.mode!=h.flight.Mode.BERTH:
  return Language.t("Land your ship and stand in the cabin to board.","crew-access")
 if h.flight.remote_helm or h.transit_locked or h.editing or h.fitting.active or h.computer.visible or h.fabricator.visible or h.store.shore_berth>=0 or h.store.recall or h.flight.avionics.world.passage:
  return Language.t("Finish what you’re doing before you board.","crew-access")
 return ""

func request_board(transfer:=false)->String:
 transfer_until=0
 var reason=ready_to_board()
 if reason or guest:
  waiting=false;wait_until=0
  return reason
 # Joining an existing crew can also need a new offer, the transport's
 # 45-second handshake and the captain's first vessel snapshot.
 var connecting=transfer or not net.linked or not crew.telemetry.has("vessel")
 waiting=true;wait_until=Time.get_ticks_msec()+(60000 if connecting else 30000)
 return ""

func _embark():
 if guest or not waiting:return
 var reason=ready_to_board()
 if reason:decline(reason);return
 if not net.admitted or net.releasing or not net.linked or not crew.telemetry.has("vessel") \
   or not net.last_snapshot or Time.get_ticks_msec()-net.last_snapshot>Wire.SILENCE_MS:return
 var approved:=Dock.binding(self)
 if approved.is_empty():return
 visit=approved
 var f=h.flight
 h._close_quick();crew.leave();h._end_leisure()
 h.remember_voyage()
 parked={"shields":f.avionics.shield_by_region.duplicate(),"recovery":f.avionics.recovery_by_region.duplicate(),"clock":f.avionics.orbit_time,"berth":f.berth,"sector":f.avionics.sector,"location":f.location,"basis":f.attitude,
  "position":h.walker.position,"lift":h.studio.lift.position.y,"exit":h.studio.exit_lift.position.y,
  "yaw":h.walker.yaw,"pitch":h.walker.pitch}
 # The captain's encounters are transient, even if our next role is captain.
 var a=f.avionics
 parked.watch=a.watch;parked.raid=a.raid;parked.retaliation=a.retaliation
 parked.lock_id=a.lock_id;parked.seeker=a.seeker
 a.watch=preload("encounter_watch.gd").new();a.raid=a.Snare.new()
 guest=true;waiting=false;wait_until=0;epoch=net.generation
 h.computer.captain_freight.park_for_visit()
 h.furnishings.hide();h.furnishings.process_mode=Node.PROCESS_MODE_DISABLED
 h.passengers.hide()
 layout=Node3D.new();h.cabin.add_child(layout)
 plan_ready=false;h.studio.lift.position.y=0;h.studio.set_exit_height(h.Art.LOWER_Y)
 h.walker.stop_maneuvers();h.walker.yaw=0.;h.walker.pitch=-.12
 _follow(1.)
 _furnish()
 var landing=[Vector3(-.8,.09,-.5),Vector3(.82,.09,-.5),Vector3(0,.09,.62),Vector3(0,.09,-1.48)]
 for i in landing.size():
  var at=landing[posmod(net.members.keys().find(net.visit)-1+i,landing.size())]
  if h.walker.can_stand(at):h.walker.position=at;break
 h.walker.reset_physics_interpolation()
 h.notify(Language.t("Aboard with %s · Return via Field link → Crew","crew-access")%str(net.members.get(net.host,Language.t("Captain","online"))))

func return_home(reason:="",temporary:=false):
 if not temporary:transfer_until=0
 elif guest:transfer_until=Time.get_ticks_msec()+45000
 waiting=false;wait_until=0;pending_exit=0
 if not guest:return
 h.bay.detach_peer()
 crew.leave();h._end_leisure();h._close_quick()
 if h.computer.visible:h.computer.close()
 if h.mine.active:h.mine.close()
 if h.garden.active:h.garden.close()
 if h.survey.visible:h.survey.close()
 if h.fishing.phase!=h.fishing.Phase.AWAY:h.fishing.close()
 if h.lift_passage.active:h.lift_passage.abort(h)
 if h.riding:
  h.riding=false;h.ride_platform=null;h.walker.stationary=false
 h.lift_shutter.hide()
 if h.outside:h._outside(false)
 else:h._set_ship_view(false)
 field.reset()
 epoch="";visit={};docked=false
 h.show_hull(h.store.model)
 visitors.clear()
 if is_instance_valid(layout):
  h.cabin.remove_child(layout);layout.queue_free()
 current_plan=[];plan_ready=false
 h.furnishings.process_mode=Node.PROCESS_MODE_INHERIT;h.furnishings.show();h.passengers.show()
 h.studio.lift.position.y=parked.lift;h.studio.set_exit_height(parked.exit)
 var f=h.flight
 f.avionics.sky.reset();f.traffic.clear_pilots()
 f.avionics.shield_by_region=parked.shields;f.avionics.recovery_by_region=parked.recovery;f.avionics.orbit_time=parked.clock
 f.avionics.watch=parked.watch;f.avionics.raid=parked.raid;f.avionics.retaliation=parked.retaliation
 f.avionics.lock_id=parked.lock_id;f.avionics.seeker=parked.seeker
 f.berth=parked.berth;f.avionics.sector=parked.sector
 f.location=parked.location;f.attitude=parked.basis;f.sync_view()
 h.walker.stop_maneuvers();h.walker.position=parked.position
 h.walker.yaw=parked.yaw;h.walker.pitch=parked.pitch;h.walker.require_neutral=true
 h.walker.reset_physics_interpolation();parked={};guest=false
 if reason:h.notify(reason)

func reset(temporary:=false):
 cancel_on_loss()
 return_home(Language.t("Crew link closed. You’re back on your ship.","crew-access"),temporary)
 ashore=[];details.clear();visitors.clear();field.reset();activity.until=0

func sample()->Array:
 if not crew.captain and not guest:return [ABSENT]
 var w=h.walker
 if h.eva.active or h.fold_space or h.rover.driving:return [ABSENT]
 var zone=CABIN
 if h.riding and h.ride_platform==h.studio.exit_lift:zone=LOCK
 elif h.outside:
  if h.visit_berth()!=h.flight.berth:return [ABSENT]
  zone=SHORE
 elif pending_exit:zone=REQUEST
 if crew.captain and zone!=SHORE and not personal_ship():return [ABSENT]
 var p:Vector3=w.position
 var yaw:float=w.visual.rotation.y if is_instance_valid(w.visual) else w.yaw
 var sitting=0
 if w.seated and not w.helm_transfer.active:sitting=1
 elif crew.seat in [1,2]:sitting=crew.seat+1
 elif is_instance_valid(h.leisure):
  sitting=4;p=h.leisure.global_position
  if w.resting_in_bed:
   var axis=h.leisure.global_basis.x
   yaw=atan2(axis.x,axis.z)
  elif w.transfer.active:
   yaw=(w.global_basis*w.transfer.goal.basis).orthonormalized().get_euler().y
  else:yaw=w.visual.global_rotation.y
 var body=[zone,snappedf(p.x,.005),snappedf(p.y,.005),snappedf(p.z,.005),int(not w.is_on_floor() and not w.helm_transfer.active and not w.lift_view),snappedf(wrapf(yaw,-PI,PI),.005),
  snappedf(minf(w.motor.surface_speed,24.),.05),sitting,h.flight.berth,activity.capture(h,yaw)]
 if zone==SHORE and field.active():body.append(field.report())
 return body

func valid(p)->bool:
 if Wire.numbers(p,1,0):return true
 if not p is Array or p.size() not in [9,10,11] or not Wire.numbers(p.slice(0,9),9,8192):return false
 if p.size()>=10 and not Activity.valid(p[9]):return false
 if p.size()==11 and (p[0]!=SHORE or not field.valid(p[10])):return false
 for i in [0,4,7,8]:
  if p[i]!=int(p[i]):return false
 if p[0]<CABIN or p[0]>REQUEST or p[7]<0 or p[7]>4 or p[8]<0 or p[8]>=h.flight.BERTHS.size():return false
 if p[4]<0 or p[4]>1 or absf(p[5])>TAU or p[6]<0 or p[6]>24:return false
 if p[0]!=SHORE and Vector3(p[1],p[2],p[3]).length()>22:return false
 return absf(p[2])<300

func vessel()->Array:
 var f=h.flight
 var p:Vector3=f.location-f.Regions.ORIGINS[f.avionics.sector]
 var q:Quaternion=f.attitude.get_rotation_quaternion()
 var moored=f.mode==f.Mode.BERTH and not f.remote_helm and not h.store.recall and not f.avionics.world.passage
 return [int(moored),f.berth,p.x,p.y,p.z,q.x,q.y,q.z,q.w]

func valid_vessel(state:Dictionary)->bool:
 var v=state.get("vessel")
 if not Wire.numbers(v,9,100000) or (v[0]!=0 and v[0]!=1) or v[1]!=int(v[1]):return false
 if v[1]<0 or v[1]>=h.flight.BERTHS.size() or int(state.sector)!=state.sector:return false
 if absf(Quaternion(v[5],v[6],v[7],v[8]).length_squared()-1.)>.01:return false
 if not state.get("ashore") is Array or state.ashore.size()>3:return false
 for id in state.ashore:
  if not id is String or id.length()!=36:return false
 if v[0]:
  var f=h.flight
  var site=int(v[1])
  var contact=f.Regions.CONTACTS[f.Regions.BERTH_CONTACT[site]]
  if contact.sector!=state.sector or not f.dock_basis(site).is_equal_approx(Basis(Quaternion(v[5],v[6],v[7],v[8]).normalized())):return false
  var off=Vector3(v[2],v[3],v[4])+f.Regions.ORIGINS[int(state.sector)]-f.BERTHS[site]
  if off.length()>.15 and not (site==1 and off.distance_to(f.coast.MEADOW_PAD)<.15):return false
 return true

func _follow(dt:float):
 var f=h.flight
 var data=crew.telemetry
 var v=data.vessel
 var at:Vector3=f.Regions.ORIGINS[int(data.sector)]+Vector3(v[2],v[3],v[4])
 var q=Quaternion(v[5],v[6],v[7],v[8]).normalized()
 var snap=v[0] or f.avionics.sector!=int(data.sector) or at.distance_to(f.location)>180 or dt>=1.
 var weight=1. if snap else 1.-exp(-dt*13.)
 f.location=f.location.lerp(at,weight);f.attitude=f.attitude.slerp(Basis(q),weight).orthonormalized()
 f.avionics.sector=int(data.sector);f.berth=int(v[1]);docked=bool(v[0])
 if data.has("space"):f.avionics.sky.aboard(data.space,net.checkpoint)
 f.sync_view()

func launch_blocker()->String:
 if guest:return Language.t("Captain has the helm","crew-access")
 if ashore:return Language.t("Waiting for crew at the landing · %d","crew-access")%ashore.size()
 return ""

func request_exit():
 if h.outside:h._ride(h.studio.exit_lift,h.Art.LOWER_Y);return
 if not docked:h.notify(Language.t("Wait for the captain to land.","crew-access"));return
 if not pending_exit:
  pending_exit=Time.get_ticks_msec()+4000;h.notify(Language.t("Calling the lift…","crew-access"))

func _clearance():
 ashore=[]
 if vessel()[0]==0:return
 for id in net.poses:
  var p=net.poses[id]
  if p.size()==14 and int(p[13][0]) in [LOCK,SHORE,REQUEST] and int(p[13][8])==h.flight.berth:
   ashore.append(id)

func step(dt:float):
 if not crew.group:return
 var now=Time.get_ticks_msec()
 if crew.captain:
  if not personal_ship():
   ashore=[]
   if field.site>=0:field.reset()
   if visitors.actors:visitors.clear()
   return
  if net.is_host() and net.admitted:_clearance()
  else:ashore=[]
 elif (waiting or guest) and unavailable():
  decline(access_notice());return
 elif guest:
  if not net.admitted or net.releasing or epoch!=net.generation or visit!=Dock.binding(self) or now-net.last_snapshot>Wire.SILENCE_MS or not crew.telemetry.has("vessel"):
   return_home(Language.t("Crew link lost. You’re back on your ship.","crew-access"),true);return
  if (h.outside or h.riding and h.ride_platform==h.studio.exit_lift) and (not crew.telemetry.vessel[0] or h.flight.berth!=crew.telemetry.vessel[1]):
   return_home(Language.t("The captain has departed. You’re back on your ship.","crew-access"));return
  _follow(dt)
  if pending_exit:
   if not docked or now>pending_exit or h._station()!="dock_lift":
    pending_exit=0;h.notify(Language.t("Lift request cancelled.","crew-access"))
   elif net.visit in crew.telemetry.ashore:
    pending_exit=0;h.notify(Language.t("Cleared to go down.","crew-access"));h._ride(h.studio.exit_lift,h.flight.GROUND_Y)
 elif waiting and now>wait_until:
  decline(Language.t("Boarding timed out. Try again in Crew.","crew-access"))
 elif waiting and net.linked and crew.telemetry.has("vessel") and not h.paused:
  _embark()
 field.step()
 if now>=next_detail:
  next_detail=now+450;_exchange_details()
 if guest or crew.captain:visitors.step(dt)

# Reliable records carry the public avatar recipe and ordinary furniture only on change.
# The sender is bound to the authenticated link. No local picture IDs or asset paths.
func _plan()->Array:
 var result=[]
 for r in h.rows:
  if r.item in ["poster","picture-frame"]:continue
  var n=h.Store.surface_normal(r)
  result.append([h.Art.ITEMS.find(r.item),r.x,r.get("y",0),r.z,r.angle,n.x,n.y,n.z])
 return result

func _valid_plan(rows)->bool:
 if not rows is Array or rows.size()>h.Store.MAX_ITEMS:return false
 for r in rows:
  if not Wire.numbers(r,8,16) or int(r[0])!=r[0] or r[0]<0 or r[0]>=h.Art.ITEMS.size():return false
  if h.Art.ITEMS[int(r[0])] in ["poster","picture-frame"]:return false
  if absf(r[4])>TAU*2 or not h.Store.valid_position(Vector3(r[1],r[2],r[3])):return false
  if absf(Vector3(r[5],r[6],r[7]).length_squared()-1.)>.003:return false
 return true

func _furnish():
 if not guest or visit.is_empty() or visit!=Dock.binding(self):return
 h.show_hull(visit.hull)
 var rows=details[net.host].layout
 if plan_ready and rows==current_plan:return
 current_plan=rows;plan_ready=true
 for obj in layout.get_children():
  layout.remove_child(obj);obj.queue_free()
 for r in rows:
  var model=h.art.furniture(h.Art.ITEMS[int(r[0])],true)
  model.transform=Transform3D(h.Art.mount_basis(Vector3(r[5],r[6],r[7]).normalized(),r[4]),Vector3(r[1],r[2],r[3]))
  layout.add_child(model)

func _receive_detail(peer:String,packet:Dictionary):
 visitors.receive_detail(peer,packet)

func _exchange_details():
 if crew.captain!=net.is_host():return
 if crew.captain and not personal_ship():return
 if guest:_furnish()
 visitors.exchange(guest or crew.captain)
