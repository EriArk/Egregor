# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Emergency power and the tank are part of the hull. Only local consumables
## can be spent in this transaction. Account snapshots are never authority.
signal back
const Life=preload("district_life.gd")
const H=preload("instrument_hardware.gd")
const Icons=preload("bridge_symbols.gd")
const Parts=preload("yard_catalog.gd")
const Art=preload("salvage_plate.gd")
const INK:=Color("10222b")
const PAPER:=Color("fff2d8")
const TEAL:=Color("78e6cd")
const MUTED:=Color("a3bfbf")
const GOLD:=Color("ffcf80")
const CLOSE:=Rect2(1080,28,152,51)
const SUB:=Rect2(766,381,59,50)
const ADD:=Rect2(1119,381,59,50)
const APPLY:=Rect2(766,543,412,61)
const JUMP:=Rect2(766,447,194,46)
const ROUTE:=Rect2(974,447,204,46)
var ship
var from_hold:=false
var pilot:=""
var hull:=""
var stores
var entries:Array[Dictionary]=[]
var selected:=0
var offset:=0
var units:=1
var quote:Dictionary={}
var note:=""
var art:=Art.new()
var delay:=0.
var armed:=false

func _ready():
 art.hide();add_child(art)
 art.position=Vector2(769,174);art.size=Vector2(90,85)
 mouse_filter=Control.MOUSE_FILTER_STOP

static func output(kind:String,sku:String)->int:
 if kind=="salvage" and sku=="ice":return 8
 if kind=="salvage":return 4 if sku in ["spares","coolant","relay"] else 3
 return 2 if kind=="meal" else 1

func stock(row:Dictionary)->int:
 if row.hold:
  if not ship.flight.avionics.world.devices.online():return 0
  if row.kind=="salvage":return stores.drift.stock.get(row.sku,0)
  return stores.locker.count(row.kind,row.sku)
 return stores.locker.carried(ship,row.kind,row.sku)

func entry(kind:String,sku:String,title:String,in_hold:bool):
 var row:={"kind":kind,"sku":sku,"title":title,"hold":in_hold,"rate":output(kind,sku)}
 if stock(row)>0:entries.append(row)

func load_stock(prefer:=""):
 entries.clear()
 selected=0;offset=0
 for in_hold in [false,true]:
  if in_hold:
   if not ship.flight.avionics.world.devices.online():break
   for sku in stores.drift.GOODS:
    entry("salvage",sku,stores.drift.GOODS[sku][0],true)
  for meal in Life.MENU:entry("meal",meal[0],meal[1],in_hold)
  for i in 3:entry("bloom",str(i),ship.region_session.garden.NAMES[i],in_hold)
 for i in entries.size():
  if entries[i].sku==prefer and entries[i].kind=="salvage":selected=i;break
 pick(selected)

func start(home,cargo:=false):
 ship=home;stores=ship.store;pilot=ship.profile;hull=stores.model
 from_hold=cargo;delay=0.
 load_stock("ice" if cargo else "")
 show();queue_redraw()

func snapshot()->Dictionary:
 if entries.is_empty():return {}
 var row:=entries[selected]
 var a=ship.flight.avionics
 return {"pilot":ship.profile,"hull":ship.store.model,"row":row,"stock":stock(row),
  "quantity":units,"fuel":a.fuel,"after":minf(a.TANK,a.fuel+units*row.rate)}

func pick(index:int,count:=1):
 armed=false;note=""
 if not entries.is_empty():
  selected=posmod(index,entries.size())
  offset=clampi(offset,selected-4,selected)
  var row:=entries[selected]
  var a=ship.flight.avionics
  units=clampi(count,1,maxi(1,mini(stock(row),ceili((a.TANK-a.fuel)/row.rate))))
 quote=snapshot()
 art.visible=not entries.is_empty() and entries[selected].kind=="salvage" and Parts.COLORS.has(entries[selected].sku)
 if art.visible:art.sku=entries[selected].sku;art.queue_redraw()
 queue_redraw()

func blocker()->String:
 if ship.store!=stores or pilot=="" or pilot!=ship.profile or pilot!=stores.owner or hull!=stores.model:return "Ship changed · Reopen the splitter"
 if ship.outside or ship.crew.bridge.guest or ship.flight.remote_helm or ship.eva.active:return "Captain aboard only"
 if ship.flight.expedition.moving() or ship.flight.avionics.transit>0:return "Wait for the jump to finish"
 if not stores.writable:return "Save unavailable"
 if ship.computer.wallet.pending():return "Payment pending"
 if entries.is_empty():return "No local supplies"
 var a=ship.flight.avionics
 if a.fuel>=a.TANK:return "Tank full"
 if stock(entries[selected])<units:return "Stock changed · Select again"
 return ""

