# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Local presentation only. Remotes have no physics, inventory, camera or input.
const FlightSet=preload("res://addons/avatar/items/pressure_outfit.gd")
const Activity=preload("res://scripts/crew_activity.gd")
const Stance=preload("armory_pose/stance.gd")
const Campus=preload("campus_net/campus.gd")
const Spacing=preload("locomotion/visitor_spacing.gd")
const Appearance=preload("crew_appearance/projection.gd")
const Language=preload("game_language.gd")
const Presenter=preload("res://addons/avatar/avatar_presenter.gd")
const Motion=preload("res://addons/avatar/avatar_locomotion.gd")
const TONES=[Color("70dbcb"),Color("f5c77a"),Color("afa5de"),Color("73b3d7")]
var bridge
var details:={}
var h
var net
var actors:={}
var pending:=""
var tag:=""
var _request:={}
var serial:=0
var retry_at:=0
var _spacing:=Spacing.new()

func _ready()->void:
 process_physics_priority=10 # After the local walker's move_and_slide.
 set_physics_process(not _spacing.guests.is_empty())

func _unspace(id:String)->void:
 if not _spacing.guests.has(id):return
 _spacing.forget(id)
 if _spacing.guests.is_empty():set_physics_process(false)

# Both renderers submit the final pose, including Court, even on the frame
# a pedestrian becomes ineligible. Neither renderer runs a physics query.
func space_visitor(actor:Dictionary,pupil:Dictionary,motion:Array,grounded:bool,snap:bool)->void:
 if not grounded or not is_instance_valid(actor.body) or not actor.body.is_visible_in_tree() or actor.sit!=0 or actor.has("car") \
  or actor.transfer.active or pupil.get("act",Campus.Court.WALK)!=Campus.Court.WALK \
  or not pupil.get("shift",Vector3.ZERO).is_zero_approx() or motion.size()!=16 \
  or motion[3] in [1,12,16,18,19,20,21] or Activity.movement(motion) not in ["idle","walk","run","sprint","crouch"] \
  or not h.walker is ShipWalker or actor.root.global_position.distance_squared_to(h.walker.global_position)>Spacing.NEAR*Spacing.NEAR:
  _unspace(actor.member)
  return
 if _spacing.guests.is_empty():set_physics_process(true)
 _spacing.watch(actor.member,actor.root,actor.view,snap)

func _physics_process(dt:float)->void:
 if h.paused or h.suspended_for_focus:return
 var w:ShipWalker=h.walker
 if h.closing or h.transit_locked or h.fold_space or h.riding or not h.day.ashore() \
  or h.day.opening.busy() or h.day.suit.guided() or not w.can_explore() or w.before_arrival \
  or w.lift_view or w.transfer.active or w.helm_transfer.active or not w.is_on_floor() or w.parkour.mode!="" \
  or w.up_direction.dot(Vector3.UP)<.99 or not (w.collision_mask & Spacing.STREET) \
  or not net.linked or not net.admitted or net.releasing or net.legacy:
  _spacing.clear()
  set_physics_process(false)
  return
 var isle=h.day.grounds()
 if not isle or isle.tram.riding() or not Spacing.on_plaza(isle.origin.to_local(w.global_position)):
  _spacing.clear()
  set_physics_process(false)
  return
 var now:=Time.get_ticks_msec()
 for id:String in _spacing.guests.keys():
  if not net.poses.has(id) or not net.members.has(id) or not net.last_seen.has(id) or now-int(net.last_seen[id])>net.SILENCE_MS:
   _unspace(id)
 if not _spacing.guests.is_empty():_spacing.step(w,isle.origin,dt)
 if _spacing.guests.is_empty():set_physics_process(false)

func setup(owner):
 bridge=owner;net=owner.net;h=owner.h;details=owner.details
 # Only the crew owns this callback here. RegionSession multiplexes sky and activity.
 net.capture_visual=_crew_visual
 net.valid_visual=Stance.valid

func weapon_sample()->Array:
 if not h.outside or h.fold_space or not h.get("weapons") or not h.day.pilot or h.day.pilot.actor!=net.account:return []
 var pose:Array=h.weapons.snapshot()
 return pose if pose and Stance.valid(pose) else []

func weapon_view(id:String,pose:Array)->Array:
 if not pose or not net.admitted or not net.linked or net.legacy or net.releasing or not net.members.has(id):return []
 if not net.last_seen.has(id) or Time.get_ticks_msec()-int(net.last_seen[id])>net.SILENCE_MS:return []
 return pose

