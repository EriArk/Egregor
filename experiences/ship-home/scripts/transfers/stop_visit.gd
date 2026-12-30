# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One existing station or village desk owns the timetable and both
## conversations. The platform itself never blocks the way to the ship.
const Desk=preload("village_desk.gd")
const Manifest=preload("manifest.gd")
const Island=preload("../platform_island/stop.gd")
const Station=preload("../platform_station/stop.gd")
const Rider=preload("../riders/guest.gd")
var stop
var guest:Rider
var resident:Rider
var outbound:=-1
var local_id:=-1
var talking:=-1
var cooldown:=0.
var stops:Array[int]=[]
var waiting:Array[int]=[]

static func t(source:String)->String:return Manifest.t(source)
static func caption(book,id:int)->String:return Manifest.caption(book,id)

func leave(v)->void:
 if talking>=0:v.Shops.release_portrait(v)
 talking=-1

func drop(v)->void:
 leave(v)
 if stop:
  stop.hide();stop.queue_free();stop=null
 guest=null;resident=null
 stops=[];waiting=[];outbound=-1;local_id=-1;cooldown=0.

func refresh(v)->void:
 if not v.shore or (not v.shore.town and v.entry.kind!="station"):return
 var trip=v.ship.flight.expedition
 var book=v.ship.store.frontier
 var ledger=book.passengers
 var links:Array[int]=book.connected(trip.plan,trip.selected)
 var stays:bool=ledger.records.has(v.id) or (ledger.arrived and ledger.target==v.id)
 if links!=stops or (links.is_empty() and stays!=(stop!=null)):
  drop(v)
  if links.is_empty() and not stays:return
  stops=links
  if links.is_empty():stop=Desk.new()
  else:stop=Station.new() if v.entry.kind=="station" else Island.new()
  v.shore.add_child(stop)
  stop.build(v.shore,links)
  v.Shore.layer(stop)
 if not stop:return
 waiting=ledger.offers(book,trip.plan,trip.selected)
 var next:int=outbound if outbound in waiting else (-1 if waiting.is_empty() else waiting[0])
 if next!=outbound:select(next)
 local_id=v.id if stays else -1
 if local_id<0 and resident:
  resident.hide();resident.queue_free();resident=null
 cooldown=0.

func select(id:int)->void:
 if guest:
  guest.hide();guest.queue_free();guest=null
 outbound=id
 cooldown=0.

func person(v,id:int,frame:Transform3D)->Rider:
 var actor:=Rider.new()
 stop.add_child(actor)
 actor.transform=frame
 var job:=Manifest.role(v.ship.store.frontier,id)
 actor.build(Manifest.identity(id),job,false)
 v.Shore.layer(actor)
 return actor

# The stop can be hundreds of metres from the pilot's own landing.
# Spend nothing on a portrait rig until a person comes into view.
func tick(v,dt:float,eye:Camera3D)->void:
 if not stop or v.shop or v.room or v.under.room or v.garden.room:return
 var camera:Camera3D=v.shore.lens if talking>=0 else eye
 stop.tick(dt,camera)
 cooldown+=dt
 var distance:=camera.global_position.distance_squared_to(stop.to_global(stop.guest.origin))
 if distance>65.*65. and talking<0:
  if guest:guest.hide()
  if resident:resident.hide()
  return
 if distance>24.*24. and cooldown<.12 and talking<0:return
 if outbound>=0 and not guest:guest=person(v,outbound,stop.guest)
 if local_id>=0 and not resident:resident=person(v,local_id,stop.resident)
 var delta:=minf(.16,cooldown)
 cooldown=0.
 if guest:
  guest.show()
  guest.tick(delta,talking==outbound,false)
 if resident:
  resident.show()
  resident.tick(delta,talking==local_id,true)

func rows(v,out:Array,where:String)->void:
 if where=="town" and v.shore.town:Desk.offer(v,out)
 if not stop or not ((where=="town" and v.shore.town) or (where=="desk" and v.entry.kind=="station")):return
 var book=v.ship.store.frontier
 var ledger=book.passengers
 if local_id>=0:
  var line:=t("Welcome %s")%Manifest.person(local_id) if ledger.target==local_id else caption(book,local_id)
  var meet:=["guest_meet",line,local_id]
  if ledger.target==local_id:out.push_front(meet)
  else:out.append(meet)
 if outbound>=0:
  var line:=t("Travel with %s")%Manifest.person(outbound) if ledger.target!=outbound else t("Reserved for %s")%Manifest.person(outbound)
  var meet:=["guest_meet",line+"  ·  "+book.address(outbound),outbound]
  if ledger.target==outbound:out.push_front(meet)
  else:out.append(meet)

func address(v,id:int)->String:
 var book=v.ship.store.frontier
 var record=book.passengers
 var at:int=record.records.get(id,record.origin) if id==local_id else v.id
 return book.address(at)+"   →   "+book.address(id)

func trade(v,id:int)->String:
 var book=v.ship.store.frontier
 var pair:=Manifest.exchange(book,v.entry,id)
 return book.t(book.Hold.GOODS[pair[0]][0])+" ×1   →   "+book.t(book.Hold.GOODS[pair[1]][0])+" ×1"

