# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local set dressing at the real workbench and collection desk. This is a
## labelled shipping case or a reading, never another item the player can take.
const INK=Color("12333c")
const COPPER=Color("d0804f")
const IVORY=Color("ffe6ad")
const AQUA=Color("57e8c6")
var parts:Array[Node3D]=[]
var key:=""

func clear():
 for root in parts:
  if is_instance_valid(root):
   root.hide();root.queue_free()
 parts.clear();key=""

func update(logbook):
 var h=logbook.ship
 var f=h.flight
 var site:int=h.passage_site() if h.outside and not h.crew.bridge.guest else -1
 var room=f.station_rooms.get(h.visit_berth())
 if site<0 or not room or not is_instance_valid(room.workbench):
  clear();return
 var id:String=str(room.get_instance_id())+"/"+logbook.t("First pay")
 if id==key:return
 clear();key=id
 if logbook.shipment_here(site):
  crate(logbook,room.workbench,logbook.facts.delivery)
 if room.port==f.lab.SITE and logbook.facts.has("study"):
  reading(logbook,f.lab,logbook.facts.study)

func anchor(place:Node3D,at:Vector3)->Node3D:
 var root:=Node3D.new()
 place.add_child(root);root.position=at
 parts.append(root)
 return root

func mark(root:Node3D,face:Font,at:Vector3,caption:String,width:float,height:float,tint:Color):
 var tag:=Label3D.new()
 root.add_child(tag)
 tag.position=at;tag.modulate=tint;tag.double_sided=false;tag.outline_size=0
 tag.font=face;tag.font_size=48
 tag.text=caption.replace("\n"," ").replace("\r"," ")
 tag.pixel_size=minf(height/48.,width/maxf(1.,face.get_string_size(tag.text,0,-1,48).x))

func crate(logbook,bench,row:Dictionary):
 var face:Font=logbook.coach.trip.font()
 var root:=anchor(bench,Vector3(-1.66,.018,.82))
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
 mark(root,face,Vector3(0,.354,.291),row.call,.43,.071,IVORY)
 mark(root,face,Vector3(0,.267,.291),"%d × %s"%[row.units,logbook.t(row.cargo)],.43,.061,AQUA)

func reading(logbook,lab,row:Dictionary):
 var root:=anchor(lab,Vector3(-.21,.665,17.02))
 root.rotation.y=PI
 var art=logbook.ship.flight.art
 var face:Font=logbook.coach.trip.font()
 art.box(root,Vector3(0,.25,0),Vector3(.61,.426,.073),INK)
 art.box(root,Vector3(0,.058,0),Vector3(.666,.086,.15),COPPER)
 art.box(root,Vector3(0,.447,0),Vector3(.53,.019,.08),AQUA,false,true)
 for i in 11:
  var height:=.023+.053*absf(sin(i*2.25))
  art.box(root,Vector3(.217-.043*i,.366,.042),Vector3(.022,height,.01),AQUA,false,true)
 mark(root,face,Vector3(0,.265,.043),logbook.t(row.id.capitalize()),.53,.078,IVORY)
 mark(root,face,Vector3(0,.15,.043),row.call,.53,.065,AQUA)
