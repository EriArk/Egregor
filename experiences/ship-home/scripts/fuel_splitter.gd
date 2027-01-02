# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Emergency power and the tank are part of the hull. Only local consumables
## can be spent in this transaction. Account snapshots are never authority.
signal back
const Sources=preload("splitter_sources.gd")
const Load=preload("splitter_load.gd")
const L=preload("game_language.gd")
const Face=preload("splitter_face.gd")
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
const JUMP:=Rect2(744,447,141,46)
const ROUTE:=Rect2(893,447,151,46)
const PORT:=Rect2(1052,447,145,46)
const GUIDE:=Rect2(785,28,279,51)
const MARK:=Rect2(833,381,279,50)
const GUIDE_ITEM:=Rect2(447,491,391,57)
# Empty tray only, below the offcut hint. This call never feeds the tank.
const TowLog=preload("recovery_tow/report.gd")
const TOW:=Rect2(104,531,503,61)
var tow_port:=-1
const CLEAR:=Rect2(453,118,191,43)
const UP:=Rect2(325,118,54,43)
const DOWN:=Rect2(388,118,54,43)
var ship
var from_hold:=false
var pilot:=""
var hull:=""
var stores
var sockets
var entries:Array[Dictionary]=[]
var selected:=0
var offset:=0
var units:=1
var quote:Dictionary={}
var note:=""
var art:=Art.new()
var delay:=0.
var armed:=false
var basket:={}
var multiple:=false
var goal:=0
var reason_for:=""
var nearest:={}
var guide:=false
var axes_held:=[false,false]
var view:Texture2D
var fuel_before:=0.
var last_batch:=[]
var demo_draft:={}
var demo:=false
var review_page:=0
var refresh_in:=0.
var pressed:={}
var face:=Face.new()

static func t(key:String)->String:return L.t(Sources.t(key),"devices")

func _ready():
 art.hide();add_child(art)
 art.position=Vector2(769,174);art.size=Vector2(90,85)
 mouse_filter=Control.MOUSE_FILTER_STOP

static func output(kind:String,sku:String)->int:return Sources.output(kind,sku)

func stock(row:Dictionary)->int:return Sources.stock(ship,row)

func load_stock(prefer:=""):
 tow_port=-1
 entries=Sources.inventory(ship)
 selected=0;offset=0;demo=false;guide=false;pressed.clear()
 for i in entries.size():
  if entries[i].sku==prefer and entries[i].kind=="salvage":selected=i;break
 nearest=Load.nearest(ship)
 pick(selected)

func start(home,cargo:=false):
 ship=home;stores=ship.store;pilot=ship.profile;hull=stores.model
 sockets=ship.flight.avionics.world.devices
 from_hold=cargo;delay=0.;axes_held=[false,false];view=null;last_batch=[];demo_draft={}
 load_stock("ice" if cargo else "")
 show();queue_redraw()

func snapshot()->Dictionary:
 if basket.is_empty() or entries.is_empty():return {}
 var a=ship.flight.avionics
 var gain:=0
 var lines:=[]
 for idx in basket:
  var item:=entries[idx]
  var count:int=basket[idx]
  var value:int=count*item.rate
  lines.append({"row":item,"stock":stock(item),"quantity":count,"value":value})
  gain+=value
 # Keep the complete lot, including source container and individual identity,
 # visible until the captain explicitly agrees to consume it.
 return {"pilot":ship.profile,"hull":ship.store.model,"lines":lines,"fuel":a.fuel,"raw":gain,
  "after":minf(a.TANK,a.fuel+gain),"stock":stock(entries[selected]),"quantity":units,
  "course":ship.flight.avionics.itinerary.pending.duplicate() if reason_for=="route" else []}

func refresh():
 armed=false;review_page=0;note=""
 units=int(basket.get(selected,0))
 quote=snapshot()
 var show_art:bool=not entries.is_empty() and entries[selected].kind in ["salvage","ore"] and Parts.COLORS.has(entries[selected].sku)
 art.visible=show_art and not guide
 if show_art:art.sku=entries[selected].sku;art.queue_redraw()
 queue_redraw()

