# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An inspection in the open atlas. The selected map point, course, fuel
## and control of the helm remain untouched until the relevant command.
const Plan=preload("passage_plan.gd")
const Face=preload("passage_display.gd")
const EditorFace=preload("passage_editor_face.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Card=preload("atlas_card.gd")
const TOP_UP:=Rect2(413,507,304,56)
const COURSE:=Rect2(735,507,322,56)
const LEFT:=Rect2(94,134,53,Paper.TAB_HEIGHT)
const RIGHT:=Rect2(1006,134,53,Paper.TAB_HEIGHT)
const TABS:=Rect2(LEFT.end.x+Paper.TAB_GAP,LEFT.position.y,RIGHT.position.x-LEFT.end.x-2.*Paper.TAB_GAP,Paper.TAB_HEIGHT)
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
var return_action:=""
var face:=PaperTicket.new()
var editor:=preload("passage_editor.gd").new()
var pressed:={}
var name_entry:LineEdit
const NAME:=Rect2(167,151,686,72)
const TYPE:=Rect2(862,151,123,72)

func enter_name(c)->void:
 if not name_entry:
  name_entry=LineEdit.new()
  name_entry.name="TripTitle"
  name_entry.max_length=32
  name_entry.context_menu_enabled=false
  name_entry.alignment=HORIZONTAL_ALIGNMENT_CENTER
  Paper.stationery(name_entry,24)
  name_entry.add_theme_color_override("font_selected_color",Paper.DARK)
  c.add_child(name_entry)
 name_entry.add_theme_font_override("font",Card.font())
 name_entry.text=editor.title;name_entry.show()
 place_entry(c)
 if not c.helm.prompts or not c.helm.prompts.gamepad:
  name_entry.grab_focus();name_entry.select_all()

func place_entry(c)->void:
 name_entry.position=c.ui_offset()+NAME.position*c.ui_scale()
 name_entry.scale=Vector2.ONE*c.ui_scale()
 name_entry.size=NAME.size

func leave_name(c)->void:
 if name_entry and name_entry.visible:
  c.finish_typing()
  name_entry.release_focus();name_entry.hide();name_entry.text=""

func naming()->bool:return editor.active and editor.mode=="name"


static func t(key:String)->String:return Plan.t(key)

func open(c,id:int,continuing:=false):
 var a=c.helm.a
 var f=c.helm.f
 if not Plan.known(a,id) or f.expedition.away():return
 var ship=f.get_parent()
 hull=ship.store.model;captain=ship.profile
 var controls:Array=c.controls()
 return_action=controls[c.helm.cursor] if not c.places and c.helm.cursor>=0 and c.helm.cursor<controls.size() else ""
 editor.active=false
 target=id;active=true;returning=continuing
 choice=0;action="plot";notice="";armed={};tilt=false;repeat=.25
 c.release_pointer();face.hits.clear()
 rebuild(c,true)
 c.queue_redraw()

func valid(c)->bool:
 var ship=c.helm.f.get_parent()
 return ship.store.model==hull and ship.profile==captain and c.helm.pilot.seated and not ship.crew.bridge.guest and not c.helm.f.remote_helm and not c.helm.f.expedition.away()

func close(c):
 leave_name(c)
 editor.active=false
 active=false;choice=0;target=-1;choices.clear();armed.clear();pressed.clear()
 c.release_pointer();face.hits.clear()
 if c.places and c.directory.search.active and c.directory.scope(c)==c.directory.visible_scope:
  c.directory.search.resize(c)
 var controls:Array=c.controls()
 var prior:=controls.find(return_action)
 c.helm.cursor=prior if prior>=0 else clampi(c.helm.cursor,0,maxi(0,controls.size()-1))
 c.queue_redraw()

func back(c):
 if c.composing():c.finish_typing();return
 if naming():leave_name(c)
 if editor.active:face.hits.clear();pressed.clear();editor.back(c,self);return
 if not armed.is_empty():
  armed={};notice="";action="fuel";face.hits.clear();pressed.clear();c.queue_redraw()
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
 var previous:=choices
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
 # A refreshed forecast can reuse the same tab index for a different port.
 if not initial:
  if previous.size()!=choices.size():face.hits.clear();pressed.clear()
  else:
   for i in choices.size():
    if previous[i].stops!=choices[i].stops:
     face.hits.clear();pressed.clear();break
 signature=state(c);refresh_in=.35
 if action=="fuel" and bill(c).is_empty():action="plot"
 if not armed.is_empty() and armed!=bill(c):
  armed={};action="plot";face.hits.clear();pressed.clear();notice=t("Conditions changed · Check again")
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
 face.hits.clear();pressed.clear()
 c.queue_redraw()

func act(c,which:String):
 if which=="back":back(c);return
 if not active:return
 if not valid(c):close(c);return
 if editor.active:
  var page:String=editor.mode
  if naming():
   if which=="type":
    c.compose(name_entry)
    if not editor.typed:name_entry.select_all()
    return
   editor.title=name_entry.text
  editor.act(c,self,which.trim_suffix("/after"))
  if page!=editor.mode or not editor.active:
   face.hits.clear();pressed.clear()
   if naming():enter_name(c)
   elif page=="name":leave_name(c)
  return
 if which=="stops":
  if armed.is_empty():face.hits.clear();editor.start(c,self)
  return
 if which in ["left","right"]:choose(c,choice+(-1 if which=="left" else 1));return
 if which.begins_with("tab/"):
  var slot:=which.get_slice("/",1).to_int()
  if PaperTicket.tab_rect(choices.size(),choice,slot).has_area():choose(c,slot)
  return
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
  notice=t("Conditions changed · Check again");armed={};face.hits.clear();pressed.clear();return
 if which=="fuel":
  var fresh:=bill(c)
  if fresh.is_empty():armed={};return
  action="fuel";notice=""
  if armed!=fresh:
   # Confirm is a distinct target. Another press at the original spot
   # cancels, as does the default focus on the confirmation sheet.
   armed=fresh;action="plot";face.hits.clear();pressed.clear()
   return
  armed={}
  var answer:String=ship.computer.wallet.pay("fuel",fresh.site,-1,fresh.cost)
  notice=t("Fuel added · %d cr")%fresh.cost if a.fuel>fresh.before else Plan.L.t(answer,"devices")
  action="plot";face.hits.clear();pressed.clear();rebuild(c)
  return
 if which!="plot":return
 if not armed.is_empty():armed={};action="fuel";face.hits.clear();pressed.clear();return
 if ship.computer.wallet.pending():return
 var details:Array=a.itinerary.details if a.itinerary.pending==offer.stops else []
 var error:String=a.itinerary.select_route(f,offer.stops,details)
 if error!="":notice=error;return
 close(c)
 c.helm.open("")

func input(c,e:InputEvent)->bool:
 if not active:return false
 if e is InputEventMouse or e is InputEventScreenDrag or e is InputEventScreenTouch:return c.pointer(e)
 if naming():
  if c.composer_input(e):return true
  if e.is_action_pressed("previous_item") and e is InputEventJoypadButton:act(c,"type");return true
  if e is InputEventKey and name_entry.has_focus():
   var key:int=e.physical_keycode if e.physical_keycode else e.keycode
   if key in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_DOWN,KEY_UP]:
    if e.pressed and not e.echo:
     if key==KEY_ESCAPE:back(c)
     elif key in [KEY_UP,KEY_DOWN]:name_entry.release_focus()
     else:act(c,editor.focus)
    return true
   return false
  if e is InputEventJoypadButton and e.pressed:name_entry.release_focus()
  if e is InputEventKey and e.is_pressed() and editor.key(c,e):
   name_entry.text=editor.title;return true
 if e.is_action_pressed("pause_ship"):return false
 if not e.is_pressed() or e.is_echo():return true
 if e.is_action_pressed("cancel_ship") or (e is InputEventKey and e.is_action_pressed("ui_cancel")):back(c)
 elif editor.active:
  var key:int=e.button_index if e is InputEventJoypadButton else -1
  if key==JOY_BUTTON_DPAD_LEFT or e.is_action_pressed("ui_left"):editor.move(c,-1,0)
  elif key==JOY_BUTTON_DPAD_RIGHT or e.is_action_pressed("ui_right"):editor.move(c,1,0)
  elif key==JOY_BUTTON_DPAD_UP or e.is_action_pressed("ui_up"):editor.move(c,0,-1)
  elif key==JOY_BUTTON_DPAD_DOWN or e.is_action_pressed("ui_down"):editor.move(c,0,1)
  elif e.is_action_pressed("previous_item"):editor.scroll(c,-1)
  elif e.is_action_pressed("next_item"):editor.scroll(c,1)
  elif e.is_action_pressed("interact") or (e is InputEventKey and (e.is_action_pressed("ui_accept") or e.is_action_pressed("helm_action"))):act(c,editor.focus)
 elif e.is_action_pressed("ui_left") or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_DPAD_LEFT) or e.is_action_pressed("previous_item"):act(c,"left")
 elif e.is_action_pressed("ui_right") or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_DPAD_RIGHT) or e.is_action_pressed("next_item"):act(c,"right")
 elif e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down") or (e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]):
  swap(c,-1 if e.is_action_pressed("ui_up") or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_DPAD_UP) else 1)
 elif e.is_action_pressed("interact") or (e is InputEventKey and (e.is_action_pressed("ui_accept") or e.is_action_pressed("helm_action"))):act(c,action)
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
 if naming():
  place_entry(c)
  if editor.title!=name_entry.text:editor.title=name_entry.text;editor.typed=true;editor.notice=""
 refresh_in-=dt
 if refresh_in<=0.:
  if signature!=state(c) or c.helm.f.velocity.length_squared()>.01:
   if editor.active:editor.calculate(c);signature=state(c)
   else:rebuild(c)
  refresh_in=.35
 if c.digital_navigation() or c.composing() or (naming() and name_entry.has_focus()):
  tilt=false;c.queue_redraw();return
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
 if naming() and NAME.has_point(c.to_ui(e.position)) and pressed.is_empty():return false
 if e is InputEventScreenTouch or e is InputEventMouseButton:
  if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:
   if e.pressed:
    match e.button_index:
     MOUSE_BUTTON_WHEEL_UP:act(c,"left")
     MOUSE_BUTTON_WHEEL_DOWN:act(c,"right")
     MOUSE_BUTTON_RIGHT:back(c)
   return true
  var key:=Vector2i(e.device,e.index if e is InputEventScreenTouch else -1)
  var p:Vector2=c.to_ui(e.position)
  var id:=face.hit(p)
  if e.pressed:
   if pressed.is_empty():pressed[key]=[id,p,choice,armed.duplicate(),editor.mode,editor.cursor,editor.page,editor.saved_index]
   else:pressed.clear()
  elif pressed.has(key):
   var start:Array=pressed[key]
   pressed.erase(key)
   if e.canceled or start[0]!=id or start[1].distance_to(p)>=18. or id=="":return true
   if start.slice(2)==[choice,armed,editor.mode,editor.cursor,editor.page,editor.saved_index]:act(c,id)
 elif not pressed.is_empty():
  var key:=Vector2i(e.device,e.index if e is InputEventScreenDrag else -1)
  if pressed.has(key) and c.to_ui(e.position).distance_to(pressed[key][1])>=18.:pressed.clear()
 return true