func _crew_visual():
 if not bridge.crew.captain or not net.is_host() or not bridge.field.active():return null
 var pose:=weapon_sample()
 return pose if pose else null

func bind_client():
 h.avatar_client.recipe_resolved.connect(_resolved)
 h.avatar_client.recipe_failed.connect(_failed)

func clear():
 for id in actors.keys():_drop(id)
 _forget_request()

func _forget_request():
 pending="";tag="";_request={}

func _scope()->Array:
 return [net.instance,net.generation,net.host,net.visit,net.account,net.admitted,net.linked,
  h.profile,h.avatar_client.profile_id,h.avatar_client.dispatch_player,h.avatar_client.boarding_authorized]

func _drop(id):
 _unspace(id)
 var root=actors[id].root
 if actors[id].get("arms"):actors[id].arms.unbind()
 _release_lift(actors[id])
 _release_helm(actors[id])
 if actors[id].sit==1:h.art.deflect(Vector2.ZERO,0.)
 root.hide();root.queue_free();actors.erase(id)
 if id==pending:_forget_request()

# Only update a label on an actor already placed by the ordinary pose path.
# The badge, task and seat captions stay independent of the pilot's name.
func _label(actor):
 var id:String=actor.member
 var name_tag:String=details.get(id,{}).get("name","")
 if name_tag=="":name_tag=str(net.members.get(id,"Crew")).replace("\n"," ").left(20)
 actor.name=name_tag
 var text:String=name_tag+actor.get("suffix","")
 if actor.label.text!=text:actor.label.text=text

func _spawn(id:String,shore:bool):
 var root=Node3D.new()
 var parent=(h if shore else h.cabin) if bridge else h.flight
 parent.add_child(root)
 var view=Node3D.new();root.add_child(view)
 var label=Label3D.new();view.add_child(label)
 label.font=Language.font_for(Language.current())
 label.position.y=1.56;label.pixel_size=.003;label.font_size=30;label.outline_size=9
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.visibility_range_end=22
 var index=posmod(net.members.keys().find(id),4)
 label.modulate=TONES[index]
 actors[id]={"member":id,"root":root,"view":view,"body":null,"label":label,"name":label.text,"shore":shore,"motion":null,
 "rig":null,"sit":-1,"recipe":{},"fresh":true,"retry":0,"serial":0,"task":-1}
 _label(actors[id])

static func public_recipe(recipe)->bool:
 return Appearance.public_recipe(recipe)

func _withdraw(actor):
 _unspace(actor.member)
 if actor.get("arms"):actor.arms.unbind()
 if actor.sit==1:h.art.deflect(Vector2.ZERO,0.)
 if is_instance_valid(actor.body):
  actor.body.hide()
  actor.body.queue_free()
 for key in ["arms","gear","behavior","wake","helm","transfer","shown_pass","shown_face","shown_text"]:
  actor.erase(key)
 actor.body=null;actor.motion=null;actor.rig=null;actor.projected=false
 actor.recipe={};actor.sit=-1;actor.task=-1;actor.suffix=""
 actor.label.position.y=1.56
 _label(actor)

func _resolved(key:String,descriptor:Dictionary):
 if key!=tag or not tag or not actors.has(pending):return
 var id=pending
 var request:=_request
 _forget_request()
 if net.releasing or net.legacy or not net.members.has(id) or request.scope!=_scope():return
 if h.closing or not h.avatar_client.recipe_supported or descriptor.has("profile"):return
 var actor=actors[id]
 var detail:Dictionary=details.get(id,{})
 var recipe:Dictionary=detail.get("recipe",{})
 if recipe.is_empty() or recipe!=request.recipe:return
 var model=Appearance.model(recipe,h.fitting.live_descriptor,descriptor,detail.get("kit",""))
 if not model:return
 model.hide();actor.view.add_child(model)
 model.scale=Vector3.ONE*(ShipWalker.AVATAR_EYE_HEIGHT/maxf(.5,model.eye_height))
 var motion=Motion.new();model.add_child(motion)
 motion.compact_stride=true;motion.balance_joints=true
 if not motion.bind(model):
  model.queue_free();return
 if actor.body:_withdraw(actor)
 actor.body=model;actor.motion=motion;actor.rig=motion.target
 actor.transfer=preload("res://addons/avatar/avatar_transition.gd").new()
 actor.wake=preload("res://scripts/ground_motion_fx.gd").new()
 model.add_child(actor.wake)
 actor.kit=detail.get("kit","")
 actor.recipe=recipe;actor.sit=-1;actor.task=-1
 Activity.bind(actor)
 var arms:=Stance.new()
 actor.arms=arms if arms.bind(actor.rig,actor.behavior) else null
 actor.projected=false
 model.show()

