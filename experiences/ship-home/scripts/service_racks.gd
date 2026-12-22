# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Art=preload("res://scripts/interior.gd")
const Computer=preload("res://scripts/ship_computer.gd")
var bins:Array[Node3D]=[]
var packed_count:=0
var art:ShipInterior
var reader:=preload("cargo_reader.gd").new()
var consignment:=Node3D.new()
var fields:=Node3D.new()
var cargo:=Node3D.new()
var sockets:=Node3D.new()
var payloads:Dictionary={}
var mounts:Dictionary={}
var targets:Dictionary={}

func build_fixed(room:Node3D,builder:ShipInterior,radius:float) -> void:
 art=builder
 for rack in [cargo,sockets]:
  var angle:=deg_to_rad(271.0 if rack==cargo else 70.0)
  room.add_child(rack);rack.position=Vector3(sin(angle),0,cos(angle))*(radius-0.34);rack.rotation.y=angle+PI
  rack.scale=Vector3.ONE*(1.15 if rack==cargo else .82)
  art.box(rack,Vector3(0,1.00,0.07),Vector3(1.68,1.70,0.26),Art.NIGHT,true)
  for x in [-0.81,0.81]:
   art.box(rack,Vector3(x,1.00,0.19),Vector3(0.075,1.77,0.36),Art.TRIM,true)
   art.box(rack,Vector3(x,1.02,0.375),Vector3(0.026,1.53,0.012),Art.COPPER)
  art.box(rack,Vector3(0,1.80,0.21),Vector3(1.7,0.17,0.34),Art.WALNUT)
  art.label(rack,"CARGO HOLD" if rack==cargo else "SHIP MODULES",Vector3(0,1.80,0.386),0,29,Art.PAPER)
 # A recessed plinth and strip lights keep the compression bays legible at deck level.
 art.box(cargo,Vector3(0,.09,.21),Vector3(1.62,.17,.44),Art.TRIM,true)
 art.box(cargo,Vector3(0,.13,.44),Vector3(1.59,.026,.014),Art.BRASS)
 for y in [.41,1.07,1.69]:
  art.box(cargo,Vector3(0,y-.035,.33),Vector3(1.49,.022,.26),Art.TRIM)
  for x in [-.50,0.,.50]:
   art.box(cargo,Vector3(x,y-.052,.42),Vector3(.31,.009,.043),Art.LAMP,false,true)
 for y in [0.42,1.08]:
  art.box(cargo,Vector3(0,y,0.29),Vector3(1.56,0.07,0.39),Art.TRIM,true)
  art.box(cargo,Vector3(0,y,0.489),Vector3(1.54,0.026,0.015),Art.BRASS)
 for y in [.72,1.38]:
  art.faceplate(cargo,Vector3(0,y,.208),Vector2(1.48,.48),.039,Color("1c343b"))
  art.bezel(cargo,Vector3(0,y,.219),Vector2(1.48,.48),.039,.011,Art.TRIM)
  for x in [-.70,.70]:
   art.box(cargo,Vector3(x,y,.233),Vector3(.038,.28,.025),Art.COPPER)
  for x in [-.61,-.36,-.11,.11,.36,.61]:
   art.box(cargo,Vector3(x,y-.256,.366),Vector3(.018,.009,.24),Art.BRASS)
 targets.cargo=cargo.to_global(Vector3(0,1.03,0.46))
 targets["cargo-slot"]=cargo.to_global(Vector3(.64,1.08,.48))
 # Three physical columns and two rows. Looking down picks the lower handle.
 # Only this rack layout cares about the number of visible sockets.
 for i in mini(6,Computer.KITS.size()):
  var x:float=[-.49,.49,0.][i%3]
  var kit:String=Computer.KITS[i]
  var p:=Vector3(x,1.39 if i<3 else .72,.22);mounts[kit]=p
  art.faceplate(sockets,p,Vector2(.44,.49),.044,Color("15282c"))
  art.bezel(sockets,p+Vector3.BACK*.015,Vector2(.44,.49),.044,.021,Art.BRASS)
  for side in [-1,1]:
   art.box(sockets,p+Vector3(side*.175,0,.037),Vector3(.024,.38,.038),Art.TRIM)
  for tooth in 5:
   art.box(sockets,p+Vector3((tooth-2)*.045,-.106,.039),Vector3(.021,.084,.042),Art.COPPER)
  art.label(sockets,Computer.YardParts.FITTINGS[kit].label,p+Vector3(0,-.312,.015),0,14,Art.PAPER)
  targets[kit]=sockets.to_global(p+Vector3.BACK*.26)

