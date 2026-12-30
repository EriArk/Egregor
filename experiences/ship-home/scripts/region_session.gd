# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Shared public space only. The walkable cabin, saves and helm stay with the captain.
const Session=preload("res://addons/avatar/world_session.gd")
const Regions=preload("res://scripts/egregore_regions.gd")
const Bloom=preload("res://scripts/crown_bloom.gd")
var sky=preload("shared_space.gd").new()
var shore=preload("shared_shore.gd").new()
var garden:=Bloom.new()
var room:=""
var actor:="solo"
var people=preload("res://scripts/crew_visitors.gd").new()
var send_at:=0
var _waiting_for_arrival:=false
var link:=Session.new()
var ship
var flight
var sector:=-1
var visitors:Dictionary=people.actors
var mode:="Public"
var ready_for_world:=false
var display:=""
var friends_wait:=""

func setup(home) -> void:
 ship=home
 flight=home.flight
 process_mode=Node.PROCESS_MODE_ALWAYS
 link.app_id="art.abysstail.octofox.regions"
 link.capture_pose=_pose
 link.valid_pose=_valid
 link.capture_visual=_visual
 link.valid_visual=_valid_visual
 people.h=ship;people.net=link;add_child(people);people.bind_client()
 link.records.received.connect(people.receive_detail)
 link.generation_ended.connect(_remove_all)
 link.capture_world=_snapshot
 link.restore_world=_restore
 link.can_encounter=_can_encounter
 add_child(link)
 shore.setup(ship);sky.bind(self)

# Move only during ordinary, uninterrupted public flight. Never discard a
# running island encounter, a guest's boarding request or a crew's escort.
func _can_encounter() -> bool:
 if not ship or ship.closing or ship.paused or ship.outside or mode!="Public":return false
 if flight.mode!=flight.Mode.FLYING or flight.remote_helm or flight.expedition.away():return false
 if ship.crew.group or ship.crew.bridge.guest or ship.eva.active or ship.fighter.active:return false
 if ship.comms.invitations.queued or ship.comms.invitations.directory.roster:return false
 var a=flight.avionics
 if a.transit>0 or a.charge>0 or a.incoming>0 or a.shield_delay>0:return false
 return a.hostile_id<0 or a.range_to(a.hostile_id)>850

func _process(dt:float) -> void:
 if not ship or ship.closing:return
 var client=ship.avatar_client
 var enabled:bool=client.world_capable and client.boarding_authorized and not ship.profile.is_empty() and client.profile_id==ship.profile and not client.dispatch_player.is_empty()
 var next_sector:int=flight.avionics.sector
 var berth:int=ship.visit_berth() if enabled and ship.outside else -1
 if berth>=0:
  next_sector=Regions.CONTACTS[Regions.BERTH_CONTACT[berth]].sector
 var requested:String=ship.preferences.values.get("World", "Public")
 if not enabled or ship.clan_visit or flight.expedition.away() or ship.harbour.active or flight.remote_helm or ship.crew.bridge.guest or ship.crew.bridge.field.site>=0:requested="Solo"
 if OS.has_environment("EGREGORE_TITLE"):
  var comms=ship.comms.link
  friends_wait=comms.access.reason(comms,requested=="Friends")
  if friends_wait:requested="Solo"
 if enabled!=ready_for_world or next_sector!=sector or mode!=requested or (enabled and requested!="Solo" and client.dispatch_player!=link.account):
  ready_for_world=enabled
  sector=next_sector
  mode=requested
  link.select_world("egregore."+str(sector),mode,client.endpoint_override,client.dispatch_player)
  flight.traffic.session_managed=enabled
  _remove_all()
  flight.traffic.clear_pilots()
 sky.update(dt)
 _garden_step(dt)
 var waiting:=_before_arrival(berth)
 if waiting!=_waiting_for_arrival:
  # Withdraw the previous detail or offer the committed outfit immediately.
  # Keep the world session, incoming actors and host relay live in both cases.
  _waiting_for_arrival=waiting
  send_at=0
  shore.next_send=0
  link.frame_at=0
 shore.update()
 shore.campus.step(shore)
 if not enabled or ship.crew.bridge.guest:return
 if link.linked and Time.get_ticks_msec()>=send_at:
  send_at=Time.get_ticks_msec()+550
  people.exchange(ship.outside and flight.mode==flight.Mode.BERTH and not waiting)
 display=("Friends · "+friends_wait) if friends_wait else mode
 if mode!="Solo":
  display+=" · "+(str(link.poses.size()+1)+" here" if not link.poses.is_empty() else link.status)
 if ship.paused and ship.menu.page=="settings" and ship.menu.setting_buttons.has("World"):
  var button:Button=ship.menu.setting_buttons["World"]
  if button.text!="World     "+display:button.text="World     "+display
 var visible_ids:={}
 var in_space:={}
 for peer in link.poses:
  var sample:Array=link.poses[peer]
  if sample[0]==1 and flight.avionics.sector==sector:
   in_space[peer]=sample
  elif sample[0]==2 and ship.outside and int(sample[1])==ship.visit_berth():
   visible_ids[peer]=true
   _visitor(peer,sample,dt)
 for peer in visitors.keys():
  if not visible_ids.has(peer):_remove(peer)
 if not in_space.is_empty() or not flight.traffic.live_ids.is_empty():
  flight.traffic.sync_pilots(in_space,link.members,link.last_seen,people.details)

