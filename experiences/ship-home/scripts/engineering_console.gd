# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Local instrument on the ship computer and the physical maintenance stations.
## Everything shown here is read from the current flight, including idle state.
const H=preload("instrument_hardware.gd")
const Instrument=preload("repair_instrument.gd")
const Symbols=preload("res://scripts/bridge_symbols.gd")
const BG=Color("0e202b")
const INSET=Color("142e3a")
const LINE=Color("31525b")
const TEXT=Color("f4eedd")
const DIM=Color("9fbdbf")
const AQUA=Color("7ce2ce")
const HONEY=Color("f4cc87")
const ROSE=Color("ff9386")
const BUS=["Systems","Engines","Emitters"]
const ICON=["shield","boost","charge","boost","shield","radar","radio","jump","charge"]
const COLOR=[AQUA,HONEY,Color("b6bdf5")]
const SERVICE=Rect2(780,24,282,51)
const CLOSE=Rect2(1092,24,144,51)
const STEP_WIDTH:=70
const READOUT=Rect2(44,156,572,240)
const TOOL=Rect2(279,317,305,51)
const STRIP_START:=949
const SEGMENT:=46
signal back
var ship
var station:=""
var local=preload("device_readout.gd").new()

func compact()->bool:
 return station not in ["","computer","switchboard"]

func available()->bool:
 if ship==null or not visible:return false
 if station=="computer":
  var access=ship.computer.access
  return (access.device=="" or (access.device==station and access.valid(ship))) and ship.flight.avionics.world.devices.online("computer") and not ship.crew.bridge.guest
 return ship.computer.access.device==station and ship.computer.access.valid(ship)
var selected:=0
var armed:=false
var note:=""
var tick:=0.0
var spin:=0.

func start(home,id:String) -> void:
 ship=home;station=id;local.reset()
 armed=false;note=""
 selected=1 if id.ends_with("-drive") or id=="fuel-loop" else 0
 show();queue_redraw()

func _process(delta:float) -> void:
 if not is_visible_in_tree():return
 if station=="computer" and not available():
  ship.computer.close();return
 if local.cradle_guard>0.:local.cradle_guard=maxf(0.,local.cradle_guard-delta)
 if local.press_time>0.:
  local.press_time=maxf(0.,local.press_time-delta)
  if local.press_time==0.:queue_redraw()
 tick+=delta
 if tick<.12:return
 var a=ship.flight.avionics
 if a.enabled[0] and (not station.ends_with("-drive") or a.motor_output(station)>0.):
  spin=fposmod(spin+tick*ship.exterior.drive_power*3.,TAU)
 tick=0.;queue_redraw()

func locked() -> String:
 if not available():return "Return to the device"
 var f=ship.flight
 if f.remote_helm:return "Helm in use on another device."
 if f.autopilot.active():return "Autopilot is steering. Resume manual control at the helm first."
 if f.mode!=f.Mode.BERTH and selected>=3:return "Circuit switches are locked until the ship is docked."
 if ship.outside:return "Board the ship to change its systems."
 return ""

func pick(value:int) -> void:
 selected=clampi(value,0,8);note="";armed=false;queue_redraw()

func change(amount:=1) -> void:
 if compact():return
 var a=ship.flight.avionics
 note=locked();queue_redraw()
 if note!="":armed=false;return
 if selected<3:
  a.distribute(selected,amount);note=a.reply
 else:
  var i:=selected-3
  if a.enabled[i] and not armed:
   armed=true;note="Confirm shutdown of %s. Back cancels."%a.MODULES[i];return
  armed=false
  a.module_switch(i)
  note=a.world.devices.circuit_fault(a,i) if a.enabled[i] else ""
  if note=="":note=a.MODULES[i]+(" is online." if a.enabled[i] else " is offline.")
 save_settings()

func save_settings() -> void:
 if ship.flight.mode==ship.flight.Mode.BERTH:
  ship.store.systems=ship.flight.avionics.snapshot()
  if not ship.store.save(ship.rows):note="Changed for this session. "+ship.store.error