func pick(index:int,count:=1):
 basket={};multiple=false;goal=0;reason_for=""
 if not entries.is_empty():
  selected=posmod(index,entries.size())
  offset=clampi(offset,selected-4,selected)
  basket[selected]=count
  basket=Load.trim(ship,entries,basket)
 refresh()

func focus_item(index:int):
 if demo or entries.is_empty():return
 if not multiple:pick(index);return
 selected=posmod(index,entries.size())
 offset=clampi(offset,selected-4,selected)
 refresh()

func change(count:int):
 if entries.is_empty() or demo:return
 var next:=basket.duplicate()
 if count<=0:next.erase(selected)
 else:next[selected]=count
 basket=Load.trim(ship,entries,next)
 multiple=true;refresh()

func access_blocker()->String:
 if ship.computer.access.device!="" and not ship.computer.access.valid(ship):return "Return to the device"
 if ship.flight.avionics.world.devices!=sockets or ship.store!=stores or pilot=="" or pilot!=ship.profile or pilot!=stores.owner or hull!=stores.model:return "Ship changed · Reopen the splitter"
 if ship.outside or ship.crew.bridge.guest or ship.flight.remote_helm or ship.eva.active:return "Captain aboard only"
 if ship.flight.expedition.moving() or ship.flight.avionics.transit>0:return "Wait for the jump to finish"
 if not stores.writable:return "Save unavailable"
 return ""

func blocker()->String:
 var access:=access_blocker()
 if access!="":return access
 if ship.computer.wallet.pending():return "Payment pending"
 if ship.flight.avionics.fuel>=ship.flight.avionics.TANK:return "Tank full"
 if entries.is_empty():return "No local supplies"
 if basket.is_empty():return "Select supplies"
 for idx in basket:
  if stock(entries[idx])<basket[idx]:return "Stock changed · Select again"
 return ""

func apply():
 if delay>0 or not visible or guide:return
 var reason:=blocker()
 if reason!="":note=reason;armed=false;refresh_art();return
 if quote!=snapshot() or Load.trim(ship,entries,basket)!=basket:
  basket=Load.trim(ship,entries,basket)
  refresh();note="Supplies changed · Review again";return
 if not armed:
  armed=true;art.hide();review_page=0;queue_redraw();return
 if (review_page+1)*5<quote.lines.size():review_page+=1;queue_redraw();return
 # No waits between validation, consumption and the single home checkpoint.
 armed=false
 if not Sources.commit(ship,quote):
  note="Save failed · Nothing spent";refresh_art();return
 var gain:float=quote.after-quote.fuel
 var result:=t("Transferred · +%.1f fuel")%gain
 var row:=entries[selected]
 if quote.lines.any(func(line):return line.row.kind=="fish"):ship.update_fish()
 ship._sync_cargo()
 fuel_before=quote.fuel;last_batch=quote.lines
 var machine=ship.studio.machines
 machine.split_pulse(last_batch)
 if DisplayServer.get_name()!="headless":view=machine.split_view(Vector2i(432,243))
 demo_draft.clear()
 load_stock(row.sku)
 art.hide()
 delay=1.45;note=result
 ship.notify(result)
 queue_redraw()

func refresh_art():
 var message:=note
 refresh();note=message

func _process(delta):
 if not visible:return
 refresh_in-=delta
 if refresh_in<=0.:
  refresh_in=.6
  if ship and stores==ship.store:nearest=Load.nearest(ship)
  queue_redraw()
 if delay>0:
  delay=maxf(0.,delay-delta)
  if delay==0.:note="";view=null;refresh()
  queue_redraw()

func cancel():
 if tow_port>=0:tow_port=-1;refresh();return
 if delay>0.:view=null;back.emit()
 elif guide:guide=false;refresh_art()
 elif demo:
  demo=false
  if demo_draft.is_empty():load_stock("ice" if from_hold else "")
  else:
   entries.assign(demo_draft.rows);selected=demo_draft.index;offset=demo_draft.offset
   basket=demo_draft.basket;multiple=demo_draft.multiple;goal=demo_draft.goal;reason_for=demo_draft.reason
   demo_draft={};refresh()
 elif armed:refresh_art()
 else:back.emit()