func reset_garden() -> void:
 garden=Bloom.new();room=""
 if ship.echoes.on_crown():ship.echoes.clear_wave()

func _garden_step(dt:float) -> void:
 var shared:=sector==0 and mode!="Solo" and link.admitted and not link.legacy and not link.releasing
 var team=ship.crew.bridge.field
 var key:=link.instance if shared else "solo"
 if team.crown():key="crew/"+ship.crew.net.generation+"/"+str(team.trip)
 if key!=room:
  if room!="":reset_garden()
  room=key
 actor=link.visit if shared else "solo"
 if ship.computer.visible and ship.computer.page==ship.computer.PORT_MAP and ship.echoes.on_crown():
  ship.computer.sync_blooms()
 if team.crown():
  team.simulate(self,dt);return
 if shared and not link.is_host():
  garden.acknowledge(actor)
  return
 if not ship.echoes.on_crown() and (not shared or link.poses.is_empty()):return
 var participants:Dictionary=link.poses.duplicate() if shared else {}
 participants[actor]=_pose()
 garden.advance(dt,participants)
 garden.acknowledge(actor)

func _before_arrival(berth:int) -> bool:
 return berth==Regions.Channel.BERTH and people.Appearance.before_arrival(ship)

func _pose() -> Array:
 if ship.outside:
  var berth:int=ship.visit_berth()
  if berth<0 or _before_arrival(berth):return [0]
  var p:Vector3=flight.to_local(ship.walker.global_position)-flight.BERTHS[berth]
  var yaw:float=ship.walker.visual.rotation.y if is_instance_valid(ship.walker.visual) else ship.walker.yaw
  var pose:=[2,berth,p.x,p.y,p.z,yaw,int(ship.walker.velocity.length_squared()>.04)]
  if ship.fold_space:
   pose.append([ship.fold_space.rolling.rotation.z])
  elif berth==Bloom.SITE:
   var reading:bool=ship.computer.visible and ship.computer.portable
   pose.append([2] if reading else garden.input(ship.kit.available() and ship.walker.vitals.health>0))
  return pose
 if flight.mode!=flight.Mode.FLYING or flight.remote_helm or flight.avionics.sector!=sector:return [0]
 var p:Vector3=flight.location-Regions.ORIGINS[sector]
 var q:Quaternion=flight.attitude.get_rotation_quaternion()
 var v:Vector3=Vector3.ZERO if ship.paused else flight.velocity
 return [1,p.x,p.y,p.z,q.x,q.y,q.z,q.w,v.x,v.y,v.z]

func _visual():
 if not ship.outside and flight.mode==flight.Mode.FLYING:return sky.visual()
 if not ship.outside:return null
 var berth:int=ship.visit_berth()
 if berth<0 or _before_arrival(berth):return null
 var w=ship.walker
 var yaw=w.visual.rotation.y if is_instance_valid(w.visual) else w.yaw
 var frame=[int(not w.is_on_floor()),clampi(roundi(w.motor.surface_speed*10),0,240),ship.crew.bridge.activity.capture(ship,yaw)]
 var arms:Array=people.weapon_sample()
 if arms:frame.append(arms)
 return frame

func _valid_visual(frame)->bool:
 if sky.valid_call(frame,sector) or sky.valid_event(frame):return true
 if not frame is Array or frame.size() not in [3,4] or not Bloom.integers(frame.slice(0,2),2):return false
 if frame[0]<0 or frame[0]>1 or frame[1]<0 or frame[1]>240 or not people.Activity.valid(frame[2]):return false
 return frame.size()==3 or people.Stance.valid(frame[3])