func fuel_blocker() -> String:
 if station!="fuel-loop" or not available() or armed:return "Controls locked"
 var restriction:=locked()
 if restriction!="":return restriction
 var pc=ship.computer
 var wallet=pc.wallet
 var reason:String=ship.flight.avionics.blocker("service")
 if reason!="":return reason
 reason=wallet.blocked("fuel",pc.freight_port())
 if reason!="":return reason
 if wallet.pending():return "Payment pending"
 if wallet.service_price("fuel")==0:return "Tank full"
 if not ship.store.writable:return "Save unavailable"
 if wallet.needs_shift():return "Repair & refuel → Dock shift"
 if wallet.total()<1:return "Need 1 credit"
 return ""

func can_service() -> bool:
 return station=="fuel-loop" and fuel_blocker()==""

func fuel_preview(price:int) -> String:
 var a=ship.flight.avionics
 var after:=minf(a.TANK,a.fuel+price*ship.computer.wallet.FUEL_PER_CREDIT)
 return "%.1f → %.1f / %d"%[a.fuel,after,a.TANK]

func can_patch() -> bool:
 var plant=ship.flight.avionics.plant
 return available() and ship.store.writable and not armed and not ship.outside and not ship.flight.remote_helm and not ship.flight.autopilot.active() and plant.health.get(station,100.)<plant.FIELD_LIMIT and ship._station()==station

func calibration_available() -> bool:
 # Healthy ships can exercise the same tool without creating a fault.
 if ship.training.lesson!="repair" or station!="switchboard" or armed or locked()!="":return false
 var plant=ship.flight.avionics.plant
 return ship._station()==station and plant.health.get(plant.weakest(),100.)>=plant.FIELD_LIMIT

func service() -> void:
 if compact():
  local.activate(self,local.selected);return
 if can_patch() or calibration_available():ship.eva.work(station)

func cancel() -> void:
 if compact():local.back(self);return
 if armed:pick(selected)
 else:back.emit()

func move_selection(x:int,y:int) -> void:
 if y!=0:
  if selected>=3:
   if y<0:pick(2)
  else:pick(selected+y)
 elif selected<3:change(x)
 else:pick(3+posmod(selected-3+x,6))

func handle(event:InputEvent) -> void:
 if compact():local.handle(self,event);return
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):cancel()
 elif event.is_action_pressed("next_item"):service()
 elif event.is_action_pressed("ui_down",true):move_selection(0,1)
 elif event.is_action_pressed("ui_up",true):move_selection(0,-1)
 elif event.is_action_pressed("ui_left",true):move_selection(-1,0)
 elif event.is_action_pressed("ui_right",true):move_selection(1,0)
 elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):change()

func bounds(i:int) -> Rect2:
 if i<3:return Rect2(644,156+i*84,592,72)
 return Rect2(44+(i-3)*201,485,187,102)

# One tap, one save. Go through the flight distributor for every unit so
# donor selection, assist override and the six-unit total match the helm.
func set_level(target:int) -> void:
 if compact() or selected>=3:return
 var a=ship.flight.avionics
 var delta:int=clampi(target,0,4)-a.pips[selected]
 if not delta:return
 note=locked();queue_redraw()
 if not note.is_empty():return
 for i in absi(delta):a.distribute(selected,signi(delta))
 note="%s   ·   %d / 4"%[BUS[selected],a.pips[selected]]
 save_settings()