func _failed(key:String,_message:String):
 if tag==key:_forget_request()

func _appearance(id,actor):
 var client=h.avatar_client
 var now=Time.get_ticks_msec()
 if pending and client.resolving_key!=tag:_forget_request()
 _label(actor)
 var recipe:Dictionary=details.get(id,{}).get("recipe",{})
 if not client.recipe_supported or net.releasing or net.legacy or not net.members.has(id):recipe={}
 if actor.body and actor.recipe!=recipe:_withdraw(actor)
 if recipe.is_empty() or actor.recipe==recipe:return
 if pending or client.resolving_key or now<retry_at or now<actor.retry or h.fitting.active:return
 var revision:=Appearance.revision(h.fitting.live_descriptor)
 if revision!="" and recipe.packRevision!=revision:return
 serial+=1
 var key="crew/"+str(get_instance_id())+"/"+str(serial)
 if client.resolve_recipe(recipe,key):
  _request={"scope":_scope(),"recipe":recipe.duplicate(true)}
  pending=id;tag=key;actor.retry=now+5000;retry_at=now+550

func _stow_weapon(actor):
 if actor.get("projected",false):
  actor.arms.stow()
  actor.projected=false

# Only an occupied weapon hand replaces the SDK carry pass. The normal path
# still handles tools, traversal, greetings, fishing and their correctives.
func _on_foot(actor,a:Array,gait:String,speed:float,dt:float,airborne:bool):
 var pose:Array=actor.get("weapon_pose",[])
 if not actor.get("arms") or pose.size()!=Stance.WirePose.COUNT or a.size()!=16 or int(a[2]) not in [0,3,4] or int(a[3]) not in [0,13] \
  or gait in Activity.Parkour.GAITS or gait in ["roll","bullet_jump","jetpack"] \
  or actor.has("car") or actor.get("school","") in ["portal","court","lab"]:
  _stow_weapon(actor)
  Activity.animate(actor,a,speed,dt,airborne,h)
  return
 var axes:Basis=actor.root.global_basis.orthonormalized()
 var view:Basis=axes*Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,a[4]*.01)
 actor.projected=true
 if pose[1]==0:
  # A holster-only projection does not pose any joints.
  Activity.animate(actor,a,speed,dt,airborne,h)
  actor.arms.observe(dt,pose,-view.z,axes.y)
  return
 Activity.stow(actor)
 Activity.play(actor,a,h.echoes.fx)
 var dir:=Vector2(sin(a[6]*.01),cos(a[6]*.01))
 actor.motion.advance(dt,speed,true,bool(a[1]),not airborne,gait,dir,a[5]*.1)
 actor.behavior.advance(dt,actor.motion,speed)
 if actor.arms.observe(dt,pose,-view.z,axes.y):
  actor.gear.stow_for_traversal()
 else:
  _stow_weapon(actor)
  actor.gear.advance_switch(dt)
 actor.behavior.correctives.apply(dt)

