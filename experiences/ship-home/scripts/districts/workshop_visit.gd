# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Crossing the real street door changes neither the orbit nor the landing.
## The roof stays in the district. Only its occupied room and audio are local.
const Ledger=preload("civic_ledger.gd")
const Reserve=preload("../strategic_line/desk.gd")
const LINES:={
 "fishery":"By the time the catch comes in, my ice is a puddle.",
 "nursery":"I can lose a whole season’s seedlings to one night of frost.",
 "range":"Batteries run low, the feed mill stops. The herd still wants supper.",
 "lodge":"I know every bend on the way back to the lodge. In fog I can’t even find the trail.",
 "mine":"Every load goes out as rough ore. Give me a furnace and I’ll smelt it right here.",
 "research":"Back from the field, my first job is finding a warm spot for the cuttings.",
 "glass":"The heat drops. One little tick in the glass and I know where the crack is.",
 "coolant":"Half our vapour slips away while one shift hands over to the next.",
 "loom":"Give me a sail to catch the wind and I can keep those shuttles flying all night.",
 "homes":"We take turns pumping water by hand. I know my neighbours by the way they work that handle.",
 "council":"The night crews ask me for a bearing home. I’d like to give them one they can count on.",
 "exchange":"Ask my back how many crates came in today. We still lift every one by hand."}
const Room=preload("inside/workshop.gd")
const Sound=preload("workshop_sound.gd")
const Language=preload("../game_language.gd")

static func t(s:String)->String:return Language.t(s,"frontier-workshop")

static func near(v,point:Vector3)->String:
 if v.shop:
  match v.shop.nearby(point-v.shop.position):
   "desk":return "worker"
   "gate":return "street"
  return ""
 if v.shore.town and point.distance_squared_to(v.shore.town.threshold.origin)<1.38*1.38:return "workshop"
 return ""

static func enter(v)->void:
 if v.shop or v.nearby()!="workshop" or not v.ship.store.frontier.available(v.ship):return
 v.close_menu()
 var room:=Room.new()
 v.shore.add_child(room)
 room.position=Room.OFFSET
 room.build(v.shore.town.plan,v.Shore.FLOOR)
 v.Shore.layer(room)
 v.shop=room
 v.guide="worker"
 var w=v.ship.walker
 v.porch_view=Vector2(w.arm.position.x,w.camera.far)
 w.arm.position.x=0.
 w.camera.far=22.
 v.Exchange.place(v,room.position+room.spawn,room.yaw)
 room.illuminate(v.shore.town._day)
 Sound.enter(v,room)

static func drop(v)->void:
 if not v.shop:return
 release_portrait(v)
 Sound.leave(v.shop)
 v.shop.hide()
 v.shop.queue_free()
 v.shop=null
 v.ship.walker.arm.position.x=v.porch_view.x
 v.ship.walker.camera.far=v.porch_view.y
 v.shore.light_time=-1.
 v.guide=""
 v.lift_time=0.

static func leave(v)->void:
 if not v.shop:return
 v.close_menu()
 var frame:Transform3D=v.shore.town.threshold
 drop(v)
 var jobs=v.ship.store.frontier.yards
 v.guide="town"
 var target:int=jobs.goal(jobs.follow if jobs.follow>=0 else jobs.order)
 if target>=0 and target!=v.id and not Ledger.tram(v.ship.store.frontier,v.id,target):v.guide="ship"
 v.Exchange.place(v,frame*Vector3(0.,.08,1.14),atan2(-frame.basis.z.x,-frame.basis.z.z))

static func tick(v,dt:float,point:Vector3)->bool:
 var feet:Vector3=point-v.shop.position
 if v.shop.outside(feet):return false
 v.shop.tick(dt,feet)
 return true

static func caption(v,key:String)->String:
 match key:
  "street":return t("Back to the street")
  "worker":return t("Talk to %s")%v.shop.worker_name
  "workshop":return t("Workshop")
 return ""

static func guide(v,target:String)->void:
 v.close_menu()
 v.guide=target
 v.notify(v.action_for(target))

