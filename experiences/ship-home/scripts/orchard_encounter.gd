# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lazy, local shore fixtures. Reuse the same actor, palette and physical scale as the saloon.
const Page=preload("conversations/page.gd")
const PostChat=preload("conversations/post.gd")
const Pier=preload("pier03/plan.gd")
const T=preload("orchard_passage.gd")
const Desk=preload("orchard_desk.gd")
const Resident=preload("port_resident.gd")
const Court=preload("meridian_plan.gd")
const U:=Vector3.UP
const ACTIONS:={"letters":"Port letters","met":"Talk to Sella","recorder":"Read flight recorder","mechanic":"Ask about the trial run",
 "archive":"Read trial timetable","thanks":"Visit Sella"}
var objects:Dictionary={}
var last_site:=-1
var phase:=""
var fruit:Node3D
var gardener:Node3D
const CANAL_YAW:=-PI*.61
var last_mail_check:=-1
var mail_owner:=""

# Wait a full local cycle after the reunion. The window opens again on the
# next quiet visit ashore if the captain was busy or the save failed.
func invitation(h,site:int,m:Dictionary)->void:
 if site<0 or not m.has("thanks") or m.has("invited"):return
 var w=h.flight.avionics.world
 if mail_owner==h.profile and last_mail_check==w.now:return
 if w.replays.has(T.CASE) or not h.store.writable or h.store.owner!=h.profile or not h._free_look():return
 if h.flight.mode!=h.flight.Mode.BERTH or h.flight.remote_helm or h.walker.seated or h.crew.seat or not w.passage.is_empty():return
 mail_owner=h.profile;last_mail_check=w.now
 var day:int=preload("island_biome.gd").describe("glass-atoll","atoll").cycle
 if w.now<int(m.thanks)+day:return
 var before:Dictionary=h.store.region_state
 m.invited=w.now
 if h.store.save(h.rows):h.notify(T.t(h,"Nila invites you for apples by the canal."))
 else:
  m.erase("invited");h.store.region_state=before

func harvest(art,node:Node3D):
 fruit=Node3D.new();node.add_child(fruit)
 fruit.position=Vector3(.085,.015,-.625);fruit.rotation.y=-.19
 art.box(fruit,U*.028,Vector3(.48,.042,.442),Color("70442e"))
 for side in [-1.,1.]:
  for i in 3:
   var y:=.061+i*.074
   art.box(fruit,Vector3(.226*side,y,0),Vector3(.035,.06,.427),Color("cc8552"))
   art.box(fruit,Vector3(0,y,.198*side),Vector3(.438,.06,.039),Color("d79b61"))
  art.box(fruit,Vector3(.22*side,.289,0),Vector3(.016,.19,.07),art.BRASS)
 art.box(fruit,U*.387,Vector3(.472,.031,.059),art.BRASS)
 for i in 6:
  var p:=Vector3((i%3-1)*.132,.225+.019*sin(i*2.),(-.083 if i<3 else .083))
  oval(art,fruit,p,Vector3(.07,.065,.072),Color("eb5440") if i%3 else Color("ffbc55"))
  art.beam(fruit,p,p+U*.095,.007,art.WALNUT)
  oval(art,fruit,p+Vector3(.022,.081,0),Vector3(.027,.009,.015),Color("90ce66"),.37)
 art.batch_static(fruit)
 fruit.visible=false

func actor(root:Node3D,yaw:float,engineer:=false,hands_free:=false) -> Node3D:
 var node:=Node3D.new();root.add_child(node);node.rotation.y=yaw
 root.set_meta("host",node)
 Resident.dress(node,"OldClassy_Male" if engineer else T.MODEL,Color("bf8552") if engineer else T.COAT,Resident.PASSENGER_HEIGHT,
  "meridian/engineer" if engineer else T.PARTY+"/0","fitter" if engineer else "attendant",hands_free)
 return node

func oval(art,base:Node3D,at:Vector3,radius:Vector3,color:Color,tilt:=0.,yaw:=0.) -> void:
 var mesh:=SphereMesh.new()
 mesh.radial_segments=10;mesh.rings=5
 var part:=MeshInstance3D.new();base.add_child(part)
 part.mesh=mesh;part.position=at;part.rotation=Vector3(0,yaw,tilt)
 part.material_override=art.material(color);part.scale=radius*2.

