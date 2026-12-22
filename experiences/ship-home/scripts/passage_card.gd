# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An inspection in the open atlas. The selected map point, course, fuel
## and control of the helm remain untouched until the relevant command.
const Plan=preload("passage_plan.gd")
const Face=preload("passage_display.gd")
const FUEL=preload("fuel_splitter.gd")
var active:=false
var target:=-1
var choices:Array=[]
var choice:=0
var action:="plot"
var notice:=""
var armed:={}
var signature:=[]
var hull:=""
var captain:=""
var tilt:=false
var repeat:=0.
var refresh_in:=0.
var returning:=false
var face:=Face.new()
var editor:=preload("passage_editor.gd").new()
var pressed:={}

static func t(key:String)->String:return Plan.t(key)

func open(c,id:int,continuing:=false):
 var a=c.helm.a
 var f=c.helm.f
 if not Plan.known(a,id) or f.expedition.away():return
 var ship=f.get_parent()
 hull=ship.store.model;captain=ship.profile
 editor.active=false
 target=id;active=true;returning=continuing
 choice=0;action="plot";notice="";armed={};tilt=false;repeat=.25
 c.down.clear();pressed.clear()
 rebuild(c,true)
 c.queue_redraw()

func valid(c)->bool:
 var ship=c.helm.f.get_parent()
 return ship.store.model==hull and ship.profile==captain and c.helm.pilot.seated and not ship.crew.bridge.guest and not c.helm.f.remote_helm and not c.helm.f.expedition.away()

func close(c):
 editor.active=false
 active=false;choice=0;target=-1;choices.clear();armed.clear();pressed.clear()
 c.down.clear()
 c.helm.cursor=clampi(c.helm.cursor,0,maxi(0,c.controls().size()-1))
 c.queue_redraw()

func back(c):
 if editor.active:face.hits.clear();pressed.clear();editor.back(c,self);return
 if not armed.is_empty():
  armed={};notice="";c.queue_redraw()
 else:close(c)

func state(c)->Array:
 var f=c.helm.f
 var a=f.avionics
 var ship=f.get_parent()
 var wallet=ship.computer.wallet
 # Capture the on-screen quote and physical interlocks, not a cached price.
 # A moving ship can cross a threshold even without using fuel.
 return [a.sector,Plan.here(f),a.fuel,a.installed.has("economiser"),a.sustained_drive(),
  a.enabled[0],a.enabled[4],a.deployed,a.airlock_busy,a.plant.deployed,a.raid.block(),
  a.world.devices.launch_blocker(),a.charge>0,a.transit>0,f.mode,ship.store.writable,
  wallet.total(),wallet.pending(),a.itinerary.pending.duplicate()]

func selected()->Dictionary:return choices[choice] if choice>=0 and choice<choices.size() else {}

func rebuild(c,initial:=false):
 var f=c.helm.f
 var a=f.avionics
 var old:Array=[] if initial else selected().get("stops",[])
 choices=Plan.options(f,target)
 if returning and target==Plan.here(f) and a.itinerary.active():
  var round_trip:=Plan.forecast(f,a.itinerary.pending)
  choices=[round_trip] if not round_trip.is_empty() else []
 if choices.is_empty():close(c);return
 choice=0
 if initial and returning:old=a.itinerary.pending.duplicate()
 # A saved itinerary may contain a custom detour rather than the shortest
 # corridor. Do not silently shorten it when showing it again.
 if returning and a.itinerary.active() and target==a.itinerary.goal() and not choices.any(func(item):return item.stops==a.itinerary.pending):
  var saved:=Plan.forecast(f,a.itinerary.pending)
  if not saved.is_empty():choices.insert(1,saved)
 if not old.is_empty():
  choice=maxi(0,choices.find_custom(func(item):return item.stops==old))
 elif initial and choices.size()>1 and choices[0].legs[0].need>a.fuel:
  choice=1
 signature=state(c);refresh_in=.35
 if action=="fuel" and bill(c).is_empty():action="plot"
 if not armed.is_empty() and armed!=bill(c):armed={};notice=t("Conditions changed · Check again")
 c.queue_redraw()