func _gui_input(event:InputEvent) -> void:
 if not ((event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch) or not event.pressed:return
 var p:Vector2=event.position
 accept_event()
 if compact():local.pointer(self,p);return
 if CLOSE.has_point(p):cancel();return
 if SERVICE.has_point(p):service();return
 if TOOL.has_point(p) and diagnostic() and (can_patch() or calibration_available()):service();return
 for i in 9:
  if not bounds(i).has_point(p):continue
  if i!=selected:pick(i)
  if i>=3:change()
  elif p.x<bounds(i).position.x+STEP_WIDTH:change(-1)
  elif p.x>bounds(i).end.x-STEP_WIDTH:change()
  elif p.x>=STRIP_START and p.x<STRIP_START+SEGMENT*4:set_level(1+floori((p.x-STRIP_START)/SEGMENT))
  return

func box(rect:Rect2,fill:Color,edge:Color,r:=12) -> void:
 var style:=StyleBoxFlat.new();style.bg_color=fill;style.border_color=edge
 style.set_corner_radius_all(r);style.set_border_width_all(2);style.anti_aliasing=true
 draw_style_box(style,rect)

func text(at:Vector2,value:String,points:int,ink:=TEXT) -> void:
 draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,points,ink)

func mark(key:String,x:float,y:float,ink:Color,r:=28.0) -> void:
 Symbols.draw(self,key,Vector2(x,y),r,ink)

func gauge(x:int,y:int,key:String,title:String,val:float,ink:Color) -> void:
 mark(key,x+12,y,ink)
 text(Vector2(x+36,y+7),title,19,DIM)
 text(Vector2(x+169,y+7),"%d%%"%roundi(val),20,TEXT)
 H.meter(self,Rect2(x,y+21,221,8),val/100.,22,ink)

func diagnostic()->bool:
 var plant=ship.flight.avionics.plant
 return plant.health.get(station,100.)<100. or calibration_available()

func draw_diagnostic(a):
 var plant=a.plant
 var integrity:float=plant.health[station]
 var test:=calibration_available()
 var low:bool=integrity<plant.FIELD_LIMIT
 var ink:=HONEY if low else AQUA
 Instrument.dial(self,station,Vector2(163,276),integrity,plant.FIELD_LIMIT,ink,AQUA)
 text(Vector2(279,204),plant.TITLES[plant.PARTS.find(station)],24)
 text(Vector2(279,241),"Integrity    %d%%"%floori(integrity),22,ink)
 H.meter(self,Rect2(280,255,302,9),integrity/100.,20,ink)
 var stop:float=280+plant.FIELD_LIMIT*3.02
 draw_line(Vector2(stop,248),Vector2(stop,270),TEXT,2)
 text(Vector2(279,298),"Output factor   %d%%"%roundi(plant.factor(station)*100.),18,DIM)
 if low or test:
  var live:=can_patch() or test
  box(TOOL,Color("194346") if live else BG,AQUA if live else LINE,9)
  mark("work",308,342,AQUA if live else DIM)
  text(Vector2(334,350),"Calibrate tool" if test else "Patch to %d%%"%plant.FIELD_LIMIT,21,TEXT if live else DIM)
 else:
  text(Vector2(279,338),"Full repair",19,AQUA)
  text(Vector2(279,364),"Spacewalk or station service",18,TEXT)

func draw_readout(a):
 H.bezel(self,READOUT,18,H.COPPER)
 for x in [64,596]:
  for y in [176,376]:H.screw(self,Vector2(x,y),x*.01+y*.07)
 if diagnostic():
  draw_diagnostic(a);return
 gauge(78,199,"fuel","Fuel",a.fuel,AQUA if a.fuel>=20 else ROSE)
 gauge(350,199,"shield","Shield",a.shield,AQUA)
 gauge(78,272,"ship","Hull",a.hull,HONEY)
 gauge(350,272,"boost","Capacitor",a.engine,HONEY)
 var drive:float=clampf(ship.exterior.drive_power,0,1) if a.enabled[0] else 0
 var machine=ship.studio.machines
 var book:=Traits.current(ship) if machine.spooling>=1. and machine.rpm>0. else null
 for i in 2:
  var x:=104+272*i
  var key:String=a.plant.PARTS[i]
  var accent:=AQUA if a.enabled[0] else ROSE
  if a.enabled[0] and book and Traits.slower_rotor(book,machine.drive_speed[i],machine.rpm,a.plant.FIELD_LIMIT):
   accent=HONEY
  var power:float=drive*a.plant.factor(key)*a.supply()
  Instrument.rotor(self,Vector2(x,349),26.,accent,spin if i==0 else -spin)
  text(Vector2(x+39,344),"%s   %d%%"%["Port" if i==0 else "Starboard",floori(a.plant.health[key])],19,HONEY if a.plant.health[key]<100. else DIM)
  text(Vector2(x+39,370),("Thrust  %d%%"%roundi(100*power) if drive>0 else "Standby") if a.enabled[0] else "Offline",20,accent)