func route_need()->int:return Load.route(ship)

func fill_to(target:int):
 # Jump is the deliberately separate, single-material shortcut.
 if entries.is_empty() or target<=0 or delay>0:return
 var a=ship.flight.avionics
 if target<=a.fuel:note="Already enough";queue_redraw();return
 pick(selected,ceili((target-a.fuel)/entries[selected].rate))
 goal=target;reason_for="jump"

func suggest(reason:String):
 if delay>0 or demo:return
 nearest=Load.nearest(ship)
 var ask:int=route_need() if reason=="route" else nearest.get("need",0)
 var a=ship.flight.avionics
 if ask<=a.fuel:
  note=("Already enough" if ask>0 else ("No route" if reason=="route" else ("Dock to refuel" if not nearest.is_empty() else "No available station")))
  queue_redraw();return
 goal=ask;reason_for=reason
 basket=Load.suggest(ship,entries,goal)
 multiple=true
 if not basket.is_empty():
  selected=basket.keys()[0];offset=clampi(offset,selected-4,selected)
 refresh()
 if basket.is_empty():note="Select supplies manually"

func show_guide():
 if delay>0 or armed or demo:return
 guide=not guide
 if guide:art.hide();queue_redraw()
 else:refresh_art()

func try_sample():
 if not guide or stores.splitter_trial_used or ship.flight.avionics.fuel>=ship.flight.avionics.TANK:return
 demo_draft={"rows":entries.duplicate(true),"basket":basket.duplicate(),"index":selected,"offset":offset,
  "multiple":multiple,"goal":goal,"reason":reason_for}
 guide=false;demo=true
 entries.assign([Sources.row("trial","hull_scrap","Training offcut",false)])
 pick(0)
 apply()

func emergency()->bool:
 return not guide and not demo and not armed and delay<=0. and entries.is_empty() and ship.flight.avionics.fuel<1.

func emergency_label()->String:
 if tow_port>=0:return t("Confirm")
 var f=ship.flight
 if f.mode==f.Mode.BERTH and f.Regions.services_hulls(f.Regions.BERTH_CONTACT[f.berth]):
  return L.t("Ship service","dock")
 return TowLog.t("Call station tow")

func call_tow():
 var a=ship.flight.avionics
 var port:=tow_port
 tow_port=-1
 note=access_blocker()
 if note=="" and not emergency():note=TowLog.t("Check the tank again")
 if note=="":
  if port>=0:
   note=a.tow.request(a,port)
   if note=="":back.emit();return
  else:
   note=a.tow.blocker(a)
   if note=="":
    tow_port=a.tow.destination(a)
    note=TowLog.t("Tow to %s · 0 cr · No fuel added")%TowLog.place(a,tow_port) if tow_port>=0 else TowLog.t("Rescue standing by · Pad occupied")
 queue_redraw()

func command(id:String):
 if id=="cancel":cancel();return
 if delay>0:return
 if tow_port>=0:
  if id in ["apply","tow"]:call_tow()
  return
 if emergency() and id in ["port","tow","apply"]:call_tow();return
 if guide:
  if id=="apply":try_sample()
  elif id=="guide":show_guide()
  return
 if id=="apply":apply();return
 if armed or demo:return
 match id:
  "guide":show_guide()
  "mark":change(0 if units>0 else 1)
  "more":change(units+1)
  "less":change(units-1)
  "clear":basket={};multiple=true;goal=0;reason_for="";refresh()
  "up":focus_item(selected-1)
  "down":focus_item(selected+1)
  "jump":fill_to(int(ship.flight.avionics.JUMP_COST))
  "port","route":suggest(id)
  _:
   if id.begins_with("row/"):focus_item(id.get_slice("/",1).to_int())