func _animate(actor,sitting:int,speed:float,dt:float,airborne:bool,a:Array):
 if not actor.body:return
 # Never bake the previous walking offset into a seat's pelvis alignment.
 if sitting or actor.has("car") or actor.has("helm_move"):_unspace(actor.get("member",""))
 var kit:String=details.get(actor.get("member",""),{}).get("kit","")
 if actor.get("kit","")!=kit:
  FlightSet.dress(actor.body,kit);actor.kit=kit
 var task=int(a[3])
 var school:String=actor.get("school","")
 var shown:Dictionary=actor.get("badge",{}) if not sitting and not actor.get("weapon_pose",[]) and not actor.has("car") else {}
 var proof:String=Campus.PassShow.equip(actor,shown) if shown or actor.has("shown_pass") else ""
 if actor.task!=task or actor.get("last_school","")!=school or actor.get("last_pass","")!=proof:
  var caption:String=proof if proof else (Campus.Words.tag(school) if school else Activity.TASKS[task])
  actor.last_pass=proof
  actor.suffix="  ·  "+caption if caption else ""
  _label(actor)
  actor.task=task;actor.last_school=school
 if actor.get("arms"):actor.arms.begin_frame()
 if sitting or actor.transfer.active or actor.has("helm_move"):_stow_weapon(actor)
 if actor.has("helm_move"):
  var path=actor.helm_move
  actor.helm.board(actor.body,h.art,path,path.step_point(),path.weight())
  actor.behavior.correctives.apply(dt)
  return
 if sitting==4 and task==12 and not school:sitting=5
 if actor.sit!=sitting:
  var previous:int=actor.sit
  actor.wake.clear()
  actor.transfer.active=false
  if actor.sit==1:
   actor.helm.release_gaze(actor.body);h.art.deflect(Vector2.ZERO,0.)
  actor.sit=sitting;actor.body.transform=Transform3D(Basis.IDENTITY.scaled(actor.body.scale),Vector3.ZERO)
  actor.label.position.y=1.59
  actor.motion.reset_air()
  if sitting:
   Activity.stow(actor)
   actor.gear.unequip();actor.gear.finish_switch();actor.slot=0
   actor.motion.pose_at_rest("Idle" if sitting==5 else "Sitting_Idle")
   if sitting==5:actor.body.rotation.x=PI*.5
   if sitting==1:actor.rig.reset_bone_poses();actor.stick=[]
   var hip=actor.behavior.bones["pelvis"]
   if hip>=0:
    var offset=actor.root.to_local(actor.rig.to_global(actor.rig.get_bone_global_pose(hip).origin))
    actor.body.position=Vector3(0,.07,.025)-offset
   actor.label.position.y=.58 if sitting==5 else 1.03
  elif previous>0:
   actor.motion.pose_at_rest()
  if actor.get("change_seat",false):
   if sitting==1:actor.helm.apply(h.art)
   actor.transfer.begin(sitting!=0,sitting==5 or previous==5)
   actor.change_seat=false
 if actor.transfer.active:
  var steering:bool=sitting==1 and (a[13] or a[14] or a[15])
  if not steering and (sitting or (speed<.1 and not airborne and not a[9] and a[2]==0)):
   actor.transfer.advance(dt)
   actor.behavior.correctives.apply(dt)
   return
  actor.transfer.finish()
 if sitting==1 and actor.stick!=a.slice(13):
  actor.stick=a.slice(13)
  h.art.deflect(Vector2(a[13],a[14])*.01,a[15]*.01)
  actor.helm.apply(h.art);actor.behavior.correctives.apply()
 if sitting==1:actor.helm.watch(actor.body,Vector2(a[13],a[14])*.01,a[15]*.01,false,false,dt,Vector2(a[6],a[4])*.01)
 if sitting:return
 var gait:=Activity.movement(a)
 _on_foot(actor,a,gait,speed,dt,airborne)
 if actor.wake.visible or gait in ["bullet_jump","sprint","wall_kick","air_dash"]:
  var velocity:Vector3=actor.root.global_basis*Vector3(sin(a[6]*.01),0.,cos(a[6]*.01))*speed
  actor.wake.step(dt,actor.get("view",actor.root).global_position,velocity,gait,not airborne,actor.shore)

func receive_detail(peer:String,packet:Dictionary):
 if not packet.has("detail") or not net.admitted or net.releasing or not net.members.has(peer) or packet.get("epoch")!=net.generation:return
 if net.legacy or net.generation=="" or not net.members.has(net.visit) or not net.members.has(net.host):return
 var actor=packet.get("actor")
 if not actor is String or actor==net.visit or not net.members.has(actor):return
 if (net.is_host() and peer!=actor) or (not net.is_host() and peer!=net.host):return
 var item=packet.detail
 if not item is Dictionary or not item.get("recipe") is Dictionary:return
 if not public_recipe(item.recipe):return
 var safe={"recipe":item.recipe.duplicate(true)}
 var name_tag:=Appearance.spoken(item.get("name"))
 if name_tag!="":safe.name=name_tag
 if item.get("kit") is String and item.kit in FlightSet.IDS:safe.kit=item.kit
 if bridge and actor==net.host and item.has("layout"):
  if not bridge._valid_plan(item.layout):return
  safe.layout=item.layout.duplicate(true)
 if item.get("vessel") is String and item.vessel in h.store.Fleet.MODELS:safe.vessel=item.vessel
 var changed:bool=details.get(actor,{}).get("recipe",{})!=safe.recipe
 details[actor]=safe
 if changed and actor==pending:_forget_request()
 if actors.has(actor):
  var visitor=actors[actor]
  if changed:
   visitor.retry=0
   if visitor.body:_withdraw(visitor)
  _label(visitor)