func bill(c)->Dictionary:
 var offer:=selected()
 if offer.is_empty():return {}
 var step:Dictionary=offer.legs[0]
 var f=c.helm.f
 var a=f.avionics
 var ship=f.get_parent()
 var wallet=ship.computer.wallet
 var site:=Plan.here(f)
 if step.price<=0 or step.minimum>a.TANK or not step.station:return {}
 if wallet.pending() or wallet.blocked("fuel",site)!="" or not ship.store.writable:return {}
 if step.price>wallet.total() or step.price>wallet.quote("fuel"):return {}
 return {"site":site,"before":a.fuel,"added":step.added,"cost":step.price,"total":wallet.total(),"to":step.to,"hull":hull}

func advice(c)->String:
 var offer:=selected()
 if offer.is_empty():return ""
 var f=c.helm.f
 var a=f.avionics
 var ship=f.get_parent()
 var wallet=ship.computer.wallet
 if wallet.pending():return t("Payment pending")
 if not notice.is_empty():return notice
 if not armed.is_empty():return t("After payment · %d cr · Tank %.1f")%[armed.total-armed.cost,armed.before+armed.added]
 var why:=Plan.blocker(f,offer)
 if why!="":return why
 var first:Dictionary=offer.legs[0]
 if first.coast:return t("Local station · No cruise or jump needed")
 if first.missing>0.:
  if not bill(c).is_empty():return t("Top up here or save the course for later")
  var rate:=FUEL.output("salvage","ice")
  var ice:=ceili((first.minimum-a.fuel)/rate)
  if a.world.devices.online() and ship.store.drift.stock.get("ice",0)>=ice:
   return t("Lower deck · Split %d ice for this leg")%ice
  if first.station and wallet.needs_shift():return t("No credits · Dock shift at Repair & refuel")
  if first.station and first.price>wallet.total():return t("Short by %d cr · Choose a stop or earn credits")%(first.price-wallet.total())
  if not first.station:return t("Refuel at a station or use the splitter")
  return t("Check the fuel system on the lower deck")
 if offer.total>wallet.total():return t("Plan to earn %d cr before refuelling")%(offer.total-wallet.total())
 if offer.legs.size()>1 and offer.total>0:return t("Dock and refuel at the stop · No automatic payment")
 if a.itinerary.active() and a.itinerary.pending!=offer.stops:return t("This will replace the saved trip")
 return t("Ready · Engage the autopilot separately")

func choose(c,index:int):
 if choices.is_empty():return
 choice=posmod(index,choices.size())
 action="plot";armed={};notice=""
 c.queue_redraw()

func act(c,which:String):
 if which=="back":back(c);return
 if not active:return
 if not valid(c):close(c);return
 if editor.active:
  var page:String=editor.mode
  editor.act(c,self,which)
  if page!=editor.mode or not editor.active:face.hits.clear();pressed.clear()
  return
 if which=="stops":face.hits.clear();editor.start(c,self);return
 if which in ["left","right"]:choose(c,choice+(-1 if which=="left" else 1));return
 if which.begins_with("tab/"):choose(c,which.get_slice("/",1).to_int());return
 var f=c.helm.f
 var ship=f.get_parent()
 var a=f.avionics
 var old:=selected()
 if old.is_empty():return
 var prior:=signature
 rebuild(c)
 if not active:return
 var offer:=selected()
 if prior!=signature or old.stops!=offer.stops or old.legs[0].need!=offer.legs[0].need:
  notice=t("Conditions changed · Check again");armed={};return
 if which=="fuel":
  var fresh:=bill(c)
  if fresh.is_empty():armed={};return
  action="fuel";notice=""
  if armed!=fresh:armed=fresh;return
  armed={}
  var answer:String=ship.computer.wallet.pay("fuel",fresh.site,-1,fresh.cost)
  notice=t("Fuel added · %d cr")%fresh.cost if a.fuel>fresh.before else Plan.L.t(answer,"devices")
  action="plot";rebuild(c)
  return
 if which!="plot":return
 if not armed.is_empty():armed={};action="plot";return
 if ship.computer.wallet.pending():return
 var details:Array=a.itinerary.details if a.itinerary.pending==offer.stops else []
 var error:String=a.itinerary.select_route(f,offer.stops,details)
 if error!="":notice=error;return
 close(c)
 c.helm.open("")