# The arrival lens sees only the district layer. Frame the speaker on
# the uncovered part of the screen regardless of the visitor’s position.
static func portrait(v)->void:
 var lens:Camera3D=v.shore.lens
 v.shot=lens.transform
 v.angle=lens.fov
 v.portrait_far=lens.far
 lens.far=22.
 lens.position=v.shop.position+Vector3(-.56,1.44,.24)
 lens.look_at(v.ORIGIN+v.shop.position+Vector3(1.08,.885,-2.25))
 lens.fov=38.
 lens.reset_physics_interpolation()
 lens.make_current()

static func release_portrait(v)->void:
 if v.portrait_far<=0.:return
 var lens:Camera3D=v.shore.lens
 lens.transform=v.shot;lens.fov=v.angle;lens.far=v.portrait_far
 v.portrait_far=0.
 v.ship.walker.camera.make_current()

static func counter(v)->void:
 if not v.shop or v.nearby()!="worker":return
 Sound.desk(v.shop)
 var rows:=[]
 var book=v.ship.store.frontier
 var yards=book.yards
 var id:int=v.id
 var stage:int=yards.phase(id)
 if yards.running(id):
  var delay:int=book.waiting(v.ship,id)
  if delay>0:rows.append(["kit_wait",v.t("Next shipment in %d s")%delay,id])
  else:rows.append(["workshop_trade",exchange(v),id])
  Reserve.attach(v,rows,false)
 elif yards.ready(id):
  rows.append(["kit_manual",Ledger.t("Connect the pipes myself"),id])
  rows.append(["kit_start",Ledger.t("Ask the crew to start it"),id])
 elif stage==Ledger.IN_TRANSIT:
  rows.append(["kit_deliver",Ledger.t("Hand over %s")%Ledger.part(v.shop.craft),id])
 else:
  if stage==Ledger.REQUESTED:
   rows.append(["kit_mark",Ledger.t("Mark %s in the atlas")%book.address(yards.office),id])
  elif yards.order<0:
   rows.append(["kit_order",Ledger.t("Pick it up myself  ·  Free"),id,Ledger.source(book,id)])
  else:rows.append(["kit_mark",Ledger.t("Continue the run to %s")%book.address(yards.order),yards.order])
  rows.append(["kit_pay",Ledger.t("Order delivery  ·  %d cr")%book.cost(id),id])
  if stage==Ledger.REQUESTED:rows.append(["kit_decline",Ledger.t("Cancel the request"),id])
 rows.append(["guide_street",t("Show the way out")])
 rows.append(["close",v.t("Back")])
 v.open_menu(rows,"worker")
 portrait(v)

static func exchange(v)->String:
 var book=v.ship.store.frontier
 var pair:=Ledger.service(book,v.entry,v.shop.craft)
 return v.t(book.Hold.GOODS[pair[0]][0])+" ×1   →   "+v.t(book.Hold.GOODS[pair[1]][0])+" ×1"

static func station(v,rows:Array)->void:
 Reserve.attach(v,rows,true)
 var book=v.ship.store.frontier
 var jobs=book.yards
 if jobs.office!=v.id or jobs.order<0:return
 var part:=Ledger.part(Ledger.profession(book,jobs.order))
 if jobs.aboard():rows.append(["kit_return",Ledger.t("Return %s")%part,jobs.order])
 else:
  rows.push_front(["kit_load",Ledger.t("Collect %s")%part,jobs.order])
  rows.append(["kit_decline",Ledger.t("Cancel the request"),jobs.order])