func build_payloads() -> void:
 reader.build(cargo,art)
 cargo.add_child(fields)
 for y in [.72,1.38]:
  for x in [-.70,.70]:
   art.box(fields,Vector3(x,y,.249),Vector3(.018,.22,.012),Art.SEA_GLASS,false,true)
  for section in 11:
   art.box(fields,Vector3((section-5)*.115,y,.226),Vector3(.081,.008,.008),Color("3f9391"),false,true)
 art.batch_static(fields)
 cargo.add_child(consignment)
 consignment.position=Vector3(.05,.266,.31)
 for i in 4:
  var p:=Vector3((i-1.5)*.134,0,0)
  art.box(consignment,p,Vector3(.119,.156,.147),Art.ENAMEL)
  for x in [-.036,.036]:art.box(consignment,p+Vector3.RIGHT*x,Vector3(.008,.161,.152),Art.BRASS)
  art.box(consignment,p+Vector3(0,.02,.076),Vector3(.042,.016,.005),Art.SEA_GLASS,false,true)
 art.batch_static(consignment);consignment.hide()
 # Lower tier fills from the centre. Secondary layers only appear above
 # boxes that are already present, including when inventory shrinks.
 case_at(.035,.468,.535,.275,"c9814b")
 case_at(-.48,.468,.432,.388,"457274")
 case_at(.52,.468,.36,.207,"c3b69b")
 case_at(-.35,1.125,.58,.245,"93a49a")
 case_at(.49,1.125,.405,.397,"975449")
 case_at(.09,1.125,.255,.31,"657790")
 case_at(.015,.748,.376,.158,"50677b")
 case_at(.51,.680,.29,.203,"74918a")
 case_at(-.43,1.375,.357,.17,"ba8854")
 case_at(-.47,.861,.28,.121,"b99a65")
 case_at(.11,1.440,.24,.141,"c7c1a9")
 case_at(.46,1.527,.279,.097,"547674")
 for i in mini(6,Computer.KITS.size()):
  var kit:String=Computer.KITS[i]
  var item:=Node3D.new();sockets.add_child(item);item.position=mounts[kit];item.scale=Vector3(.55,.51,.69)
  art.box(item,Vector3(0,0,0.125),Vector3(0.565,0.83,0.22),[Art.ENAMEL,Color("98634f"),Color("517981"),Color("927047"),Color("556576"),Color("736283")][i])
  art.bezel(item,Vector3(0,0,0.238),Vector2(0.54,0.80),0.06,0.021,Art.BRASS)
  for y in [-0.23,0.23]:
   art.box(item,Vector3(0,y,0.30),Vector3(0.14,0.083,0.15),Art.TRIM)
  art.beam(item,Vector3(0,-0.25,0.375),Vector3(0,0.25,0.375),0.046,Art.BRASS)
  art.box(item,Vector3(0.16,0.28,0.24),Vector3(0.075,0.025,0.014),Art.SEA_GLASS,false,true)
  art.batch_static(item);payloads[kit]=item

func case_at(x:float,y:float,width:float,height:float,tint:String) -> void:
 var box:=Node3D.new()
 cargo.add_child(box);bins.append(box)
 var depth:=clampf(width*.65,.179,.237)
 box.position=Vector3(x,y,.486-depth*.5)
 var ink:=Color(tint)
 var middle:=Vector3.UP*(height*.5)
 art.box(box,middle,Vector3(width-.015,height-.012,depth-.012),ink)
 for z in [0.,height-.022]:
  art.box(box,Vector3(0,z+.011,0),Vector3(width,.022,depth),Art.TRIM)
 for side in [-1,1]:
  art.box(box,middle+Vector3.RIGHT*side*width*.368,Vector3(.022,height,.006+depth),ink.lightened(.24))
 var front:=Vector3(0,height*.58,depth*.5)
 if height>.19:
  art.faceplate(box,front,Vector2(width*.45,.059),.013,Art.NIGHT)
  art.box(box,front+Vector3.BACK*.01,Vector3(width*.27,.017,.018),Art.BRASS)
 else:art.box(box,front,Vector3(.051,.022,.012),Art.BRASS)
 art.batch_static(box);box.hide()

func pack(stacks:Array,sealed:bool,online:bool) -> void:
 # A visual indication only, not a slot or capacity limit.
 var count:=int(sealed)
 for row in stacks:
  count+=1
  var units:int=row.units
  while units>=4 and count<bins.size():
   count+=1;units=units>>2
  if count>=bins.size():break
 packed_count=mini(count,bins.size()) if online else 0
 for i in bins.size():bins[i].visible=i<packed_count

func sync(installed:Array,online:bool) -> void:
 reader.sync(online)
 fields.visible=online
 for kit in Computer.KITS:
  if payloads.has(kit):payloads[kit].visible=kit in installed

func nearest(p:Vector2,holding_reader:=false,pitch:=-.18) -> String:
 var reach:=0.85
 var result:=""
 for id in targets:
  if mounts.has(id) and (mounts[id].y<1.)!=(pitch<-.38):continue
  var at:Vector3=targets[id];var distance:=p.distance_to(Vector2(at.x,at.z))
  if distance<reach:reach=distance;result=id
 # A little stick noise may cross the seam. Never extend the reader's
 # reach or turn a press begun at the centre into a removal.
 if holding_reader and result=="cargo":
  var reader_at:Vector3=targets["cargo-slot"]
  var d:=p.distance_to(Vector2(reader_at.x,reader_at.z))
  if d<.85 and d<reach+.04:return "cargo-slot"
 return result