func draw_bus(a,i:int):
 var y:=192+i*84
 var ink:Color=COLOR[i]
 var r:=bounds(i)
 H.plate(self,r,14,ink if i==selected else H.STEEL,ink.darkened(.45) if i==selected else H.SHADOW)
 H.plate(self,r.grow(-2),12,Color("2c4a54") if i==selected else Color("203b47"),Color("122530"))
 for side:int in [-1,1]:
  var x:=940+side*262
  H.plate(self,Rect2(x-27,y-27,54,54),10,H.SHADOW,H.STEEL)
  H.plate(self,Rect2(x-24,y-24,48,47),8,Color("496573"),Color("213442"))
  mark("minus" if side<0 else "plus",x,y,ink,30)
 mark(ICON[i],741,y,ink,30);text(Vector2(768,y+8),BUS[i],23)
 box(Rect2(946,y-22,190,44),H.SHADOW,LINE,7)
 for k in 4:
  var x:=STRIP_START+k*SEGMENT
  var active:bool=k<a.pips[i]
  H.plate(self,Rect2(x+3,y-16,40,32),5,ink.lightened(.23) if active else Color("31434d"),ink.darkened(.28) if active else Color("15242e"))
  for j in 3:
   draw_line(Vector2(x+17+6*j,y-8),Vector2(x+17+6*j,y+8),Color(H.SHADOW,.27),2.)

func breaker(a,i:int):
 var r:=bounds(i+3)
 var pos:=r.position
 var on:bool=a.enabled[i]
 var focus:=selected==i+3
 var guard:=focus and armed
 var ink:=HONEY if guard else (AQUA if on else ROSE)
 H.plate(self,r,13,HONEY if focus else H.STEEL,H.COPPER if focus else H.SHADOW)
 H.plate(self,r.grow(-3 if focus else -2),10,Color("514338") if guard else Color("2b4651"),Color("112532"))
 mark(ICON[i+3],pos.x+30,513,ink,27)
 text(pos+Vector2(51,35),str(a.MODULE_MW[i])+" MW" if on else "OFF",19,ink)
 var track:=Rect2(pos+Vector2(128,11),Vector2(46,56))
 box(track,H.SHADOW,LINE,8)
 var y:=track.position.y+(3 if on else 23)
 H.plate(self,Rect2(track.position.x+3,y,40,30),6,ink.lightened(.21),ink.darkened(.51))
 for j in 3:
  var p:=Vector2(track.position.x+10,y+9+j*6)
  draw_line(p,p+Vector2(26,0),Color("15323c99"),2)
 var led:=Vector2(pos.x+28,541)
 H.lamp(self,led,ink)
 for j in 7:
  var start:=led+Vector2(15+j*10,4)
  draw_line(start,start+Vector2(5,-8),HONEY if guard else LINE,5,true)
 text(pos+Vector2(15,88),a.MODULES[i],20)

