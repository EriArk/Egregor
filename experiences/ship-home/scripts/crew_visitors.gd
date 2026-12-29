# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Local presentation only. Remotes have no physics, inventory, camera or input.
const FlightSet=preload("res://addons/avatar/items/pressure_outfit.gd")
const Activity=preload("res://scripts/crew_activity.gd")
const Stance=preload("armory_pose/stance.gd")
const Campus=preload("campus_net/campus.gd")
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
var serial:=0
var retry_at:=0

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
 pending="";tag=""

func _drop(id):
 var root=actors[id].root
 if actors[id].get("arms"):actors[id].arms.unbind()
 _release_lift(actors[id])
 _release_helm(actors[id])
 if actors[id].sit==1:h.art.deflect(Vector2.ZERO,0.)
 root.hide();root.queue_free();actors.erase(id)
 if id==pending:pending="";tag=""

func _spawn(id:String,shore:bool):
 var root=Node3D.new()
 var parent=(h if shore else h.cabin) if bridge else h.flight
 parent.add_child(root)
 var label=Label3D.new();root.add_child(label)
 label.text=str(net.members.get(id,"Crew")).replace("\n"," ").left(20)
 label.position.y=1.56;label.pixel_size=.003;label.font_size=30;label.outline_size=9
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.visibility_range_end=22
 var index=posmod(net.members.keys().find(id),4)
 label.modulate=TONES[index]
 actors[id]={"member":id,"root":root,"body":null,"label":label,"name":label.text,"shore":shore,"motion":null,
 "rig":null,"sit":-1,"recipe":{},"fresh":true,"retry":0,"serial":0,"task":-1}
 label.text+="  ·  …"

static func public_recipe(recipe)->bool:
 if not recipe is Dictionary:return false
 if recipe.is_empty():return true
 if recipe.size()!=3 or recipe.get("schema")!=1 or not recipe.get("appearance") is Dictionary:return false
 var revision=recipe.get("packRevision")
 if not revision is String or revision.length()!=64 or not revision.is_valid_hex_number(false):return false
 for value in recipe.appearance.values():
  if not (value is String or value is float or value is int or value is bool):return false
 return JSON.stringify(recipe).to_utf8_buffer().size()<=2048

func _resolved(key:String,descriptor:Dictionary):
 if key!=tag or not tag or not actors.has(pending):return
 var id=pending
 pending="";tag=""
 var actor=actors[id]
 var recipe=details.get(id,{}).get("recipe",{})
 if recipe.is_empty() or recipe!=descriptor.get("recipe",{}):return
 var model=Presenter.from_descriptor(descriptor)
 if not model:return
 actor.root.add_child(model)
 model.scale=Vector3.ONE*(ShipWalker.AVATAR_EYE_HEIGHT/maxf(.5,model.eye_height))
 var motion=Motion.new();model.add_child(motion)
 motion.compact_stride=true;motion.balance_joints=true
 if not motion.bind(model):
  model.queue_free();return
 if actor.get("arms"):actor.arms.unbind()
 if is_instance_valid(actor.body):actor.body.hide();actor.body.queue_free()
 actor.body=model;actor.motion=motion;actor.rig=motion.target
 actor.transfer=preload("res://addons/avatar/avatar_transition.gd").new()
 actor.wake=preload("res://scripts/ground_motion_fx.gd").new()
 model.add_child(actor.wake)
 actor.kit=""
 actor.recipe=recipe;actor.sit=-1;actor.task=-1
 Activity.bind(actor)
 var arms:=Stance.new()
 actor.arms=arms if arms.bind(actor.rig,actor.behavior) else null
 actor.projected=false

func _failed(key:String,_message:String):
 if tag==key:tag="";pending=""

func _appearance(id,actor):
 var client=h.avatar_client
 var now=Time.get_ticks_msec()
 if pending and not client.resolving_key:pending="";tag=""
 if pending or not client.recipe_supported or client.resolving_key or now<retry_at or now<actor.retry or h.fitting.active:return
 var recipe=details.get(id,{}).get("recipe",{})
 if recipe.is_empty() or actor.recipe==recipe:return
 serial+=1
 var key="crew/"+str(get_instance_id())+"/"+str(serial)
 if client.resolve_recipe(recipe,key):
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
  actor.label.text=actor.name+("  ·  "+caption if caption else "")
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
  actor.wake.step(dt,actor.root.global_position,velocity,gait,not airborne,actor.shore)

func receive_detail(peer:String,packet:Dictionary):
 if not packet.has("detail") or not net.admitted or net.releasing or not net.members.has(peer) or packet.get("epoch")!=net.generation:return
 var actor=packet.get("actor")
 if not actor is String or actor==net.visit or not net.members.has(actor):return
 if (net.is_host() and peer!=actor) or (not net.is_host() and peer!=net.host):return
 var item=packet.detail
 if not item is Dictionary or not item.get("recipe") is Dictionary:return
 if not public_recipe(item.recipe):return
 var safe={"recipe":item.recipe}
 if item.get("kit") in FlightSet.IDS:safe.kit=item.kit
 if bridge and actor==net.host and item.has("layout"):
  if not bridge._valid_plan(item.layout):return
  safe.layout=item.layout
 if item.get("vessel") in h.store.Fleet.MODELS:safe.vessel=item.vessel
 details[actor]=safe

func exchange(share:bool):
 if not net.admitted or net.releasing or not net.linked:return
 for actor in details.keys():
  if not net.members.has(actor):details.erase(actor)
 var recipe=h.fitting.live_descriptor.get("recipe",{}) if share else {}
 if not public_recipe(recipe):recipe={}
 var mine={"recipe":recipe}
 if not bridge and h.store.model!="saucer":mine.vessel=h.store.model
 if share and h.fitting.equipped_set in FlightSet.IDS:mine.kit=h.fitting.equipped_set
 if bridge and bridge.crew.captain:mine.layout=bridge._plan();mine.vessel=h.store.model
 var senders=details.duplicate() if net.is_host() else {}
 senders[net.visit]=mine
 for peer in net.records.links.keys():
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
  _animate(actor,sit,0. if riding else p[6],dt,not riding and bool(p[4]),p[9] if p.size()>=10 else Activity.EMPTY)
 for id in actors.keys():
  if not present.has(id):_drop(id)