func sprig(art,base:Node3D,p:Vector3,k:int) -> void:
 var stem:=p+U*(.38+.038*k)+Vector3(.025*(1-2*k),0,0)
 var fork:=p.lerp(stem,.44)
 art.beam(base,p,fork,.017,art.WALNUT)
 art.beam(base,fork,stem,.011,art.WALNUT)
 for j in 7:
  var a:=j*2.4+k
  var at:=fork.lerp(stem,j/7.)
  var dir:=Vector3(cos(a),0,sin(a))
  var tip:=at+dir*(.082-.006*j)+U*.04
  art.beam(base,at,tip,.0055,art.WALNUT)
  for side in [-1.,1.]:
   var yaw:float=a+side*.71
   var leaf:=tip+Vector3(cos(yaw),.44,sin(yaw))*.043
   oval(art,base,leaf,Vector3(.068,.014,.032),Color("acd665") if side>0. else Color("419463"),.41,-yaw)
  if j in [1,3,6]:
   var apple:=tip+dir*.018-U*.035
   oval(art,base,apple,Vector3(.034,.033,.034),Color("e76242") if k==0 else Color("f2b348"))
   art.beam(base,tip,apple+U*.022,.0036,art.WALNUT)

func build(h,key:String,where:Vector3) -> void:
 var node:=Node3D.new()
 h.flight.sector_nodes[T.R.CONTACTS[T.STOPS[key]].sector].add_child(node)
 node.position=where;objects[key]=node
 var art=h.art
 var kit:=Node3D.new();node.add_child(kit)
 match key:
  "met":
   actor(node,PI+deg_to_rad(10.))
   kit.position=Vector3(.816,.012,-.28)
   art.box(kit,U*.12,Vector3(.59,.24,.39),art.WALNUT)
   art.box(kit,U*.236,Vector3(.61,.061,.413),art.BRASS)
   art.label(kit,"ORCHARD",Vector3(0,.122,-.204),PI,19,art.PAPER)
   art.box(kit,U*.27,Vector3(.563,.016,.382),art.WALNUT)
   for i in 2:sprig(art,kit,Vector3(.279*(i-.5),.27,0),i)
  "thanks":
   gardener=actor(node,CANAL_YAW,false,true)
   harvest(art,node)
   for i in 2:
    var pot:=Node3D.new();kit.add_child(pot)
    pot.position=Vector3(.61,0,.63*(1-2*i))
    art.cylinder(pot,U*.174,.226,.348,Color("ae5846"),.312)
    art.cylinder(pot,U*.354,.325,.074,art.PAPER)
    art.cylinder(pot,U*.395,.288,.02,art.WALNUT)
    var tree:=Node3D.new();pot.add_child(tree);tree.position=U*.39
    sprig(art,tree,Vector3.ZERO,i)
    tree.scale=Vector3.ONE*(2.57+.36*i)
  "mechanic":
   actor(node,PI*.52,true)
   art.box(kit,Vector3(0,.177,.53),Vector3(.47,.34,.51),Color("386573"))
   for z in [.39,.67]:art.box(kit,Vector3(0,.185,z),Vector3(.5,.36,.042),art.BRASS)
  "recorder":
   # The enamel trunk is part of the pier, with this data lamp clipped to its lid.
   kit.rotation.y=-.16
   kit.position=Vector3(.197,.469,.018)
   art.box(kit,U*.047,Vector3(.134,.094,.19),art.TRIM)
   art.box(kit,U*.091,Vector3(.141,.018,.199),art.BRASS)
   art.beam(kit,U*.10,U*.169,.048,Color("70ebcd"),true)
  "archive":
   art.cylinder(kit,U*.437,.21,.876,art.TRIM,.123)
   art.box(kit,U*1.05,Vector3(1.08,.58,.19),art.WALNUT)
   art.box(kit,U*1.05+Vector3.BACK*.1,Vector3(.99,.51,.032),art.TRIM)
   art.label(kit,"TRIAL   /   03",Vector3(0,1.156,.122),0,24,art.PAPER)
   for i in 3:art.box(kit,Vector3(0,1.045-.074*i,.125),Vector3(.73 if i!=1 else .135,.019,.019),art.BRASS if i==1 else Color("74ddcb"),false,true)
 art.batch_static(kit)

# One local visitor beside the island workroom. Keep the sales counter and
# landing lane clear. Release the model when switching piers or boarding.
const Post=preload("personal_post.gd")
const STOOP:=Vector3(2.43,.02,-2.27)
var visitor_key:=""
var visitor_state:=""

