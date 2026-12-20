# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An explicit shortcut to the offending socket. No fitting or flight input
## is sent from the helm, even when the pilot already carries the right board.
const H=preload("instrument_hardware.gd")
const Text=preload("deck_labels.gd")
const Icons=preload("bridge_symbols.gd")
const Face=preload("device_face.gd")
const INK=Color("f4eedd")
const MINT=Color("89e3d2")
const GOLD=Color("f3c27a")
const DARK=Color("0e202b")

var owner:=""
var hull:=""
var fittings
var plate:=Rect2()
var text=Face.new()

func show_at(dock,computer,missing:Array):
 var ship=computer.ship
 owner=ship.profile;hull=ship.store.model;fittings=ship.flight.avionics.world.devices
 dock.pc=computer;dock.berth=computer.freight_port();dock.visitor=false;dock.full=false
 dock.press=-1;dock.cursor=0;dock.columns=1;dock.shipment={}
 dock.keys.clear();dock.boxes.clear()
 var h:=166+missing.size()*64
 plate=Rect2(314,floorf((672.-h)*.5),652,h)
 for id in missing:
  var y:float=plate.position.y+86+dock.keys.size()*64
  dock.boxes.append(Rect2(341,y,598,56))
  dock.keys.append("socket/"+id)
 dock.keys.append("back")
 dock.boxes.append(Rect2(784,plate.end.y-69,155,48))
 dock.show();dock.queue_redraw()

func valid(ship)->bool:
 return ship.profile==owner and ship.store.owner==owner and ship.store.model==hull \
  and ship.flight.avionics.world.devices==fittings and ship.walker.seated \
  and ship.flight.mode==ship.flight.Mode.BERTH and not ship.flight.remote_helm \
  and not ship.crew.bridge.guest and not ship.fighter.active

func matches(dock)->bool:
 var missing:Array=fittings.missing_power()
 if missing.size()+1!=dock.keys.size():return false
 for i in missing.size():
  if dock.keys[i]!="socket/"+missing[i]:return false
 return true

static func contacts(c,p:Vector2,tint:Color):
 H.plate(c,Rect2(p-Vector2(19,15),Vector2(38,30)),5,DARK,Color("40616c"))
 H.plate(c,Rect2(p-Vector2(14,11),Vector2(28,22)),4,Color("274754"),DARK)
 for pin in 5:
  c.draw_line(p+Vector2(-10+pin*5,10),p+Vector2(-10+pin*5,5),tint,2,true)
 c.draw_line(p+Vector2(-7,-3),p+Vector2(6,-3),tint,2,true)

func draw(dock):
 text.font=Text.L.font_for(Text.L.current())
 var c=dock
 var x:=plate.position.x
 var y:=plate.position.y
 c.draw_rect(Rect2(0,0,1280,720),Color("03121b77"))
 H.plate(c,plate.grow(6),26,H.COPPER,H.COPPER.darkened(.55))
 H.plate(c,plate,22,Color("35565e"),Color("10232e"))
 H.plate(c,plate.grow(-6),17,Color("1b3540"),DARK)
 for a in [x+16,plate.end.x-16]:
  for b in [y+16,plate.end.y-16]:H.screw(c,Vector2(a,b),a*.015+b*.02)
 H.lamp(c,Vector2(x+42,y+44),GOLD)
 text.label(c,Vector2(x+65,y+54),Text.t("Fit before launch"),29,INK,478)
 text.label(c,Vector2(862,y+54),str(dock.keys.size()-1),27,GOLD,57,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in dock.keys.size():
  var r:Rect2=dock.boxes[i]
  var picked:bool=i==dock.cursor
  var tint:=DARK if picked else INK
  H.plate(c,r,10,MINT if picked else Color("476573"),Color("337375") if picked else Color("0b1d28"))
  H.plate(c,r.grow(-2),8,MINT if picked else Color("24414d"),Color("67bdad") if picked else Color("18313b"))
  if dock.keys[i]=="back":
   Icons.draw(c,"back",r.position+Vector2(24,24),22,tint)
   text.label(c,r.position+Vector2(45,31),Text.t("Back"),20,tint,103)
   continue
  var id:String=dock.keys[i].trim_prefix("socket/")
  var carried:bool=dock.pc.ship.store.personal_modules.get(fittings.FACTORY[id],0)>0
  contacts(c,r.position+Vector2(34,28),MINT if carried else GOLD)
  text.label(c,r.position+Vector2(66,35),Text.name_for(id),21,tint,287)
  text.label(c,r.position+Vector2(358,35),Text.t("In Gear" if carried else "Check other ship"),18,tint if picked else (MINT if carried else GOLD),190,HORIZONTAL_ALIGNMENT_RIGHT)
  var arrow:=r.end-Vector2(25,28)
  c.draw_polyline(PackedVector2Array([arrow+Vector2(-4,-6),arrow+Vector2(2,0),arrow+Vector2(-4,6)]),tint,2.5,true)
 H.vents(c,Vector2(x+34,plate.end.y-26),6)
 text.label(c,Vector2(x+102,plate.end.y-38),Text.t("Go to socket · Lower deck"),19,INK,350)