static func choose(v,item:Array)->void:
 if item[0]==Reserve.ACTION:Reserve.choose(v,item);return
 var action:String=item[0]
 var id:int=item[2]
 var book=v.ship.store.frontier
 var jobs=book.yards
 if not v.active or v.ship.paused or v.nearby()!=v.contact or v.contact not in ["worker","exchange"]:
  v.close_menu();return
 if action in ["kit_pay","kit_return","kit_decline","workshop_trade"] and not v.confirm:
  v.menu=[["close",v.t("Back")],item];v.cursor=0;v.confirm=true
  v.notify(v.t("Confirm the exchange") if action=="workshop_trade" else v.t("Confirm your choice"))
  v.panel.reset();return
 v.close_menu()
 if action=="kit_manual":v.commission.align(v);return
 if action=="kit_start":v.commission.begin(v);return
 if action=="kit_wait":v.notify(v.t("Next shipment in %d s")%book.waiting(v.ship,id));return
 if action=="kit_mark":
  if jobs.mark(v.ship,id):v.guide="street";v.notify(jobs.direction(v.ship,id))
  else:v.notify(v.t("Check the current assignment"))
  return
 var problem:String=book.change(v.ship,id,action) if action=="workshop_trade" else jobs.change(v.ship,action,id)
 if problem!="":v.notify(problem);v.ship.sound.cue("warn",-12.);return
 if v.shop:
  Sound.desk(v.shop,true)
  v.shop.react()
 else:v.ship.sound.cue("freight",-10.)
 match action:
  "kit_order","kit_load":
   v.guide="lift" if action=="kit_load" else "street"
   v.notify(jobs.direction(v.ship,id))
  "kit_pay","kit_deliver":
   v.guide="worker"
   v.notify(Ledger.t("Kit delivered. Ask the crew about starting up."))
  "kit_decline","kit_return":v.notify(Ledger.t("Request withdrawn"))
  "workshop_trade":v.notify(exchange(v))

static func hint(v,item:Array)->String:
 if item[0]==Reserve.ACTION:return item[4]
 var book=v.ship.store.frontier
 var jobs=book.yards
 var id:int=item[2]
 match item[0]:
  "kit_load","kit_return":return Ledger.t("Workshop at %s")%book.address(id)
  "kit_pay":
   if v.ship.flight.avionics.world.captain_credits<book.cost(id):return Ledger.t("Short on credits for delivery. Pickup is free.")
   return Ledger.t("The courier delivers the part here.")
  "kit_mark":return jobs.direction(v.ship,id)
  "kit_order":
   var depot:int=item[3]
   if Ledger.tram(book,id,depot):return Ledger.t("Tram to %s  ·  Exchange")%book.address(depot)
   if floori(depot/6.)==floori(id/6.):return Ledger.t("Open the atlas for %s")%book.address(depot)
   if (jobs.records.get(id,0)&Ledger.STAMPS)!=0:return Ledger.t("Exchange at %s  ·  Check fuel")%book.address(depot)
   return Ledger.t("Exchange at %s  ·  Free jumps out and back")%book.address(depot)
  "kit_manual":return Ledger.t("Connect the pipes from left to right")
  "kit_start":return Ledger.t("The crew will connect the pipes and start the machinery.")
  "kit_decline":return Ledger.t("You can ask again at the workshop.")
  "workshop_trade":
   var good:String=Ledger.service(book,v.entry,v.shop.craft)[0]
   return v.t("In the hold  ·  %d × %s")%[v.ship.store.drift.stock.get(good,0),v.t(book.Hold.GOODS[good][0])]
 return Ledger.title(v.shop.craft) if v.shop else book.address(id)

static func dialogue(v)->void:
 var jobs=v.ship.store.frontier.yards
 var craft:String=v.shop.craft
 var title:=Ledger.title(craft)
 var remark:=Ledger.t(LINES[craft])
 var note:=Ledger.t("Needed  ·  %s")%Ledger.part(craft)
 if jobs.running(v.id):
  remark=Ledger.t("We’re up and running. Got anything local to trade?")
  note=exchange(v)
 elif jobs.ready(v.id):
  remark=Ledger.t("All the parts are here. Will you start it up, or shall we?")
  note=Ledger.t("Start the machinery")
 elif jobs.aboard() and jobs.order==v.id:
  remark=Ledger.t("I know that case. That’s the part we’ve been waiting for!")
  note=Ledger.part(craft)
 v.conversation.show(v,title,remark,note,v.entry.key+"/maker/"+craft,"pleased" if jobs.running(v.id) else "neutral")
