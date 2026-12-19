# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lazy, local shore fixtures. Reuse the same actor, palette and physical scale as the saloon.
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

func actor(root:Node3D,yaw:float,engineer:=false) -> void:
 var node:=Node3D.new();root.add_child(node);node.rotation.y=yaw
 Resident.dress(node,"OldClassy_Male" if engineer else T.MODEL,Color("bf8552") if engineer else T.COAT,Resident.PASSENGER_HEIGHT)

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
   actor(node,PI)
   kit.position=Vector3(.52,.012,-.175)
   art.box(kit,U*.12,Vector3(.59,.24,.39),art.WALNUT)
   art.box(kit,U*.236,Vector3(.61,.061,.413),art.BRASS)
   art.label(kit,"ORCHARD",Vector3(0,.122,-.204),PI,19,art.PAPER)
   art.box(kit,U*.27,Vector3(.563,.016,.382),art.WALNUT)
   for i in 2:sprig(art,kit,Vector3(.279*(i-.5),.27,0),i)
  "thanks":
   actor(node,-PI*.61)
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
   art.box(kit,U*.165,Vector3(.44,.33,.55),Color("c86439"))
   for z in [-.17,.17]:art.box(kit,Vector3(0,.168,z),Vector3(.46,.35,.056),art.PAPER)
   art.beam(kit,U*.333,U*.446,.071,Color("70ebcd"),true)
   art.label(kit,"LOG  03",Vector3(-.23,.162,0),-PI*.5,17,art.PAPER)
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
 Resident.dress(person,model,coat,Resident.PASSENGER_HEIGHT)
 var box:=Node3D.new();actor_node.add_child(box)
 box.position=Vector3(0,0,-.51);box.rotation.y=-PI*.5
 art.box(box,U*.263,Vector3(.67,.526,.26),art.WALNUT)
 art.box(box,U*.54,Vector3(.72,.035,.29),art.BRASS)
 art.label(box,str(t[1]).to_upper(),Vector3(0,.405,.138),0,27,art.PAPER)
 var caption:="PORT LETTERS"
 if progress.get("step",0)>=3:
  caption=t[6+int(progress.path)][4]
  # The two versions leave different pennants by the mail slot.
  var flag:=Color("efa14e") if progress.path==0 else Color("65dbce")
  art.beam(box,Vector3(.24,.55,0),Vector3(.24,1.14,0),.015,art.BRASS)
  for j in 4:
   art.box(box,Vector3(.134-.047*j,1.044-.04*j,0),Vector3(.19+.094*j,.04,.018),flag)
 else:
  art.box(box,Vector3(0,.58,0),Vector3(.29,.04,.15),art.PAPER)
  art.box(box,Vector3(0,.605,0),Vector3(.054,.023,.054),coat)
 art.label(box,caption,Vector3(0,.24,.14),0,13,art.PAPER)

func sync(h) -> void:
 var site:int=h.passage_site() if h.outside and not h.crew.bridge.guest else -1
 sync_visitor(h,site)
 var m:=T.journey(h.flight.avionics.world)
 var status:String="home" if m.has("arrived") else ("away" if m.has("boarded") or m.has("arranged") else "waiting")
 if site==last_site and phase==status:return
 last_site=site;phase=status
 if site==T.ORCHARD:
  if not objects.has("recorder"):build(h,"recorder",h.flight.fishing_spots[1]+Vector3(-.817,.11,-7.94))
  if status=="waiting" and not objects.has("met"):build(h,"met",h.lines[1].gate(site)+Vector3(1.954,0,.841))
 elif site==T.COUNCIL and not objects.has("mechanic"):
  build(h,"mechanic",h.lines[2].gate(site)+Vector3(-1.673,0,1.437))
  build(h,"archive",h.lines[2].gate(site)-Court.PIER+Court.RECORDS+Vector3(2.81,0,-1.04))
 elif site==T.ATOLL and status=="home" and not objects.has("thanks"):
  build(h,"thanks",h.lines[2].gate(site)-Court.QUAY+Vector3(-55.41,0,36.37))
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

func interact(h,key:String) -> void:
 if nearby(h)!="orchard/"+key:return
 h.walker.walking=false;h.walker.velocity=Vector3.ZERO
 h.walker.acknowledge(focus(key))
 var w=h.flight.avionics.world
 if key=="letters":
  var desk=h.computer
  desk.portable=true;desk.open(desk.LETTERS,0)
  desk.mail_back=-1
  var choice:int=desk.items.find_custom(func(row):return row.get("key")==visitor_key)
  if choice>=0:desk.select(choice);desk.activate()
  h.get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  return
 var m:Dictionary=T.journey(w) if key=="met" else w.record.memories
 var msg:="" if m.has(key) else Desk.submit(h,key)
 if not m.has(key):h.notify(msg);return
 var pc=h.computer
 pc.portable=true;pc.open(pc.THROUGH,0)
 if key in T.CLUES:Desk.focus(pc,key)
 pc.notice.text=msg
 h.get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