func sync_visitor(h,site:int) -> void:
 var key:=""
 var room
 if site<0 and visitor_key=="":return
 var record=h.flight.avionics.world.record
 if site>=0 and h.flight.workrooms.has(h.visit_berth()):
  room=h.flight.workrooms[h.visit_berth()]
  if room.parent.to_global(STOOP).distance_squared_to(h.walker.global_position)<32.*32.:
   for id in Post.Stories.TALES:
    if Post.Stories.TALES[id][2]==site and Post.ready(record,id):
     key=id;break
 if key=="" and visitor_key=="":return
 var progress:Dictionary=record.post.get(key,{})
 var stamp:="%s/%d/%d"%[key,progress.get("step",0),progress.get("path",-1)]
 if visitor_state==stamp and (key=="" or (is_instance_valid(objects.get("letters")) and objects.letters.get_parent()==room.parent)):return
 visitor_key=key;visitor_state=stamp
 if is_instance_valid(objects.get("letters")):
  objects.letters.hide();objects.letters.queue_free()
 objects.erase("letters")
 if key=="":return
 var actor_node:=Node3D.new()
 room.parent.add_child(actor_node);actor_node.position=STOOP
 objects.letters=actor_node
 var person:=Node3D.new();actor_node.add_child(person)
 person.rotation.y=-PI*.5
 var model:String={"shoal":"Casual_Female","hem":"OldClassy_Male","margin":"Kimono_Female"}.get(key,"Casual_Female")
 var art=h.art
 var t:Array=Post.Stories.TALES[key]
 var coat:=Color.from_hsv(fposmod(.328*site,1.),.56,.76)
 Resident.dress(person,model,coat,Resident.PASSENGER_HEIGHT,"correspondent/"+key)
 var box:=Node3D.new();actor_node.add_child(box)
 box.position=Vector3(0,0,-.51);box.rotation.y=-PI*.5
 art.box(box,U*.263,Vector3(.67,.526,.26),art.WALNUT)
 art.box(box,U*.54,Vector3(.72,.035,.29),art.BRASS)
 art.label(box,Post.display_writer(t[1]).to_upper(),Vector3(0,.405,.138),0,27,art.PAPER)
 var caption:=Post.caption("Port letters").to_upper()
 if progress.get("step",0)>=3:
  caption=Post.caption(t[6+int(progress.path)][4])
  # The two versions leave different pennants by the mail slot.
  var flag:=Color("efa14e") if progress.path==0 else Color("65dbce")
  art.beam(box,Vector3(.24,.55,0),Vector3(.24,1.14,0),.015,art.BRASS)
  for j in 4:
   art.box(box,Vector3(.134-.047*j,1.044-.04*j,0),Vector3(.19+.094*j,.04,.018),flag)
 else:
  art.box(box,Vector3(0,.58,0),Vector3(.29,.04,.15),art.PAPER)
  art.box(box,Vector3(0,.605,0),Vector3(.054,.023,.054),coat)
 art.label(box,caption,Vector3(0,.24,.14),0,13,art.PAPER)

# Greet Nila as she pauses on the way to the bakery. Keep the interaction
# anchor and both planters in place as Sella turns back to the footpath.
func turn_to_visitor(nila,delta:float)->void:
 var yaw:=CANAL_YAW
 if nila.visible and nila.paused_at>=0:
  var gap:Vector3=gardener.get_parent().to_local(nila.global_position)
  if gap.length()<2.55:yaw=atan2(gap.x,gap.z)
 gardener.rotation.y=rotate_toward(gardener.rotation.y,yaw,4.2*delta)

func sync(h) -> void:
 var site:int=h.passage_site() if h.outside and not h.crew.bridge.guest else -1
 sync_visitor(h,site)
 var m:=T.journey(h.flight.avionics.world)
 invitation(h,site,m)
 if is_instance_valid(fruit):fruit.visible=m.has("invited")
 var status:String="home" if m.has("arrived") else ("away" if m.has("boarded") or m.has("arranged") else "waiting")
 if site==T.ATOLL and status=="home" and is_instance_valid(gardener):
  turn_to_visitor(h.flight.atoll.neighbours[0],h.get_physics_process_delta_time())
 if site==last_site and phase==status:return
 last_site=site;phase=status
 if site==T.ORCHARD:
  if not objects.has("recorder"):build(h,"recorder",Pier.frame(h.flight)*Pier.RECORDER)
  if status=="waiting" and not objects.has("met"):build(h,"met",Pier.frame(h.flight)*Pier.SELLA)
 elif site==T.COUNCIL and not objects.has("mechanic"):
  build(h,"mechanic",h.lines[2].gate(site)+Vector3(-1.673,0,1.437))
  build(h,"archive",h.lines[2].gate(site)-Court.PIER+Court.RECORDS+Vector3(2.81,0,-1.04))
 elif site==T.ATOLL and status=="home" and not objects.has("thanks"):
  build(h,"thanks",h.lines[2].gate(site)-Court.QUAY+Vector3(-55.41,0,36.37))
  fruit.visible=m.has("invited")
 for key in objects:
  var node:Node3D=objects[key]
  if key=="letters":continue
  node.visible=T.STOPS[key]==site and (key!="met" or status=="waiting") and (key!="thanks" or status=="home")
  node.process_mode=Node.PROCESS_MODE_INHERIT if node.visible else Node.PROCESS_MODE_DISABLED