func apply():
 if delay>0 or not visible:return
 var reason:=blocker()
 if reason!="":note=reason;armed=false;queue_redraw();return
 if quote!=snapshot():
  pick(selected,units);note="Supplies changed · Review again";return
 if not armed:
  armed=true;queue_redraw();return
 # No waits between rechecking the exact offer and saving both changes.
 armed=false
 var row:=entries[selected]
 var a=ship.flight.avionics
 var n:int=quote.stock-units
 var previous:Dictionary=stores.systems
 var key:String=row.kind+"/"+row.sku
 var bin:Dictionary
 if row.kind=="salvage":bin=stores.drift.stock;key=row.sku
 elif row.hold:bin=stores.locker.held
 elif row.kind=="meal":bin=ship.galley.life.meals;key=row.sku
 if row.kind=="bloom" and not row.hold:stores.bloom_pack[int(row.sku)]=n
 elif row.hold and row.kind!="salvage" and not n:bin.erase(key)
 else:bin[key]=n
 a.fuel=quote.after
 stores.systems=a.snapshot()
 if not stores.save(ship.rows):
  if row.kind=="bloom" and not row.hold:stores.bloom_pack[int(row.sku)]=quote.stock
  else:bin[key]=quote.stock
  a.fuel=quote.fuel;stores.systems=previous
  note="Save failed · Nothing spent";queue_redraw();return
 var result:="−%d %s   ·   +%.1f fuel"%[units,row.title,quote.after-quote.fuel]
 ship._sync_cargo()
 ship.studio.machines.split_pulse()
 load_stock(row.sku)
 delay=1.45;note=result
 ship.notify(result)
 queue_redraw()

func _process(delta):
 if delay>0:
  delay=maxf(0.,delay-delta)
  if visible:queue_redraw()

func cancel():
 if armed:armed=false;queue_redraw()
 else:back.emit()

func route_need()->int:
 var f=ship.flight
 var a=f.avionics
 var ap=f.autopilot
 if f.expedition.away():return 0
 if ap.mark_sector>=0:return ap.route_fuel(f,ap.mark_sector,-1)
 var id:int=a.arrival_target if a.route>=0 else a.target
 if id>=0 and id<a.CATALOG.size():
  var item:Dictionary=a.CATALOG[id]
  if item.has("site") or item.has("drift") or item.has("stand_off"):return ap.route_fuel(f,item.sector,id)
 return 0

func fill_to(goal:int):
 if goal<=0 or entries.is_empty() or delay>0:return
 var a=ship.flight.avionics
 if goal<=a.fuel:note="Already enough";queue_redraw();return
 pick(selected,ceili((goal-a.fuel)/entries[selected].rate))
 if quote.after<goal:note="Still short by %.1f fuel"%(goal-quote.after)

func handle(event:InputEvent):
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):cancel()
 elif delay>0:return
 elif event.is_action_pressed("ui_up",true):pick(selected-1)
 elif event.is_action_pressed("ui_down",true):pick(selected+1)
 elif event.is_action_pressed("ui_left",true):pick(selected,units-1)
 elif event.is_action_pressed("ui_right",true):pick(selected,units+1)
 elif event.is_action_pressed("previous_item"):fill_to(int(ship.flight.avionics.JUMP_COST))
 elif event.is_action_pressed("next_item"):fill_to(route_need())
 elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):apply()

func hints()->Array:
 var result:Array=[]
 if delay<=0 and not entries.is_empty():
  result=[["vertical","Item"],["horizontal","Amount"],["previous_item","Jump"]]
  if route_need()>0:result.append(["next_item","Route"])
  result.append(["interact","Confirm" if armed else "Review"])
 result.append(["cancel_ship","Cancel" if armed else "Back"])
 return result

func tile(i:int)->Rect2:return Rect2(70,171+(i-offset)*87,573,78)

func _gui_input(event:InputEvent):
 if not event is InputEventMouseButton or not event.pressed:return
 accept_event()
 if event.button_index==MOUSE_BUTTON_LEFT and CLOSE.has_point(event.position):cancel();return
 if delay>0:return
 if event.button_index==MOUSE_BUTTON_WHEEL_UP:pick(selected-1);return
 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:pick(selected+1);return
 if event.button_index!=MOUSE_BUTTON_LEFT:return
 var p:Vector2=event.position
 if APPLY.has_point(p):apply()
 elif SUB.has_point(p):pick(selected,units-1)
 elif ADD.has_point(p):pick(selected,units+1)
 elif JUMP.has_point(p):fill_to(int(ship.flight.avionics.JUMP_COST))
 elif ROUTE.has_point(p):fill_to(route_need())
 else:
  for i in range(offset,mini(offset+5,entries.size())):
   if tile(i).has_point(p):pick(i);return