func input(c,e:InputEvent)->bool:
 if not active:return false
 if editor.active and e is InputEventKey and e.is_pressed() and editor.key(c,e):return true
 if e.is_action_pressed("pause_ship"):return false
 if e is InputEventMouse or e is InputEventScreenDrag or e is InputEventScreenTouch:return pointer(c,e)
 if not e.is_pressed() or e.is_echo():return true
 if e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"):back(c)
 elif editor.active:
  var key:int=e.button_index if e is InputEventJoypadButton else -1
  if key==JOY_BUTTON_DPAD_LEFT or e.is_action_pressed("ui_left"):editor.move(c,-1,0)
  elif key==JOY_BUTTON_DPAD_RIGHT or e.is_action_pressed("ui_right"):editor.move(c,1,0)
  elif key==JOY_BUTTON_DPAD_UP or e.is_action_pressed("ui_up"):editor.move(c,0,-1)
  elif key==JOY_BUTTON_DPAD_DOWN or e.is_action_pressed("ui_down"):editor.move(c,0,1)
  elif e.is_action_pressed("previous_item"):editor.scroll(c,-1)
  elif e.is_action_pressed("next_item"):editor.scroll(c,1)
  elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept") or (e is InputEventKey and e.is_action_pressed("helm_action")):act(c,editor.focus)
 elif e.is_action_pressed("ui_left") or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_DPAD_LEFT) or e.is_action_pressed("previous_item"):act(c,"left")
 elif e.is_action_pressed("ui_right") or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_DPAD_RIGHT) or e.is_action_pressed("next_item"):act(c,"right")
 elif e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down") or (e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]):
  swap(c,-1 if e.is_action_pressed("ui_up") or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_DPAD_UP) else 1)
 elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept") or (e is InputEventKey and e.is_action_pressed("helm_action")):act(c,action)
 return true

func swap(c,by:=1):
 var keys:=["plot"]
 if not bill(c).is_empty():keys.append("fuel")
 if armed.is_empty():keys.append("stops")
 action=keys[posmod(keys.find(action)+by,keys.size())]
 notice=""
 c.queue_redraw()

func update(c,dt:float):
 if not valid(c):close(c);return
 refresh_in-=dt
 if refresh_in<=0.:
  if signature!=state(c) or c.helm.f.velocity.length_squared()>.01:
   if editor.active:editor.calculate(c);signature=state(c)
   else:rebuild(c)
  refresh_in=.35
 var axis:Vector2=c.helm.pilot.sticks.move_stick()
 if axis.length()<.32:tilt=false
 repeat=maxf(0.,repeat-dt)
 if axis.length()>.65 and not tilt and repeat<=0.:
  tilt=true;repeat=.18
  var side:=signi(roundi(axis.x)) if absf(axis.x)>=absf(axis.y) else 0
  var updown:=signi(roundi(axis.y)) if side==0 else 0
  if editor.active:editor.move(c,side,updown)
  elif side!=0:act(c,"left" if side<0 else "right")
  else:swap(c,updown)
 c.queue_redraw()

func pointer(c,e:InputEvent)->bool:
 if not (e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag):return false
 if e is InputEventScreenTouch or e is InputEventMouseButton:
  if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:
   if e.pressed:
    match e.button_index:
     MOUSE_BUTTON_WHEEL_UP:act(c,"left")
     MOUSE_BUTTON_WHEEL_DOWN:act(c,"right")
     MOUSE_BUTTON_RIGHT:back(c)
   return true
  var key:int=e.index if e is InputEventScreenTouch else -1
  var p:Vector2=c.to_ui(e.position)
  var id:=face.hit(p)
  if e.pressed:pressed[key]=[id,p]
  elif pressed.has(key):
   var start:Array=pressed[key]
   pressed.erase(key)
   if start[0]==id and start[1].distance_to(p)<18. and id!="":act(c,id)
 return true
