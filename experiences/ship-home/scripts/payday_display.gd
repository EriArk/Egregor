# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local set dressing at the real workbench and collection desk. This is a
## labelled shipping case or a reading, never another item the player can take.
const Plate=preload("fabricator_plate.gd")
const INK=Color("12333c")
const COPPER=Color("d0804f")
const IVORY=Color("ffe6ad")
const AQUA=Color("57e8c6")
var parts:Array[Node3D]=[]
var key:=""
var stamp:Label3D
var stamped_at:=-1

func clear():
 for root in parts:
  if is_instance_valid(root):
   root.hide();root.queue_free()
 parts.clear();key="";stamp=null;stamped_at=-1

func update(logbook):
 var h=logbook.ship
 var f=h.flight
 var site:int=h.passage_site() if h.outside and not h.crew.bridge.guest else -1
 if site<0:
  clear();return
 var berth:int=h.visit_berth()
 var room=f.station_rooms.get(berth)
 var delivered:bool=logbook.shipment_here(site)
 var bench:Node3D
 if room and is_instance_valid(room.workbench):
  bench=room.workbench
 elif delivered and f.quay_desks.has(berth):
  # The registered shift node stays on the quay even when its actor sleeps.
  # Only the fixed counter owns a shelf, never the actor or a nearby depot.
  var worker=f.quay_workers.get(berth)
  var row:Dictionary=logbook.facts.delivery
  if is_instance_valid(worker) and row.fee>0 and not row.cargo.is_empty():
   var quay:Node3D=worker.get_parent()
   if quay and quay.has_meta(&"payday_shelf") and quay.is_visible_in_tree():bench=quay
 if not bench:
  clear();return
 var id:String=str(bench.get_instance_id())+"/"+logbook.t("First pay")
 if id!=key:
  clear();key=id
  if delivered:
   crate(logbook,bench,logbook.facts.delivery)
  if room and room.port==f.lab.SITE and logbook.facts.has("study"):
   reading(logbook,f.lab,logbook.facts.study)
 # The warehouse may draw from this lot while the captain is still here.
 if is_instance_valid(stamp) and stamped_at!=f.avionics.world.now:
  stamped_at=f.avionics.world.now
  var status:String=logbook.received_note(site,true)
  if stamp.text!=status:letter(stamp,status,.445,.072)

func anchor(place:Node3D,at:Vector3)->Node3D:
 var root:=Node3D.new()
 place.add_child(root);root.position=at
 parts.append(root)
 return root

func letter(tag:Label3D,caption:String,width:float,height:float):
 tag.text=caption.replace("\n"," ").replace("\r"," ")
 tag.pixel_size=minf(height/48.,width/maxf(1.,tag.font.get_string_size(tag.text,0,-1,48).x))

func mark(root:Node3D,face:Font,at:Vector3,caption:String,width:float,height:float,tint:Color)->Label3D:
 var tag:=Label3D.new()
 root.add_child(tag)
 tag.position=at;tag.modulate=tint;tag.double_sided=false;tag.outline_size=0
 tag.font=face;tag.font_size=48
 letter(tag,caption,width,height)
 return tag

func crate(logbook,bench,row:Dictionary):
 var face:Font=logbook.coach.trip.font()
 var root:=anchor(bench,Vector3(-1.66,.018,.82))
 var on_quay:bool=bench.has_meta(&"payday_shelf")
 if on_quay:
  # The straps end .005 above the case origin. Seat them on the worktop.
  const FIT:=.8
  var shelf:Vector3=bench.get_meta(&"payday_shelf")
  root.position=shelf-Vector3.UP*(.005*FIT)
  root.rotation.y=PI
  root.scale=Vector3.ONE*FIT
 var art=logbook.ship.flight.art
 # A sealed case rests beside the stock panel, off the clerk's patrol.
 art.box(root,Vector3(0,.29,0),Vector3(.71,.52,.53),Color("ce7737"))
 for y in [.06,.54]:
  art.box(root,Vector3(0,y,0),Vector3(.735,.09,.557),INK)
 for x in [-.285,.285]:
  art.box(root,Vector3(x,.29,0),Vector3(.085,.57,.576),COPPER)
  for y in [.065,.50]:art.box(root,Vector3(x,y,.293),Vector3(.1,.094,.025),IVORY)
 art.box(root,Vector3(0,.31,.273),Vector3(.475,.224,.028),INK)
 art.box(root,Vector3(0,.12,.277),Vector3(.34,.026,.026),AQUA,false,true)
 art.batch_static(root)
 mark(root,face,Vector3(0,.354,.291),row.call,.43,.071,IVORY)
 mark(root,face,Vector3(0,.267,.291),logbook.cargo_label(row),.43,.061,AQUA)
 stamp=mark(root,face,Vector3(0,.589,0),"",.445,.072,IVORY)
 stamp.rotation.x=-PI*.5
 if on_quay:
  # Match the quay sign and disappear before the counter's distant cutoff.
  for part in root.get_children():
   if part is GeometryInstance3D:part.visibility_range_end=42.

func reading(logbook,lab,row:Dictionary):
 # On the existing measuring pad, between the front scale and the jars.
 var root:=anchor(lab,Vector3(-.304,1.325*lab.BENCH_TOP/1.22,17.106))
 root.rotation.y=PI
 var art=logbook.ship.flight.art
 var face:Font=logbook.coach.trip.font()
 art.box(root,Vector3(0,.25,0),Vector3(.61,.426,.073),INK)
 art.box(root,Vector3(0,.045,0),Vector3(.584,.09,.084),COPPER)
 art.box(root,Vector3(0,.447,0),Vector3(.53,.019,.08),AQUA,false,true)
 mark(root,face,Vector3(0,.373,.043),logbook.study_label(row),.53,.054,AQUA)
 var slot:int=Plate.SAMPLE_KEYS.find(row.id)
 var x:=0.
 if slot>=0:
  # The atlas depicts the identified species or ore. Custody stays aboard.
  var icon:=Sprite3D.new()
  icon.texture=Plate.SPECIMENS;icon.region_enabled=true
  icon.region_rect=Rect2(Vector2(slot%4,floori(slot/4.))*224,Vector2.ONE*224)
  icon.pixel_size=.194/224.;icon.double_sided=false
  root.add_child(icon);icon.position=Vector3(-.185,.213,.043)
  x=.095
 mark(root,face,Vector3(x,.265,.043),logbook.study_name(row),.54-2*x,.077,IVORY)
 mark(root,face,Vector3(x,.153,.043),row.call,.54-2*x,.065,AQUA)
