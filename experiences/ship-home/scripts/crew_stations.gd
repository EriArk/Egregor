# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## The captain owns the simulation. Remote seats send bounded controls, never ship state.
const Session=preload("res://addons/avatar/world_session.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Console=preload("res://scripts/crew_console.gd")
const Language=preload("game_language.gd")
const TITLES=["Helm","Navigation","Engineering","Fighter"]
const NONE=[0,0,0,0,0,0,0,0,0,0,0,0,0]
enum {WAIT,COURSE,POWER,LAUNCH,RECOVER,MARK,INTERCEPT,BYPASS}
var bridge:=preload("res://scripts/crew_boarding.gd").new()
var net:=Session.new()
var wing:=preload("res://scripts/support_fighter.gd").new()
var panel:=Console.new()
var ship
var roster:=[]
var group:=""
var captain:=false
var seats:=[]
var displayed:=[]
var roles:=["","","",""]
var seen:={}
var feedback:={}
var seat:=0
var order:=[0,0,0]
var telemetry:={}
var requested_at:=0
var notice:=""
var next_update:=0
var notice_until:=0

func setup(home,layer):
 ship=home
 net.app_id="art.abysstail.octofox.crew"
 net.process_mode=PROCESS_MODE_ALWAYS
 net.capture_pose=_pose;net.valid_pose=_valid;net.capture_world=_snapshot;net.restore_world=_restore
 add_child(net)
 ship.flight.add_child(wing);wing.setup(ship);wing.crew_remote=true
 add_child(bridge);bridge.setup(self)
 layer.add_child(panel);panel.setup(self)
 net.generation_ended.connect(_reset_crew.bind(true))

# A new session may broadcast before the next tick or the next directory update.
func _reset_crew(temporary:=false):
 bridge.reset(temporary)
 leave();roles=["","","",""];seen.clear();feedback.clear();telemetry={}
 order=[0,WAIT,0];wing.orders=NONE.slice(4)
 if wing.active:
  wing.returning=true
  # The bay can take over movement before the previous pilot's beam expires.
  wing.flash_time=0.
  if is_instance_valid(wing.flash):wing.flash.hide()

func set_roster(all:Array):
 var members=all.filter(func(r):return r.kind=="crew")
 var mine=members.filter(func(r):return r.me)
 var id=str(mine[0].group_id) if mine and members.size()>1 else ""
 if group==id and members==roster:return
 var promoted=not mine.is_empty() and mine[0].captain
 var team=str(mine[0].get("team_id","")) if mine else ""
 var previous=str(roster[0].get("team_id","")) if roster else ""
 var transfer=team!="" and team==previous and mine[0].group_id!=roster[0].group_id
 var follow=transfer and not promoted and (bridge.guest or bridge.transfer_until>Time.get_ticks_msec())
 # A re-created team can have the same captain and therefore the same world key.
 # Retire the old visit before clearing its command serials.
 if id and id==group and team!=previous:net.select_world("","Solo")
 if id!=group or captain!=promoted or team!=previous:_reset_crew()
 displayed=[];group=id;roster=members
 captain=promoted
 var n=clampi(members.size()-1,0,2)
 if seat>=members.size():leave()
 while seats.size()>n:
  var root=seats.pop_back()
  root.process_mode=PROCESS_MODE_DISABLED
  var slide=create_tween()
  slide.tween_property(root,"position:y",-1.6,.55).set_trans(Tween.TRANS_SINE)
  slide.tween_callback(root.queue_free)
 while seats.size()<n:seats.append(_build(seats.size()))
 if id and ship.avatar_client.dispatch_player:
  net.select_world("crew."+id,"Public",ship.avatar_client.endpoint_override,ship.avatar_client.dispatch_player)
 else:net.select_world("","Solo")
 if transfer:
  var leaders=members.filter(func(row):return row.captain)
  var title=Language.t("Captain","online")+"  ·  "+str(leaders[0].get("name","")).left(24) if leaders else Language.t("New captain","crew-access")
  if captain:ship.notify(bridge.access_notice() if bridge.unavailable() else Language.t("You’re captain. The crew can board your ship.","crew-access"))
  elif follow and id:
   var reason=bridge.request_board(true)
   ship.notify(title+"  /  "+(reason if reason else Language.t("Boarding…","crew-access")))
  else:ship.notify(title+"  /  "+Language.t("Board via Field link → Crew","crew-access"))

func _build(i:int)->Node3D:
 var root=Node3D.new()
 ship.cabin.add_child(root)
 var side=2*i-1
 root.position=Vector3(side*1.31,-1.6,-2.96);root.rotation.y=side*.23
 var art=ship.art
 var tone=Deck.AQUA if i==0 else Deck.GOLD
 art.pilot_seat(root)
 var anchor=Node3D.new();root.add_child(anchor);anchor.name="Seat"
 anchor.position=Vector3(0,.55,.365);anchor.set_meta("rest","armchair")
 anchor.set_meta("approach",Vector3(0,-.55,.63))
 var console=Node3D.new();root.add_child(console);console.name="Console"
 console.position=Vector3(0,.86,-.43);console.rotation.x=-.34
 var tray:=Node3D.new();root.add_child(tray)
 art.Trim.mark(tray,art.Trim.HAULER)
 for j in [-1,1]:
  art.strut(tray,Vector3(j*.23,.06,-.18),Vector3(j*.24,.81,-.42),.039,.026,art.BRASS)
 var bezel:MeshInstance3D=art.box(console,Vector3.ZERO,Vector3(.73,.395,.088),Color("364854"),true)
 art.Trim.mark(bezel,art.Trim.HAULER)
 art.box(console,Vector3(0,0,.047),Vector3(.67,.34,.015),Deck.BG)
 for j in 6:
  var x=(j-2.5)*.097
  art.box(tray,Vector3(x,.756,-.045),Vector3(.059,.032,.081),tone if j%3==0 else art.BRASS)
 art.box(tray,Vector3(0,.727,-.081),Vector3(.72,.052,.25),Deck.LINE)
 art.wayfarer.mount(root,"_post",.69).name="CrewPanel"
 art.box(root,Vector3(0,.86,.796),Vector3(.205,.015,.02),tone,false,true)
 art.batch_static(root)
 art.trim.apply_to(root)
 # Blank the idle diagram while the seated display has live telemetry.
 var idle=Node3D.new();console.add_child(idle);idle.name="Idle"
 art.label(idle,"NAV   /   01" if i==0 else "POWER   /   02",Vector3(0,.11,.063),0,16,tone)
 for j in 6:
  var x=(j-2.5)*.097
  if i==0:
   var y=.045*sin(j*1.33)-.04
   art.box(idle,Vector3(x,y,.063),Vector3(.032,.032,.009),tone,false,true).rotation.z=.785
   if j:art.strut(idle,Vector3(x-.097,.045*sin((j-1)*1.33)-.04,.062),Vector3(x,y,.062),.005,.005,tone)
  else:
   var height=.044+.021*((j*3)%7)
   art.box(idle,Vector3(x,-.12+height*.5,.063),Vector3(.066,height,.009),tone,false,true)
 art.batch_static(idle)
 var tag=Label3D.new();root.add_child(tag);tag.name="Post"
 tag.modulate=tone;tag.font_size=37;tag.pixel_size=.0012
 tag.position=Vector3(0,.945,.806);tag.outline_size=6
 tag.rotation.x=.16
 root.process_mode=PROCESS_MODE_DISABLED
 var slide=create_tween()
 slide.tween_property(root,"position:y",.035,.79).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 slide.tween_callback(func():
  if is_instance_valid(root) and root in seats:root.process_mode=PROCESS_MODE_INHERIT)
 return root

func nearby(p:Vector2)->String:
 for i in seats.size():
  var root=seats[i]
  if root.position.y<0:continue
  var center=root.position+root.basis.z*.58
  if p.distance_to(Vector2(center.x,center.z))<.91:return ["crew_nav","crew_engine"][i]
 return ""

func take(index:int):
 if bridge.unavailable():ship.notify(bridge.access_notice());return
 if captain:
  var name=net.members.get(roles[index],Language.t("Free","crew-access"))
  ship.notify(Language.t(TITLES[index],"online")+"  ·  "+name+"   /   "+Language.t("The centre helm is yours, Captain.","crew-access"));return
 if index<=0 or index>=roster.size() or not net.admitted or net.releasing or not net.last_snapshot or not telemetry.has("vessel"):
  ship.notify(Language.t("Waiting for the captain’s link","crew-access"));return
 if roles[index] and roles[index]!=net.visit:ship.notify(Language.t("Station occupied","crew-access"));return
 if index<3:
  ship.leisure=seats[index-1].get_node("Seat")
  ship.walker.rest_at(ship.leisure)
 else:ship.walker.stationary=true
 requested_at=Time.get_ticks_msec();notice="Connecting…";seat=index
 panel.begin()

func leave():
 if seat==0:return
 var previous=seat
 seat=0;order[1]=WAIT;notice=""
 panel.finish()
 if previous<3:ship._end_leisure()
 else:ship.walker.stationary=false;ship.walker.require_neutral=true

func outline()->String:
 if group and bridge.unavailable():return bridge.access_notice()
 if roster.size()<2:return "Centre helm  ·  Invite a friend to unfold the left console."
 var active=0
 for i in range(1,4):
  if roles[i]:active+=1
 return str(active)+" staffed   ·   Left  Nav + power" if roster.size()==2 else str(active)+" staffed   ·   Left  Nav   /   Right  Power"+("   /   Below  Fighter" if roster.size()==4 else "")

static func duties(r:Array)->Array:
 var nav=r[1] if r[1] else (r[2] if r[2] else r[0])
 var power=r[2] if r[2] else nav
 return [r[0],nav,power,r[3] if r[3] else r[0]]

func _valid(data)->bool:
 if not data is Array or data.size() not in [13,14]:return false
 if data.size()==14 and not bridge.valid(data[13]):return false
 if not Session.numbers(data.slice(0,13),13,1000000):return false
 for i in 4:
  if data[i]<0 or int(data[i])!=data[i]:return false
 for i in range(4,13):
  if absf(data[i])>1.:return false
 # WorldSession relays accepted poses before the next station tick.
 if captain and not bridge.personal_ship():
  if data[0] or data[2]:return false
  if data.size()==14 and int(data[13][0]) not in [bridge.ABSENT,bridge.SHORE]:return false
 return data[0]<=3 and data[2]<=BYPASS

func _pose()->Array:
 if net.host and captain!=net.is_host():return []
 return _controls()+[bridge.sample()]

func _controls()->Array:
 if not seat:return NONE
 if ship.paused or ship.suspended_for_focus or ship.computer.visible:return [seat]+order+NONE.slice(4)
 return [seat]+order+(wing.controls() if seat==3 and roles[3]==net.visit else NONE.slice(4))

func _snapshot()->Dictionary:
 # Keep the crew checkpoint alive without advertising a cabin or instruments.
 if captain and not bridge.personal_ship():return {"roles":[net.visit,"","",""],"reply":{}}
 var a=ship.flight.avionics
 var state={"roles":roles.duplicate(),"reply":feedback.duplicate(true),"sector":a.sector,"pips":a.pips.duplicate(),"shield":a.shield,"target":a.target,"cell":a.plant.cell,"hull":a.plant.fighter,"kite":[]}
 # WorldSession runs during pause, before assign() gets its first physics tick.
 if captain:state.roles[0]=net.visit
 if wing.active:
  var v=wing.position-a.ORIGINS[a.sector]
  var q=wing.quaternion
  var delta=ship.flight.location-wing.position
  state.kite=[v.x,v.y,v.z,q.x,q.y,q.z,q.w,wing.speed.length(),delta.x,delta.y,delta.z,int(wing.returning)]
 if not ship.art.trim.industrial:
  var loader=ship.bay
  state.loader=[loader.clock,int(loader.inbound),int(loader.turn_on_entry)] if loader.actor==wing else []
 if bridge.field.site>=0:state.field=bridge.field.snapshot()
 state.systems=[roundi(a.hull),roundi(a.heat),roundi(a.engine),roundi(a.weapon),roundi(a.shield_capacity()),roundi(100*a.supply())]
 var part:String=a.plant.bypass if a.plant.bypass else a.plant.weakest()
 state.alert=[ceili(a.incoming),ceili(a.defence_cooldown),ceili(a.designation),
  a.plant.PARTS.find(part)+1,roundi(a.plant.health.get(part,100.)),ceili(a.plant.boost_left),ceili(a.plant.cooldown),
  int(a.hostile_id>=0 and a.disabled_time<=0 and a.range_to(a.hostile_id)<650 and a.watch.available(a))]
 if bridge.field.site<0 and a.sky:state.space=a.sky.cabin()
 state.vessel=bridge.vessel();state.ashore=bridge.ashore.duplicate()
 return state

func _presence_only()->bool:
 leave()
 roles=[net.host,"","",""]
 telemetry={"roles":roles,"reply":{}}
 if bridge.waiting or bridge.guest:bridge.decline(bridge.access_notice())
 return true

func _restore(data:Dictionary)->bool:
 if captain:return false
 var r=data.get("roles")
 if not r is Array or r.size()!=4 or r[0]!=net.host or not data.get("reply") is Dictionary:return false
 for id in r:
  if not id is String or (id and r.count(id)>1):return false
 if data.size()==2 and r==[net.host,"","",""] and data.reply.is_empty():return _presence_only()
 var a=ship.flight.avionics
 if not Session.numbers(data.get("pips"),3,4) or not Session.numbers(data.get("kite"),12,100000) and data.get("kite")!=[]:return false
 if data.get("loader",[])!=[]:
  var movement=data.loader
  if not Session.numbers(movement,3,ship.bay.Track.READY) or movement[0]<0 or not data.kite:return false
  for i in [1,2]:
   if movement[i]!=0 and movement[i]!=1:return false
 if not Session.numbers([data.get("sector"),data.get("shield"),data.get("target"),data.get("cell"),data.get("hull")],5,10000):return false
 if data.sector<0 or data.sector>=a.ORIGINS.size() or data.target< -1 or data.target>=a.CATALOG.size():return false
 if data.has("field") and not bridge.field.accepts(data.field):return false
 if data.has("vessel") and not bridge.valid_vessel(data):return false
 if data.has("systems"):
  if not Session.numbers(data.systems,6,100) or data.systems.min()<0:return false
 if data.has("alert"):
  if not Session.numbers(data.alert,8,100) or data.alert.min()<0:return false
  var limits:=[4,6,12,a.plant.PARTS.size(),100,10,28,1]
  for i in limits.size():
   if data.alert[i]!=int(data.alert[i]) or data.alert[i]>limits[i]:return false
 if data.has("space") and not a.sky.valid_cabin(data.space,int(data.sector)):return false
 var answer=data.reply.get(net.visit,[])
 if answer and (not answer is Array or answer.size()!=2 or not answer[1] is String):return false
 if not data.has("vessel"):return _presence_only()
 roles=r;telemetry=data
 if seat and roles[seat]==net.visit:
  if notice=="Connecting…":notice=""
  if answer and order[1]!=WAIT and answer[0]==order[0]:
   notice=answer[1].left(56);notice_until=Time.get_ticks_msec()+1800;order[1]=WAIT
 return true

func send(op:int,arg:=0):
 if not seat or roles[seat]!=net.visit:return
 order=[order[0]+1,op,arg];notice="Sending…"

# Keep existing claims first. A seated player wins over a late packet or a simultaneous claim.
func assign(poses:Dictionary,held:Dictionary={}):
 if captain and not bridge.personal_ship():
  roles=[net.visit,"","",""];feedback.clear()
  if wing.active:wing.orders=NONE.slice(4);wing.returning=true
  return
 var before=roles.duplicate()
 roles[0]=net.visit
 for i in range(1,4):
  if i<roster.size() and roles[i] and held.has(roles[i]):continue
  if i>=roster.size() or int(poses.get(roles[i],NONE)[0])!=i:roles[i]=""
 for id in poses:
  var index=int(poses[id][0])
  if index>0 and index<roster.size() and not roles[index] and id not in roles:roles[index]=id
 if before[3]!=roles[3] and wing.active:wing.returning=true
 if before!=roles:
  var tags=[]
  for i in range(1,4):
   if roles[i]:tags.append(Language.t(TITLES[i],"online")+"  ·  "+str(net.members.get(roles[i],Language.t("Crew","online"))))
  ship.notify("    /    ".join(tags) if tags else Language.t("You have control of all stations again.","crew-access"))
  var book:=Traits.current(ship)
  if ship.walker.seated:
   var radio=ship.flight.avionics
   radio.reply_time=Traits.value(book,"management","task_memory",radio.reply_time)
  else:ship.message_time=Traits.value(book,"management","task_memory",ship.message_time)
 for id in seen.keys():
  if not net.members.has(id):seen.erase(id);feedback.erase(id)
 for id in poses:
  var pose=poses[id]
  var serial=int(pose[1])
  if serial<=seen.get(id,0):continue
  seen[id]=serial
  if int(pose[2])!=WAIT:feedback[id]=[serial,command(id,int(pose[2]),int(pose[3]))]
 if wing.active or roles[3]:wing.orders=poses.get(roles[3],NONE).slice(4,13)

func command(peer:String,op:int,arg:int)->String:
 if captain and not bridge.personal_ship():return "Station released"
 var owners=duties(roles)
 var a=ship.flight.avionics
 if peer.is_empty() or peer==roles[0] or not peer in roles:return "Station released"
 if op==COURSE and peer==owners[1] and arg in a.Regions.BERTH_CONTACT:
  if ship.flight.remote_helm or ship.flight.autopilot.active():return "Helm busy"
  if a.navigate_to(arg):
   ship.notify(Language.t("The navigator set course for %s.","crew-access")%a.CATALOG[arg].name)
   return "Course set"
  return "Course unavailable"
 if op==POWER and peer==owners[2] and arg in [0,1,2]:
  a.distribute(arg);return a.reply
 if op==MARK and peer==owners[1]:
  a.designate();return a.reply
 if op==INTERCEPT and peer==owners[2]:
  a.intercept(peer);return a.reply
 if op==BYPASS and peer==owners[2]:
  a.bypass();return a.reply
 if op==LAUNCH and peer==roles[3] and not ship.fighter.active:
  var reason=wing.deploy()
  return reason if reason else "Fighter launched"
 if op==RECOVER and peer==roles[3] and wing.active:wing.returning=true;return "Returning"
 return "Control unavailable"

func tick(dt:float):
 bridge.step(dt)
 if captain and group and net.admitted and not net.releasing and net.is_host():
  var fresh={}
  var held={}
  var now_ms:=Time.get_ticks_msec()
  for id in net.poses:
   if not net.members.has(id) or not net.last_seen.has(id):continue
   var age:int=now_ms-net.last_seen[id]
   if age<1200:fresh[id]=net.poses[id]
   # A brief stall must not evict a seated pilot. No commands, steering
   # or firing from a stale pose while the reservation is held.
   elif age<Session.SILENCE_MS:held[id]=true
  assign(fresh,held)
 elif captain and roles[0]:
  roles=["","","",""];feedback.clear();seen.clear()
  if wing.active:wing.returning=true
 if seats and displayed!=roles:
  displayed=roles.duplicate()
  for i in seats.size():
   var occupant=roles[i+1]
   seats[i].get_node("Post").text=net.members.get(occupant,"Crew").left(12) if occupant else ["NAV","SYS"][i]
 if wing.active:wing.step(dt)
 else:ship.fighter.step(dt)
 if bridge.guest or ship.bay.remote_away:ship.bay.follow_peer(self,dt)
 if not seat:return
 var now=Time.get_ticks_msec()
 if roles[seat]==net.visit:requested_at=now
 if not net.admitted or net.releasing or now-net.last_snapshot>Session.SILENCE_MS or (roles[seat]!=net.visit and (roles[seat] or now-requested_at>1550)):
  leave();ship.notify(Language.t("Station unavailable. Try again.","crew-access"));return
 if order[1]==WAIT and now>notice_until and notice!="Connecting…":notice=""
 panel.tick(dt)