# Atlas-only views. Reuse the editor command grid, conditions, notices,
# time formatting and hit registry without changing the instrument theme.
class PaperStops extends EditorFace:
 func totals(c,d,y:float,offer:Dictionary):
  if offer.is_empty():return
  var x:=443.
  var price:String=t("%d cr")%offer.total if not (offer.beyond or offer.dry) else "—"
  for item in [["clock","≈ "+duration(offer.seconds)],["fuel","≈ %.1f"%offer.burn],["market","≈ "+price if price!="—" else price]]:
   I.draw(c,item[0],Vector2(x,y),20,Paper.HEAD)
   d.label(c,x+19,y,item[1],116,18,Paper.DARK)
   x+=147.

 func note(c,d,text:String,colour:Color=TEXT,y:=465.):
  var warm:=colour in [BRASS,RED]
  Paper.pill(c,Rect2(93,y-25,966,50),Paper.PEACH if warm else Paper.FERN)
  d.label(c,116,y,text,922,20,Paper.ROSE if colour==RED else Paper.DARK)

 func strip(c,d,e,rows:Array,top:float,offer:Dictionary,compact:=false,proposed:=false):
  var a=c.helm.a
  var count:=mini(3,rows.size())
  var offset:=clampi(e.cursor-1,0,rows.size()-count)
  var span:=880./count
  var height:=85. if compact else 102.
  var width:=minf(395.,span-16.)
  for i in count:
   var slot:int=offset+i
   var row:Dictionary=rows[slot]
   var here:bool=slot==e.cursor
   var changed:bool=proposed and row!=e.rows[slot]
   var tile:=Rect2(136.+span*(i+.5)-width*.5,top,width,height)
   var p:=tile.position
   var marked:bool=here and e.focus in ["stop","inspect"]
   # Both orders in the comparison are interactive, including the upper row.
   d.hits["pick/"+str(slot)+("/after" if proposed else "")]=tile
   Card.surface(c,tile,marked,tile.has_point(c.hover))
   if changed or (here and not marked):
    Paper.pill(c,Rect2(p.x+23,p.y+height-7,width-46,4),Paper.HONEY if changed else Paper.SEA)
   c.draw_circle(p+Vector2(26,25),15.,Paper.HEAD if here else Paper.BLUE,true,-1,true)
   d.label(c,p.x+26,p.y+25,str(slot+1),26,17,Paper.CREAM if here else Paper.DARK,.5)
   var place:String=a.CATALOG[row.id].name if Plan.known(a,row.id) else t("Destination unavailable")
   d.label(c,p.x+51,p.y+25,place,width-90.,21,Paper.DARK)
   if Order.fixed(row,e.bound):I.draw(c,"pin",p+Vector2(width-22,24.),19,Paper.GOLD)
   I.draw(c,Plan.ICONS[Plan.PURPOSES.find(row.intent)],p+Vector2(26,54),19,Paper.HEAD)
   d.label(c,p.x+49,p.y+54,t(row.intent),width-94,18,Paper.HEAD)
   I.draw(c,"auto" if row.land else "manual",p+Vector2(width-22,54.),20,Paper.HEAD)
   if not compact and not offer.is_empty():
    var leg:Dictionary=offer.legs[slot]
    var tag:String=t("Thrusters") if leg.coast else t("Need %d")%leg.need
    d.label(c,p.x+15,p.y+80,tag,width*.46,16,Paper.MUTED)
    d.label(c,tile.end.x-15,p.y+80,t("Leg %s")%duration(leg.seconds+leg.jumps*(a.SHIFT_TIME+3.)),width*.42,16,Paper.MUTED,1.)
  if rows.size()>1:
   # Top and bottom rows share commands. Keep their hit boxes distinct.
   var suffix:="/after" if proposed else ""
   d.button(c,"prev"+suffix,Rect2(83,top+height*.5-24,49,48),"","back",false)
   d.button(c,"next"+suffix,Rect2(1020,top+height*.5-24,49,48),"","next",false)

 func archive(c,d,e):
  var a=c.helm.a
  var records:Array=a.itinerary.saved
  var writing:bool=e.mode=="name"
  var erase:bool=e.mode=="delete"
  var rows:Array=e.rows if writing else records[e.saved_index].stops
  var name:String=e.title if writing else records[e.saved_index].name
  var heading:String=t("Save trip") if writing else t("Saved trips")+"   %d / %d"%[e.saved_index+1,records.size()]
  d.label(c,119,92,heading,675.,28)
  if writing:
   d.button(c,"type",TYPE,"ABC","list",c.composing())
   if c.composing():
    note(c,d,Card.paper("Keyboard"),TEXT,506.)
    return
  else:
   var field:=Rect2(167,151,818,72)
   if not erase:d.hits["bookmark"]=field
   Card.surface(c,field,e.focus=="bookmark",field.has_point(c.hover) and not erase)
   d.label(c,576,186,name,767.,29,Paper.HEAD,.5)
  if not writing and not erase and records.size()>1:
   d.button(c,"prev",Rect2(94,160,54,54),"","back",false)
   d.button(c,"next",Rect2(1004,160,54,54),"","next",false)
  var n:=rows.size()
  var size:=minf(222.,914./mini(4,n))
  for i in n:
   var k:=i%4
   var col:=mini(n-i+k,4)
   var x:=576.-size*col*.5+k*size
   var y:=269.+floori(i*.25)*58.
   var id:int=rows[i].id
   I.draw(c,"pin" if rows[i].pin else "course",Vector2(x+13,y),19,Paper.GOLD if rows[i].pin else Paper.HEAD)
   d.label(c,x+30,y,a.CATALOG[id].name if Plan.known(a,id) else "—",size-32.,18,Paper.DARK)
  var msg:String=t("Type a name or keep this one") if writing else t("Load into draft · Recalculate from here")
  if writing and c.helm.prompts and c.helm.prompts.gamepad:
   msg+="    ·    "+c.helm.prompts.glyph("previous_item")+"  "+Card.paper("Keyboard")
  if erase:msg=t("Delete this saved trip?")
  note(c,d,e.notice if e.notice!="" else msg,BRASS if erase or e.notice!="" else TEXT)
  var commands:={"cancel":[t("Cancel"),"back"],"write":[t("Save trip"),"copy"],
   "delete":[t("Delete"),"minus",RED],"erase":[t("Delete"),"minus",RED],"load":[t("Load trip"),"list"]}
  var opts:Array=["cancel","write"] if writing else (["cancel","erase"] if erase else ["delete","load"])
  actions(c,d,e,a,opts,509,commands)