func handle(event:InputEvent):
 if event is InputEventJoypadMotion:
  if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:return
  if absf(event.axis_value)<.32:axes_held[event.axis]=false
  if absf(event.axis_value)<.66 or axes_held[event.axis]:return
  axes_held[event.axis]=true
  if event.axis==JOY_AXIS_LEFT_X:command("less" if event.axis_value<0 else "more")
  else:command("up" if event.axis_value<0 else "down")
  return
 if not event.is_pressed() or event.is_echo():return
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):command("cancel")
 elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):command("apply")
 elif event.is_action_pressed("ui_up"):command("up")
 elif event.is_action_pressed("ui_down"):command("down")
 elif event.is_action_pressed("ui_left"):command("less")
 elif event.is_action_pressed("ui_right"):command("more")
 elif event.is_action_pressed("previous_item"):command("jump")
 elif event.is_action_pressed("next_item"):command("route")
 elif event.is_action_pressed("field_swap"):command("port")
 elif event.is_action_pressed("pick_item"):command("mark")
 elif (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_RIGHT_STICK) or (event is InputEventKey and event.keycode in [KEY_F1,KEY_H]):
  command("guide")

func hints()->Array:
 if tow_port>=0:return [["interact",t("Confirm")],["cancel_ship",t("Cancel")]]
 var result:Array=[]
 if emergency():result.append(["field_swap",emergency_label()])
 if delay<=0:
  if not guide and not armed and not demo and not entries.is_empty():
   result=[["vertical",t("Item")],["horizontal",t("Amount")],["pick_item",t("Toggle")]]
  if not guide and not armed and not demo:result.append(["heavy_tool",t("Guide")])
  if guide and not stores.splitter_trial_used:result.append(["interact",t("Try sample")])
  elif not guide and not basket.is_empty():result.append(["interact",t("Confirm" if armed else "Review")])
 result.append(["cancel_ship",t("Cancel" if armed else "Back")])
 return result

func tile(i:int)->Rect2:return Rect2(70,171+(i-offset)*87,573,78)

func hit(p:Vector2)->String:
 if CLOSE.has_point(p):return "cancel"
 if (tow_port>=0 or emergency()) and TOW.has_point(p):return "tow"
 if guide:return "apply" if GUIDE_ITEM.has_point(p) else "cancel" if GUIDE.has_point(p) else ""
 if APPLY.has_point(p):return "apply"
 if armed:return ""
 for pair in [[SUB,"less"],[ADD,"more"],[JUMP,"jump"],[ROUTE,"route"],[PORT,"port"],[MARK,"mark"],[GUIDE,"guide"],[CLEAR,"clear"],[UP,"up"],[DOWN,"down"]]:
  if pair[0].has_point(p):return pair[1]
 for i in range(offset,mini(offset+5,entries.size())):
  if tile(i).has_point(p):return "row/"+str(i)
 return ""

func _gui_input(event:InputEvent):
 if not (event is InputEventMouseButton or event is InputEventScreenTouch):return
 accept_event()
 var touch:=event is InputEventScreenTouch
 if not touch:
  if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:command("cancel");return
  if event.button_index==MOUSE_BUTTON_WHEEL_UP and event.pressed:command("up");return
  if event.button_index==MOUSE_BUTTON_WHEEL_DOWN and event.pressed:command("down");return
  if event.button_index!=MOUSE_BUTTON_LEFT or event.double_click:return
 var token:int=event.index if touch else -1
 var key:=hit(event.position)
 if event.pressed:pressed[token]=[key,event.position]
 elif pressed.has(token):
  var previous:Array=pressed[token]
  pressed.erase(token)
  if previous[0]==key and previous[1].distance_to(event.position)<20.:
   pressed.clear();command(key)

func _draw():
 if not ship:return
 face.draw(self)
 if tow_port>=0 or emergency():
  var glyph:String=ship.prompts.glyph("interact" if tow_port>=0 else "field_swap")
  face.key(self,TOW,glyph+"  "+emergency_label(),GOLD,true,"station")