func _draw() -> void:
 if ship==null or not available():return
 if compact():local.draw(self);return
 var f=ship.flight;var a=f.avionics
 draw_rect(Rect2(0,0,1280,720),BG)
 mark("modules",64,49,AQUA,37)
 text(Vector2(102,61),"Engineering",37)
 text(Vector2(365,57),ship.studio.machines.NAMES.get(station,"Ship computer"),23,DIM)
 if a.plant.health.has(station):
  var test:=calibration_available()
  var live:=can_patch() or test
  box(SERVICE,INSET, AQUA if live else LINE)
  var title:="Tool test" if test else ("Repair tool" if live else "Integrity")
  text(Vector2(801,57),"%s   ·   %d%%"%[title,floori(a.plant.health[station])],20,AQUA if live else TEXT)
 box(CLOSE,INSET,LINE);mark("back",1122,49,TEXT);text(Vector2(1151,57),"Cancel" if armed else "Back",22)
 draw_line(Vector2(44,94),Vector2(1236,94),LINE,2)
 text(Vector2(44,133),"SHIP   /   "+("DOCKED" if f.mode==f.Mode.BERTH else "IN FLIGHT"),18,DIM)
 text(Vector2(644,133),"DISTRIBUTION",18,DIM)
 text(Vector2(1100,133),"%d / %d MW"%[a.reactor_draw(),roundi(a.REACTOR_MW*a.plant.factor(a.plant.BUS))],21,ROSE if a.supply()<1 else AQUA)
 H.meter(self,Rect2(851,119,222,11),float(a.reactor_draw())/maxf(1.,a.REACTOR_MW*a.plant.factor(a.plant.BUS)),a.REACTOR_MW,ROSE if a.supply()<1 else AQUA)
 draw_readout(a)
 for i in 3:draw_bus(a,i)
 var thermal:=ROSE if a.heat>=80 else (HONEY if a.heat>=Traits.value(Traits.current(ship),"engineering","hotspot_threshold",80.) else AQUA)
 text(Vector2(280,453),"Heat   %d%%"%roundi(a.heat),18,thermal)
 H.meter(self,Rect2(410,441,135,8),a.heat*.01,14,thermal)
 text(Vector2(575,453),"Shield reset   %.1f s"%a.shield_delay if a.shield_delay>0 else "Cooling   %.1f / s"%a.radiators(),18,DIM)
 text(Vector2(44,453),"CIRCUIT BREAKERS",18,DIM)
 text(Vector2(1064,453),"%d / 6   ONLINE"%a.enabled.count(true),18,DIM)
 H.vents(self,Vector2(886,441),14)
 for i in 6:breaker(a,i)
 var hint:=locked()
 if hint=="":
  if note!="":hint=note
  elif selected>=3:hint=a.world.devices.circuit_fault(a,selected-3)
  elif station in a.world.devices.POWER and a.world.devices.fault(a,station)!="":hint=a.world.devices.instruction(a,station)
 if hint=="" and can_patch():hint="Equip the repair tool and hold to weld. For full repair, use a spacewalk or a station."
 if hint=="" and calibration_available():hint="Test the repair tool here. Calibration leaves integrity unchanged."
 if hint=="" and a.plant.weakest()!="":
  var key:String=a.plant.weakest()
  hint="%s at %d%%   ·   %s"%[a.plant.TITLES[a.plant.PARTS.find(key)],roundi(a.plant.health[key]),"Visit the unit below deck to bypass the fault." if a.plant.health[key]<a.plant.FIELD_LIMIT else "Full repair by spacewalk or at a station."]
 if hint=="":hint="Tap a segment or use left / right to allocate. Move down to the breakers." if selected<3 else ("Switch off "+a.MODULES[selected-3]+"   ·   Confirmation required" if a.enabled[selected-3] else "Reconnect "+a.MODULES[selected-3])
 text(Vector2(46,635),hint,21,HONEY if armed else DIM)

func hints() -> Array:
 if compact():return local.hints(self)
 var rows:Array=[["vertical","Select"]]
 if selected>=3 or locked()=="":rows.append(["horizontal","Allocate" if selected<3 else "Circuit"])
 if locked()=="":
  rows.append(["interact","Confirm" if armed else ("Increase" if selected<3 else "Switch")])
 if can_patch():rows.append(["next_item","Repair tool"])
 elif calibration_available():rows.append(["next_item","Test tool"])
 rows.append(["cancel_ship","Cancel" if armed else "Back"])
 return rows