func nearby(h) -> String:
 if not h.outside or h.crew.bridge.guest:return ""
 var foot:Vector3=h.walker.global_position
 for key in objects:
  var node:Node3D=objects[key]
  if node.visible and node.is_visible_in_tree() and node.global_position.distance_squared_to(foot)<1.55*1.55:
   return "orchard/"+key
 return ""

func focus(key:String) -> Vector3:
 return objects[key].global_position+U*(.45 if key=="recorder" else 1.)

# The physical meeting still records its existing witness. Route selection,
# booking and letters remain inside the original desks and their save guards.
func interact(h,key:String) -> void:
 if h.speech.visible or nearby(h)!="orchard/"+key:return
 if key=="letters" and h.computer.visible:return
 h.walker.velocity=Vector3.ZERO
 h.walker.acknowledge(focus(key))
 var w=h.flight.avionics.world
 var speaker:Node3D=objects[key]
 if key=="letters":
  var who:="correspondent/"+visitor_key
  var state:Dictionary=w.record.post.get(visitor_key,{})
  var lines:=PostChat.pages(visitor_key,state,h.speech.visits(who))
  var opts:={"choices":[{"id":"open","title":Page.t("Read the letter")}],"done":_letter.bind(h,speaker,visitor_key)}
  if h.speech.begin(who,PostChat.title(visitor_key),lines,speaker,opts):
   Resident.speak(speaker.get_child(0))
  return
 var m:Dictionary=T.journey(w) if key=="met" else w.record.memories
 var msg:="" if m.has(key) else Desk.submit(h,key)
 # A rejected write restores a different dictionary. Never read the stale
 # pre-rollback handle to decide whether a meeting actually took place.
 m=T.journey(w) if key=="met" else w.record.memories
 if not m.has(key):h.notify(msg);return
 if key not in ["met","thanks","mechanic"]:
  _story("open",h,key,speaker,msg)
  return
 var worker:=key=="mechanic"
 var identity:="meridian/engineer" if worker else T.PARTY+"/0"
 var title:=Page.t("Pier mechanic" if worker else "Sella")
 var words:String
 if worker:
  words=T.t(h,T.CLUES.mechanic[2])
  if h.speech.visits(identity)>0:words=Page.t("You know, I still can’t get that open door out of my head.")+" "+words
 elif key=="thanks":
  if m.has("invited"):
   words=Page.t("Got a minute? Come and look at our apples.")+" "+Page.t("Nila saves the golden ones for the bakers. I keep sneaking a slice. They won’t miss one, will they?")
  else:
   words=T.t(h,"“A little piece of our orchard, just as I promised Nila. Thank you for getting us here.”" if h.speech.visits(identity)==0 else T.NOTE)
 else:
  words=T.t(h,"“Oh, you’re back! See? Both little trees are doing fine. Any luck finding us a way across?”" if m.has("later") or h.speech.visits(identity)>0 else Desk.request(w))
 var portrait:Node3D=speaker.get_meta("host")
 var action:=Page.t("Plan the crossing" if key=="met" else "See the log")
 var replies:=[{"id":"open","title":action}]
 if h.speech.begin(identity,title,Page.sections(words),portrait,{"choices":replies,"mood":"pleased" if key=="thanks" else "curious","done":_story.bind(h,key,speaker,msg)}):
  Resident.speak(portrait)

func _letter(reply:String,h,speaker:Node3D,key:String)->void:
 if reply!="open" or not is_instance_valid(speaker) or visitor_key!=key:return
 if speaker!=objects.get("letters") or nearby(h)!="orchard/letters":return
 var desk=h.computer
 h.walker.walking=false
 desk.portable=true;desk.open(desk.LETTERS,0)
 desk.mail_back=-1
 var choice:int=desk.items.find_custom(func(row):return row.get("key")==visitor_key)
 if choice>=0:desk.select(choice);desk.activate()
 h.get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _story(reply:String,h,key:String,speaker:Node3D,msg:String)->void:
 if reply!="open" or not is_instance_valid(speaker) or speaker!=objects.get(key):return
 if nearby(h)!="orchard/"+key or h.crew.bridge.guest:return
 h.walker.walking=false
 var pc=h.computer
 pc.portable=true;pc.open(pc.THROUGH,0)
 if key in T.CLUES:Desk.focus(pc,key)
 if key=="archive":pc.passage_story.play_archive()
 pc.notice.text=msg
 h.get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