class PaperTicket extends Face:
 var stops:=PaperStops.new()

 static func payment_rect(paying:bool,confirming:bool)->Rect2:
  return COURSE if paying==confirming else TOP_UP

 static func tab_rect(count:int,current:int,index:int)->Rect2:
  if count<2:return Rect2()
  var shown:=mini(count,3)
  var first:=clampi(current-1,0,count-shown)
  return Paper.tab_area(TABS.position,TABS.size.x,shown,index-first)

 # The chart already owns the canvas transform, including any letterboxing.
 # Draw the counter's diamond in chart units so the ticket stays in that space.
 static func wallet_coin(c:Control,at:Vector2)->void:
  c.draw_circle(at,11.25,Paper.SUN,true,-1,true)
  c.draw_circle(at,8.75,Paper.GOLD,false,1.875,true)
  var tip:=Vector2.UP*6.25
  var side:=Vector2.RIGHT*3.25
  c.draw_colored_polygon(PackedVector2Array([at+tip,at+side,at-tip,at-side]),Paper.GOLD)

 func label(c,x:float,y:float,value:String,width:float,px:int,col:Color=INK,anchor:=0.):
  # The shared editor still supplies its semantic instrument colours.
  var ink:Color=col
  if col in [INK,BASE]:ink=Paper.DARK
  elif col==AQUA:ink=Paper.HEAD
  elif col==TEXT:ink=Paper.MUTED
  elif col==BRASS:ink=Paper.GOLD
  elif col==RED:ink=Paper.ROSE
  super.label(c,x,y,value,width,px,ink,anchor)

 func button(c,key:String,r:Rect2,value:String,symbol:String,lit:bool,col:=AQUA,enabled:=true):
  if enabled:hits[key]=r
  if key.begins_with("site/"):
   Card.surface(c,r,lit,r.has_point(c.hover))
   I.draw(c,symbol,r.position+Vector2(28,39),27,Paper.HEAD)
   return
  Card.command(c,r,value,symbol,lit,r.has_point(c.hover),not enabled,col==RED)

 func rail(c,offer:Dictionary,f):
  var a=f.avionics
  var sites:Array=[Plan.here(f)]+offer.stops.slice(0,3)
  var span:=763./(sites.size()-1)
  for i in sites.size():
   var node:=Vector2(194.+span*i,258.)
   var id:int=sites[i]
   var last:=i==sites.size()-1
   if not last:
    var step:Dictionary=offer.legs[i]
    var ink:=Paper.GOLD if step.missing>0 else Paper.HEAD
    var mid:=node.x+span*.5
    c.draw_dashed_line(node+Vector2(32,0),node+Vector2(span-33,0),ink,2.,7.)
    for j in maxi(step.jumps-1,0):
     c.draw_circle(node+Vector2(span*(j+1.)/step.jumps,0.),4.,ink,true,-1,true)
    I.draw(c,"next",node+Vector2(span-44,0),19,ink)
    label(c,mid,232,t("Thrusters") if step.coast else t("Need %d")%step.minimum,span-63.,19,ink,.5)
    var lower:String=t("No fuel") if step.coast else t("At arrival ≈ %d")%maxi(0,floori(step.after))
    label(c,mid,281,lower,span-63.,17,Paper.MUTED,.5)
   var more:bool=last and offer.stops.size()>3
   var fill:=Paper.BLUE if i==0 else (Paper.SOFT if last and not more else Paper.SUN)
   c.draw_circle(node,27.,fill,true,-1,true)
   var icon:="ship" if i==0 else ("station" if Plan.port(a,id) else "pin")
   I.draw(c,icon,node,30,Paper.HEAD)
   var place:String=a.CATALOG[id].name if id>=0 else a.SECTORS[a.sector]
   if more:place+="  +%d"%(offer.stops.size()-3)
   label(c,node.x,315,place,minf(span-8.,215.),20,Paper.DARK,.5)

 func draw(c,card):
  hits.clear();font=Card.font()
  var offer:Dictionary=card.selected()
  if offer.is_empty():return
  var f=c.helm.f
  var a=f.avionics
  var wallet=f.get_parent().computer.wallet
  var first:Dictionary=offer.legs[0]
  Paper.card(c,Rect2(58,40,1036,555),Paper.CREAM,36)
  button(c,"back",Rect2(906,65,153,49),t("Back"),"back",false)
  if card.editor.active:
   stops.draw(c,self,card.editor)
   return
  I.draw(c,"course",Vector2(107,89),32,Paper.HEAD)
  label(c,136,89,t("Flight plan"),310,29,Paper.HEAD)
  Paper.pill(c,Rect2(460,65,196,49),Paper.SOFT)
  I.draw(c,"fuel",Vector2(487,89),23,Paper.HEAD)
  label(c,508,89,"%.1f / %d"%[a.fuel,a.TANK],136,21)
  Paper.pill(c,Rect2(670,65,217,49),Paper.PEACH)
  wallet_coin(c,Vector2(697,89))
  label(c,720,89,t("%d cr")%wallet.total(),151,21,Paper.DARK)
  var n:int=card.choices.size()
  if n>1:
   button(c,"left",LEFT,"","back",false)
   button(c,"right",RIGHT,"","next",false)
   for index in n:
    var tab:=tab_rect(n,card.choice,index)
    if not tab.has_area():continue
    var alt:Dictionary=card.choices[index]
    var caption:String=t("Direct") if alt.legs.size()==1 else t("Via %s")%a.CATALOG[alt.stops[0]].name
    if alt.stops.size()>2:caption=t("Stops")+" · "+str(alt.stops.size())
    hits["tab/"+str(index)]=tab
    var hot:=tab.has_point(c.hover)
    var ink:=Paper.tab_pill(c,tab,index==card.choice,hot,Card.owns_confirm(false,hot))
    I.draw(c,"course" if index==0 else "fuel",tab.position+Vector2(24,23),22,ink)
    Card.caption(c,tab.grow_individual(-43,0,-12,0),caption,ink,19,HORIZONTAL_ALIGNMENT_LEFT)
   for k in n:
    c.draw_circle(Vector2(576+(k-(n-1.)*.5)*13,194),3.,Paper.SEA if k==card.choice else Paper.RULE,true,-1,true)
  else:
   Paper.pill(c,Rect2(LEFT.position,Vector2(RIGHT.end.x-LEFT.position.x,Paper.TAB_HEIGHT)),Paper.FERN)
   I.draw(c,"course",Vector2(121,157),22,Paper.HEAD)
   label(c,149,157,t("Direct") if offer.stops.size()==1 else t("Stops")+" · "+str(offer.stops.size()),700,20,Paper.HEAD)
  rail(c,offer,f)
  c.draw_dashed_line(Vector2(97,341),Vector2(1056,341),Paper.RULE,2.,6.)
  var data:=[[t("Jumps"),"%d  ×  %d  =  %d"%[offer.jumps,int(a.JUMP_COST),offer.shift],"jump"],
   [t("Cruise"),"≈ %.1f"%offer.cruise,"auto"],
   [t("Reserve"),"+%d"%f.autopilot.RESERVE,"shield"]]
  for i in data.size():
   var x:=113.+i*183.
   I.draw(c,data[i][2],Vector2(x,376),22,Paper.HEAD)
   label(c,x+21.,376,data[i][0],144.,18,Paper.MUTED)
   label(c,x+21.,405,data[i][1],150.,21)
  var order:Dictionary={}
  for leg in offer.legs:
   if leg.price>0:order=leg;break
  var concern:bool=first.missing>0. or offer.total>wallet.total() or not card.armed.is_empty()
  Paper.card(c,Rect2(652,355,405,75),Paper.PEACH if concern else Paper.FERN,20,false)
  I.draw(c,"fuel",Vector2(680,393),26,Paper.HEAD)
  if first.own>0.:
   label(c,707,378,t("Before departure"),330,18,Paper.DARK)
   label(c,707,406,t("Need %d")%first.minimum,334,21,Paper.HEAD)
  elif not order.is_empty():
   var port:String=t("Before departure") if order.from<0 else a.CATALOG[order.from].name
   label(c,707,378,port,330,18,Paper.DARK)
   var prefix:="≈ " if order.from>=0 else ""
   label(c,707,406,prefix+t("+%.1f fuel · %d cr")%[order.added,order.price],334,21,Paper.HEAD)
  else:label(c,707,394,t("No top-up needed"),330,20,Paper.HEAD)
  Paper.lines(c,Rect2(94,444,964,54),card.advice(c),21,Paper.ROSE if concern else Paper.HEAD)
  var buy:Dictionary=card.bill(c)
  var prompt:bool=not card.armed.is_empty()
  if not buy.is_empty():
   var word:String=t("Pay %d cr")%buy.cost if prompt else t("Top up · %d cr")%buy.cost
   button(c,"fuel",payment_rect(true,prompt),word,"fuel",card.action=="fuel",RED if prompt else BRASS)
  button(c,"plot",payment_rect(false,prompt),t("Cancel") if prompt else t("Set course"),"back" if prompt else "course",card.action=="plot",AQUA,not wallet.pending())
  label(c,97,521,c.confirm_key()+"  "+t("Select"),117,16,Paper.MUTED)
  label(c,97,550,"← →   ↑ ↓" if n>1 else "↑ ↓",118,18,Paper.HEAD)
  if not prompt:button(c,"stops",Rect2(219,507,181,56),t("Stops"),"list",card.action=="stops")