func text(x:int,y:int,value:String,px:=20,tint:=PAPER,width:=500,align:=HORIZONTAL_ALIGNMENT_LEFT):
 draw_string(ThemeDB.fallback_font,Vector2(x,y),value,align,width,px,tint)

func key(r:Rect2,value:String,tint:=PAPER,action:=false):
 H.plate(self,r,12,tint if action else Color("305258"),tint.darkened(.27) if action else INK)
 text(int(r.position.x),int(r.get_center().y+7),value,21,INK if action else tint,int(r.size.x),HORIZONTAL_ALIGNMENT_CENTER)

func _draw():
 if not ship:return
 var a=ship.flight.avionics
 draw_rect(Rect2(0,0,1280,720),INK)
 Icons.draw(self,"fuel",Vector2(67,54),38,TEAL)
 text(106,65,"Fuel splitter",35)
 H.lamp(self,Vector2(420,54),TEAL)
 text(442,61,"Emergency power",20,TEAL)
 key(CLOSE,"Cancel" if armed else "Back")
 H.bezel(self,Rect2(43,107,628,526))
 H.bezel(self,Rect2(701,107,538,526))
 text(73,151,"Supplies",24)
 text(436,149,"%d / %d"%[selected+1 if entries.size() else 0,entries.size()],18,MUTED,200,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in range(offset,mini(offset+5,entries.size())):
  var row:=entries[i]
  var r:=tile(i)
  var y:=int(r.get_center().y)
  var focus:=selected==i
  var hue:=TEAL if focus else MUTED
  H.plate(self,r,10,Color("346663") if focus else Color("254048"),Color("193039"))
  Icons.draw(self,"cargo" if row.hold else "bag",Vector2(105,y),27,hue)
  text(139,y-4,row.title,22,PAPER,314)
  text(139,y+21,"Cargo" if row.hold else "Pocket",17,hue)
  text(462,y+7,"× %d"%stock(row),20,hue,98)
  text(557,y+7,"+%d"%row.rate,21,GOLD)
 if entries.is_empty():
  text(82,290,"Bring food or a field harvest.",24)
  text(82,334,"Space salvage needs an online cargo hold.",20,MUTED,557)
 text(765,154,"Conversion",24)
 if not entries.is_empty():
  var row:=entries[selected]
  if not art.visible:Icons.draw(self,"tea" if row.kind=="meal" else "life",Vector2(812,215),44,TEAL)
  text(878,209,row.title,22,PAPER,310)
  text(878,239,"%d left after use"%(quote.stock-units),18,MUTED)
 else:text(768,222,"No material loaded",22,MUTED)
 var before:float=a.fuel if quote.is_empty() else quote.fuel
 var after:float=a.fuel if quote.is_empty() else quote.after
 text(767,289,"Tank   %.1f   →   %.1f / %d"%[before,after,a.TANK],24,TEAL)
 H.meter(self,Rect2(767,308,410,18),after/a.TANK,24,GOLD)
 var fill:float=before/a.TANK*24.
 for i in ceili(fill):
  var pitch:=410./24.
  draw_rect(Rect2(767+i*pitch,308,(pitch-2)*minf(fill-i,1.),18),TEAL)
 var waste:float=0. if quote.is_empty() else before+units*entries[selected].rate-after
 text(767,360,"%.1f excess will be lost"%waste if waste>.01 else "Gain   +%.1f fuel"%(after-before),19,GOLD)
 key(SUB,"−");key(ADD,"+")
 text(828,415,"%d unit%s"%[units,"" if units==1 else "s"] if entries.size() else "—",24,PAPER,288,HORIZONTAL_ALIGNMENT_CENTER)
 var need:=route_need()
 key(JUMP,"Jump · %d"%a.JUMP_COST)
 key(ROUTE,"Route ≈ %d"%need if need else "No route",PAPER if need else MUTED)
 var reason:=blocker()
 text(767,524,note if note!="" else reason,18,GOLD,432)
 key(APPLY,"Transferred" if delay>0 else ("Confirm · Use ×%d"%units if armed else "Review"),MUTED if reason!="" else GOLD if armed else TEAL,true)
 var footer:="Cargo offline · Fit the compression module at Cargo Hold" if not a.world.devices.online() else "Only local supplies · Account items and freight stay protected"
 if armed:footer="This consumes %d × %s. Back to cancel."%[units,entries[selected].title]
 text(53,660,footer,20,GOLD if armed else MUTED,1160)