func _valid(value:Variant) -> bool:
 if not value is Array or value.is_empty():return false
 match value[0]:
  0,0.0:return Session.numbers(value,1,0)
  1,1.0:
   if not Session.numbers(value,11,41000):return false
   return absf(Quaternion(value[4],value[5],value[6],value[7]).length_squared()-1)<.02 and Vector3(value[8],value[9],value[10]).length()<500
  2,2.0:
   if value.size() not in [7,8] or not Session.numbers(value.slice(0,7),7,8192):return false
   var berth:=int(value[1])
   if berth!=value[1] or berth<0 or berth>=Regions.BERTH_CONTACT.size() or absf(value[3])>=300:return false
   var contact:Dictionary=Regions.CONTACTS[Regions.BERTH_CONTACT[berth]]
   if contact.sector!=sector:return false
   if value.size()==7:return true
   if berth==Bloom.SITE:return Bloom.valid_input(value[7])
   return contact.kind=="relic" and Session.numbers(value[7],1,TAU)
 return false

func _snapshot() -> Dictionary:
 # The installed region seed reconstructs orbits, fauna and civilian lanes.
 var state:={"orbit":flight.avionics.orbit_time}
 if sector==flight.avionics.sector:
  state.sky=sky.sample()
  if flight.avionics.raid.active(flight.avionics):state.raid=flight.avionics.raid.packet(flight.avionics)
  if flight.avionics.hostile_id>=0:state.patrol=flight.avionics.watch.packet()
 if sector==0 and (garden.serial>0 or not garden.actions.is_empty()):state.crown=garden.snapshot()
 return state

func _restore(frame:Dictionary) -> bool:
 if not Session.numbers([frame.get("orbit")],1,1e12) or frame.orbit<0:return false
 if frame.has("sky") and not sky.valid(frame.sky,sector):return false
 if not flight.avionics.raid.valid(frame.get("raid",[])):return false
 if frame.has("patrol") and not flight.avionics.watch.valid(frame.patrol):return false
 if frame.has("crown") and (sector!=0 or not garden.restore(frame.crown)):return false
 if frame.has("sky") and flight.avionics.sector==sector:
  flight.avionics.raid.restore(flight.avionics,frame.get("raid",[]))
  sky.apply(frame.sky)
  if frame.has("patrol"):flight.avionics.watch.restore(flight.avionics,frame.patrol,link.visit)
 var delta:float=frame.orbit-flight.avionics.orbit_time
 if link.checkpoint==0 or absf(delta)>1.0:flight.avionics.orbit_time=frame.orbit
 else:flight.avionics.orbit_time+=delta*.25
 return true

func _visitor(peer:String,sample:Array,dt:float) -> void:
 var p:Vector3=flight.BERTHS[int(sample[1])]+Vector3(sample[2],sample[3],sample[4])
 var inside:bool=sample.size()==8 and sample[1]!=Bloom.SITE
 if inside!=(ship.fold_space!=null):
  _remove(peer);return
 var pose:=Transform3D.IDENTITY
 if inside:
  pose=ship.fold_space.visitor_transform(flight,sample[7][0],p)
  p=pose*p
 var pupil:Dictionary=shore.campus.view(link,peer) if sample[1]==shore.Campus.Channel.BERTH else {}
 if pupil:
  var local:Basis=flight.global_basis.inverse()
  p+=local*pupil.shift
  pose.basis=local*pupil.tilt
 if p.distance_squared_to(flight.to_local(ship.walker.global_position))>90*90:
  _remove(peer)
  return
 if not visitors.has(peer):people._spawn(peer,true)
 var actor=visitors[peer]
 people._appearance(peer,actor)
 var node:Node3D=actor.root
 var snap=actor.fresh or node.position.distance_to(p)>4
 node.position=p if snap else node.position.lerp(p,minf(1,dt*12))
 var facing:Basis=pose.basis*Basis(Vector3.UP,sample[5])
 node.basis=facing if snap else node.basis.slerp(facing,minf(1.,dt*12.)).orthonormalized()
 actor.fresh=false
 var a=link.visuals.get(peer,[0,16 if sample[6] else 0,people.Activity.EMPTY])
 if a.size() not in [3,4]:a=[0,0,people.Activity.EMPTY]
 actor.school=pupil.get("place","")
 actor.badge=pupil.get("badge",{})
 actor.weapon_pose=people.weapon_view(peer,a[3]) if a.size()==4 and not inside else []
 people._animate(actor,int(pupil.get("sit",0)),a[1]*.1,dt,bool(a[0]),a[2])
 people.space_visitor(actor,pupil,a[2],not inside and sample[1]==shore.Campus.Channel.BERTH and link.visuals.has(peer) and not bool(a[0]),snap)

func _remove(peer:String) -> void:
 if visitors.has(peer):people._drop(peer)

func _remove_all() -> void:
 people.clear();people.details.clear()

func close() -> void:
 shore.campus.reset()
 _remove_all()
 await link.shutdown()