func exchange(share:bool):
 if not net.admitted or net.legacy or net.releasing or not net.linked or net.generation=="":return
 if not net.members.has(net.visit) or not net.members.has(net.host):return
 for actor in details.keys():
  if not net.members.has(actor):details.erase(actor)
 var mine:=Appearance.local(h,net,share,bridge!=null and bridge.guest)
 if not bridge and h.store.model!="saucer":mine.vessel=h.store.model
 if bridge and bridge.crew.captain:mine.layout=bridge._plan();mine.vessel=h.store.model
 var senders=details.duplicate() if net.is_host() else {}
 senders[net.visit]=mine
 for peer in net.records.links.keys():
  if not net.members.has(peer) or peer==net.visit or (not net.is_host() and peer!=net.host):continue
  var link=net.records.links[peer]
  if not link.connected or link.has("deferred"):continue
  # The host can announce a member before the next roster heartbeat arrives.
  # Re-offer a bounded manifest once after that heartbeat, even on a quiet deck.
  if link.get("cabin_roster",[])!=net.members.keys():
   link.cabin_sent={};link.cabin_roster=net.members.keys()
   link.cabin_repeat=Time.get_ticks_msec()+6000
  elif link.cabin_repeat>0 and Time.get_ticks_msec()>=link.cabin_repeat:
   link.cabin_sent={};link.cabin_repeat=0
  for actor in senders:
   if actor==peer or not net.members.has(actor):continue
   var body=senders[actor]
   if link.cabin_sent.get(actor)==body:continue
   var raw=JSON.stringify({"epoch":net.generation,"actor":actor,"detail":body},"",true,false).to_utf8_buffer()
   if raw.size()>8192:continue
   if net.records.send(peer,Marshalls.raw_to_base64(raw),true):
    link.cabin_sent[actor]=body.duplicate(true)
   break

func _release_helm(actor):
 if not actor.has("helm_move"):return
 actor.erase("helm_move")
 if not h.walker.helm_transfer.active:h.art.chair.move(1,0.)
 if actor.body:
  actor.body.position=Vector3.ZERO
  actor.sit=-1;actor.change_seat=false

func _move_helm(actor,a:Array,dt:float):
 var progress:float=a[14]*.01
 if not actor.has("helm_move"):
  var path:=preload("pilot_transfer.gd").new()
  path.points(Activity.Bloom.unpack(a.slice(10)),int(a[15]))
  path.t=progress;actor.helm_move=path
  if actor.body:
   actor.transfer.active=false;actor.wake.clear()
   Activity.stow(actor);actor.gear.unequip();actor.gear.finish_switch();actor.slot=0
   actor.body.transform=Transform3D(Basis.IDENTITY.scaled(actor.body.scale),Vector3.ZERO)
   actor.label.position.y=1.56
   if actor.sit==1:
    actor.helm.release_gaze(actor.body);h.art.deflect(Vector2.ZERO,0.)
   actor.sit=0
 else:
  actor.helm_move.t=lerpf(actor.helm_move.t,progress,1.-exp(-dt*24.))
 h.art.chair.move(actor.helm_move.side,actor.helm_move.t)

func _release_lift(actor)->void:
 if actor.has("car"):
  actor.car.unwatch(actor.member)
  actor.erase("car")

func _follow_lift(actor,p:Array)->void:
 var car=null
 if p[7]==0 and p[0]==bridge.LOCK and p[8]==h.flight.berth:car=h.studio.dock_gate
 elif p[7]==0 and p[0]==bridge.CABIN and p.size()>=10 and p[9][3]==16:car=h.studio.deck_gate
 if actor.get("car")!=car:_release_lift(actor)
 if car and car!=h.lift_passage.gate and car.watch(actor.member,actor.root.global_position,h.walker.position):
  actor.car=car
 else:_release_lift(actor)