func open(v,id:int)->void:
 var book=v.ship.store.frontier
 var record=book.passengers
 var items:=[]
 if id==local_id:
  if record.target==id:items.append(["guest_welcome",t("Welcome to the village"),id])
  elif record.records.has(id):
   var left:int=book.waiting(v.ship,id)
   if left>0:items.append(["wait",book.t("Next shipment in %d s")%left])
   else:items.append(["guest_trade",trade(v,id),id])
   v.waterfront.Story.row(v,items)
 elif record.target==id:
  if not book.towing:items.append(["guest_go",t("Ride together to %s")%book.address(id),id])
  items.append(["guest_cancel",t("Cancel the reservation"),id])
 else:
  items.append(["guest_invite",t("Reserve two seats  ·  Free"),id])
  if waiting.size()>1:
   var next:=waiting[(waiting.find(id)+1)%waiting.size()]
   items.append(["guest_next",t("Next passenger")+"  ·  "+Manifest.person(next),next])
 items.append(["close",book.t("Back")])
 var eye:Camera3D=v.shore.lens
 if talking<0:
  v.shot=eye.transform
  v.angle=eye.fov
  v.portrait_far=eye.far
 talking=id
 eye.global_transform=stop.global_transform*(stop.resident_portrait if id==local_id else stop.portrait)
 # The station already frames the speaker to the left. Village portraits
 # also serve as centred studies. Pan only while the right-hand menu is up.
 eye.fov=50.;eye.far=minf(eye.far,140.)
 if v.entry.kind=="island":
  eye.rotate_object_local(Vector3.UP,-.318)
  eye.fov=56.
 eye.reset_physics_interpolation();eye.make_current()
 tick(v,0.,eye)
 v.open_menu(items,v.contact)
 v.panel.reset()

func choose(v,row:Array)->void:
 var book=v.ship.store.frontier
 var record=book.passengers
 var action:String=row[0]
 var id:int=row[2]
 if not stop or not v.visiting or v.nearby()!=v.contact or not book.available(v.ship) or v.ship.paused or id<24:
  v.close_menu();return
 if action=="guest_next":
  if talking==outbound and id in waiting and record.target<0:
   select(id);open(v,id)
  else:v.close_menu()
  return
 if id!=outbound and id!=local_id:v.close_menu();return
 if action=="guest_meet":open(v,id);return
 if id!=talking:v.close_menu();return
 if action=="guest_go":
  if record.riding(v.id,id):v.Lines.board(v,id%6)
  else:v.close_menu()
  return
 if action in ["guest_cancel","guest_trade"] and not v.confirm:
  v.open_menu([["close",book.t("Back")],row],v.contact)
  v.confirm=true;v.panel.reset()
  return
 var error:String=book.change(v.ship,id,action) if action=="guest_trade" else record.change(v.ship,action,id)
 if not error.is_empty():
  v.close_menu();v.notify(error);v.ship.sound.cue("warn",-12.,.9);return
 if action=="guest_invite" or action=="guest_welcome":
  # Release the berth in the same transaction as the successful welcome.
  # On a rejected write the traveller still has a seat for the way back.
  if action=="guest_welcome":v.ship.specialist.clear(v.ship)
  refresh(v);open(v,id)
  v.ship.sound.cue("moor",-9.,1.05);return
 v.close_menu();refresh(v)
 v.notify(book.t("Exchange complete") if action=="guest_trade" else t("Reservation cancelled"))
 v.ship.sound.cue("freight" if action=="guest_trade" else "clear",-9.)

static func cargo_hint(ship,pair:Array)->String:
 var book=ship.store.frontier
 if not ship.flight.avionics.world.devices.online():
  return book.Freight.t("Install the compression module on the lower deck first.")
 var qty:int=ship.store.drift.stock.get(pair[0],0)
 var label:String=book.t(book.Hold.GOODS[pair[0]][0])
 if qty<1:return book.t("Bring 1 %s in the hold")%label
 return book.t("In the hold  ·  %d × %s")%[qty,label]

func hint(v,row:Array)->String:
 var book=v.ship.store.frontier
 var id:int=row[2]
 match row[0]:
  "guest_cancel":return t("They will wait for another trip.")
  "guest_trade":return cargo_hint(v.ship,Manifest.exchange(book,v.entry,id))
  "guest_invite","guest_go":return book.t("The tram is free. Your ship comes along too.")
  "guest_welcome":return t("Unlock a new local exchange")
  "guest_meet":
   if book.passengers.records.has(id):return trade(v,id)
   if book.towing and id==outbound:return t("Finish the escort before boarding")
 return caption(book,id)

func dialogue(v)->void:
 var book=v.ship.store.frontier
 var role:=Manifest.role(book,talking)
 var request:=t(Manifest.WELCOME[role]) if book.passengers.records.has(talking) else t(Manifest.NEED[role])
 var line:=address(v,talking)
 if book.towing and talking==outbound:line=t("Finish the escort before boarding")
 v.conversation.person(v,talking,request,line,"pleased" if book.passengers.records.has(talking) else "curious")