func step(dt:float):
 var present={}
 for id in net.poses:
  var packet=net.poses[id]
  if packet.size()!=14 or not net.members.has(id):continue
  var p=packet[13]
  if p[0]==bridge.ABSENT:continue
  # Keep a rider continuous across the hull seam. The same sleeve and
  # closed doors occlude the actor on either side of the pressure lock.
  var shore=p[0]==bridge.SHORE or (p[0]==bridge.LOCK and h.viewing_exterior)
  if shore!=h.viewing_exterior or (shore and (h.fold_space or int(p[8])!=h.visit_berth())):continue
  var pos=Vector3(p[1],p[2],p[3])
  var yaw:float=p[5]
  var sit=int(p[7])
  if sit==1:
   if id!=net.host:continue
   pos=h.art.helm_root.to_global(Vector3(0,.55,.38));yaw=PI
  elif sit in [2,3]:
   if bridge.crew.seats.size()<sit-1 or bridge.crew.roles[sit-1]!=id:continue
   var chair=bridge.crew.seats[sit-2]
   pos=chair.get_node("Seat").global_position;yaw=chair.rotation.y+PI
  var pupil:Dictionary={}
  var landing:bool=p[0]==bridge.SHORE and sit==0 and p.size()==11 and bridge.field.active() and p[10][0]==bridge.field.trip
  if landing and p[8]==Campus.Channel.BERTH:
   pupil=h.region_session.shore.campus.view(net,id,int(p[10][0]))
   if pupil:
    pos+=h.global_basis.inverse()*pupil.shift
    sit=int(pupil.sit)
  if shore and pos.distance_squared_to(h.walker.position)>150.*150.:continue
  present[id]=true
  if actors.has(id) and actors[id].shore!=shore:
   var old=actors[id]
   old.root.reparent(h if shore else h.cabin,false)
   for mesh in old.root.find_children("*","VisualInstance3D",true,false):
    mesh.layers=1 if shore else h.Exterior.CABIN_LAYER
   old.shore=shore;old.fresh=true
  if not actors.has(id):_spawn(id,shore)
  var actor=actors[id]
  _appearance(id,actor)
  # Only the authenticated captain, in the shared cabin and on foot, can
  # drive this visual sequence. Seated packets always carry real stick axes.
  var boarding:bool=id==net.host and sit==0 and p[0]==bridge.CABIN and p.size()>=10 and Activity.helm_move(p[9])
  if boarding or sit:_stow_weapon(actor)
  if boarding:_move_helm(actor,p[9],dt)
  else:_release_helm(actor)
  var node:Node3D=actor.root
  var distant:=node.position.distance_squared_to(pos)>9.
  var same_area:bool=not actor.fresh and not distant
  var snap=not same_area or actor.sit!=sit
  if actor.body:
   if not same_area:
    actor.transfer.finish()
    actor.wake.clear()
   # Capture before the network root jumps to an anchor. Only the
   # presentation moves through the gap. Steering always has priority.
   actor.change_seat=same_area and not boarding and ((actor.sit==0 and sit>=1) or (actor.sit>=1 and sit==0))
   if actor.change_seat:actor.transfer.capture(actor.body,actor.motion)
  var alpha=1. if snap else 1.-exp(-dt*15.)
  node.position=node.position.lerp(pos,alpha)
  actor.school=pupil.get("place","")
  actor.badge=pupil.get("badge",{})
  if pupil:
   var facing:Basis=h.global_basis.inverse()*pupil.tilt*Basis(Vector3.UP,yaw)
   node.basis=facing if snap else node.basis.slerp(facing,alpha).orthonormalized()
  else:
   if actor.get("was_pupil",false):node.basis=Basis(Vector3.UP,yaw)
   node.rotation.y=lerp_angle(node.rotation.y,yaw,alpha)
  actor.was_pupil=not pupil.is_empty()
  actor.weapon_pose=weapon_view(id,net.visuals.get(id,[])) if landing and id==net.host else []
  _follow_lift(actor,p)
  actor.fresh=false
  var riding:bool=actor.has("car")
  var motion:Array=p[9] if p.size()>=10 else Activity.EMPTY
  _animate(actor,sit,0. if riding else p[6],dt,not riding and bool(p[4]),motion)
  space_visitor(actor,pupil,motion,landing and p[8]==Campus.Channel.BERTH and not riding and not bool(p[4]),snap)
 for id in actors.keys():
  if not present.has(id):_drop(id)
