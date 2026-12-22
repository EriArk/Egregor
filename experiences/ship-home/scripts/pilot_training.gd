# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The coach observes the real ship. It never flies, equips or spends for the pilot.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Shore=preload("shore_text.gd")
const WORK=preload("res://scripts/field_training.gd").LESSONS
var practice:=preload("res://scripts/field_training.gd").new()
const FLIGHT={
 "walk":["Moving around","user","Turn the camera, walk across the deck and jump.",3],
 "deck":["Finding your way","terminal","Visit the ship computer and take the pilot seat.",2],
 "power":["Cockpit instruments","charge","Read the scope and move a unit of power between systems.",3],
 "flight":["First takeoff","launch","Lift off, change heading, apply thrust and brake.",4],
 "local":["Fly to a landing pad","pad","Set a local course, fly to an island or station and land.",4],
 "region":["Between regions","chart","Plot a route to a distant port, make the jumps and dock.",5],
 "scanner":["Field scanner","scan","Leave a docked ship, equip the scanner and take a reading.",4]}
const OPERATIONS=preload("res://scripts/operations_training.gd").LESSONS
const DRILLS=preload("holo_course.gd").DRILLS
const PARKOUR_TAB=3
const SCHOOL=preload("academy_flight.gd").LESSONS
const SCHOOL_TAB=5
const MISSIONS=preload("research_training.gd").LESSONS
const GOALS=preload("academy_tasks.gd").GOALS
var research:=preload("research_training.gd").new()
var tasks:=preload("academy_tasks.gd").new()
var record:=0.
const TABS=[["Flight","ship",FLIGHT],["Work & field","work",WORK],["Operations","modules",OPERATIONS],["Parkour","boost",DRILLS],["Missions","ticket",MISSIONS],["Academy","ship",SCHOOL]]
var operations:=preload("res://scripts/operations_training.gd").new()
var LESSONS:Dictionary=FLIGHT.merged(WORK).merged(OPERATIONS).merged(DRILLS).merged(MISSIONS).merged(SCHOOL)
var ship
var pilot:=""
var done:Array[String]=[]
var lesson:=""
var step:=0
var destination:=-1
var origin:=-1
var reference:=Vector3.ZERO
var allocation:Array=[]
var timer:=0.0
var elapsed:=0.0
var trip:=preload("first_voyage.gd").new()
var voyage:=false
var intro:=false
var helm_seen:=false
var cue:Array=[]
var title:=""
var badge:=""
var tone:=Deck.AQUA
var seen_scan:=""
var display
var motion:=0.0
var pad:bool:
 get:return ship.prompts.gamepad

func _ready() -> void:
 mouse_filter=MOUSE_FILTER_IGNORE
 size=Vector2(408,121);hide()
 display=get_node_or_null("/root/GameDisplay")
 practice.setup(self)
 operations.setup(self)
 research.setup(self);tasks.setup(self)
 for id in GOALS:LESSONS[id]=GOALS[id]+[1]
 ship.flight.avionics.course_set.connect(_course)
 if ship.flight.landing.radio:ship.flight.landing.radio.lesson=self
 get_viewport().size_changed.connect(_position)

func _switch_pilot() -> void:
 stop()
 pilot=ship.profile;done.clear();record=0.;helm_seen=false
 trip.reset({});trip.story.reset({});trip.payday.reset({})
 ship.finds.reset([])
 if pilot=="":return
 var file:=ConfigFile.new()
 var path:=_file()
 if file.load(path)==OK:
  var progress=file.get_value("training","voyage",{})
  if progress is Dictionary:trip.reset(progress)
  trip.story.reset(file.get_value("training","return_flight",{}))
  trip.payday.reset(file.get_value("training","payday",{}))
  helm_seen=file.get_value("training","helm",false)==true
  ship.finds.reset(file.get_value("training","finds",[]))
  record=maxf(0.,float(file.get_value("training","trial",0.)))
  for id in LESSONS:
   if file.get_value("lessons",id,false)==true:done.append(id)
 else:
  intro=true;timer=13.0

func _file() -> String:
 return ship.store.directory.path_join(pilot.sha256_text()+"-training.cfg")

func _save() -> bool:
 if pilot=="" or pilot!=ship.profile:return false
 var file:=ConfigFile.new()
 trip.save(file);trip.payday.save(file)
 if not trip.story.record.is_empty():file.set_value("training","return_flight",trip.story.record)
 file.set_value("training","seen",true)
 file.set_value("training","helm",helm_seen)
 file.set_value("training","finds",ship.finds.known.keys())
 file.set_value("training","trial",record)
 for id in done:file.set_value("lessons",id,true)
 var path:=_file()
 if DirAccess.make_dir_recursive_absolute(ship.store.directory)!=OK or file.save(path+".tmp")!=OK or DirAccess.rename_absolute(path+".tmp",path)!=OK:
  ship.notify("Could not save training progress")
  return false
 return true

func dismiss_intro() -> void:
 if pilot!=ship.profile:_switch_pilot()
 if intro:_save()
 intro=false;timer=0.0;hide()

func section(tab:int) -> Array:
 return TABS[tab][2].keys()

func active_tab() -> int:
 if voyage or (lesson=="" and trip.progress.decision in ["started","later"]):return 0
 if lesson in GOALS:return 0
 for i in TABS.size():
  if lesson in TABS[i][2]:return i
  if lesson=="" and section(i).any(func(id):return id!="sandbox" and id not in done):return i
 return 0

func suggested(tab:=0) -> int:
 var ids:=section(tab)
 if lesson in ids:return ids.find(lesson)
 for id in ids:
  if id!="sandbox" and id not in done:return ids.find(id)
 return 0

func begin_voyage() -> void:
 trip.start()

func stop() -> void:
 voyage=false
 lesson="";step=0;destination=-1;origin=-1
 cue=[];intro=false;timer=0.0;elapsed=0.0;motion=0.0;seen_scan="";hide()

func certify(id:String,seconds:=0.) -> void:
 if pilot=="" or pilot!=ship.profile or id not in LESSONS:return
 if id not in done:done.append(id)
 if id=="trial" and seconds>0. and (record==0. or seconds<record):record=seconds
 _save()

func begin(id:String) -> void:
 if id not in LESSONS or id in DRILLS or id in SCHOOL:return
 dismiss_intro()
 if id==lesson:
  # Keep the current motion reference and step when taking this drill on its own.
  voyage=false
  return
 stop();lesson=id;origin=ship.flight.avionics.sector
 if id in WORK:practice.begin()
 elif id in OPERATIONS:operations.begin()
 elif id in MISSIONS:research.begin()
 _checkpoint()

func _checkpoint() -> void:
 var w=ship.walker
 reference=Vector3(w.yaw,w.pitch,0) if step==0 else w.position
 if lesson=="flight":reference=-ship.flight.attitude.z
 allocation=ship.flight.avionics.pips.duplicate()
 motion=0.0;elapsed=0.0

func _next() -> void:
 step+=1
 if voyage:trip.next();return
 if step<LESSONS[lesson][3]:
  _checkpoint();return
 if lesson not in done:done.append(lesson)
 var finished:String=LESSONS[lesson][0]
 var complete:="Training complete"
 var progress:="%s   ·   %d / %d complete. Open Training for another lesson."
 if lesson in ["scanner","fishing"] and ship.desktop_input:
  finished=Shore.t(ship,trip.text(finished))
  complete=Shore.t(ship,complete)
  progress=Shore.t(ship,progress)
 stop();_save();timer=6.0
 _hint(_pause_key(),complete,progress%[finished,done.size(),LESSONS.size()-1])

func _pause_key() -> String:return "Start" if pad else "P"
func _accept() -> String:return ship.prompts.menu_key(true) if pad else "Enter"
func _back() -> String:return ship.prompts.menu_key(false) if pad else "Esc"
func _key(group:int,index:int,fallback:String) -> String:
 return ship.desktop_input.caption(group,index) if ship.desktop_input else fallback
func _pilot() -> String:
 if not pad:return _key(1,15,"Enter")
 var key:int=ship.desktop_input.physical(3,JOY_BUTTON_B) if ship.desktop_input else JOY_BUTTON_B
 return ship.prompts.button_name(key)
func _stations() -> String:return ship.prompts.button_name(JOY_BUTTON_BACK) if pad else _key(0,16,"M")
func _chart() -> String:
 if pad:return "D-pad ↑"
 return _key(1,26,"3") if ship.desktop_input else "Y + ↑"
func _stand() -> String:
 if not pad:return "Esc"
 var key:int=ship.desktop_input.physical(3,JOY_BUTTON_A) if ship.desktop_input else JOY_BUTTON_A
 return "Hold "+ship.prompts.button_name(key)

func _compact() -> bool:
 return ship.computer.visible or ship.fabricator.visible or ship.dock.visible

func _top() -> float:
 if display and display.meter.visible:return 56.
 if voyage and ship.status and ship.status.visible and ship.status.position.y<56.:return 56.
 return 18.

func _position() -> void:
 var screen:=get_viewport_rect().size
 if _compact():
  scale=Vector2.ONE*minf(1.0,minf(screen.x/1280.,screen.y/720.))
  size=Vector2(1200,48)
  position=Vector2((screen.x-size.x*scale.x)*.5,screen.y-54*scale.y)
  return
 size=Vector2(408,101 if ship.quick.visible else 121)
 if not cue.is_empty() and cue.back()!="":size.y+=34
 scale=Vector2.ONE*minf(1.0,screen.x/900.0)
 position=Vector2(18,_top())
 if ship.instruments.page in ["Chart","Local"]:position.y=screen.y*.135
 elif ship.quick.visible:position=Vector2((screen.x-size.x*scale.x)/2,8)
 elif ship.eva.phase==ship.eva.Phase.LOCKER:
  # Align with the suit selector, leaving the helmet and kit in view.
  var unit:=minf(screen.x/1152.,screen.y/648.)
  scale=Vector2.ONE*(394./size.x)*unit
  position=Vector2(42.*unit,(screen.y-unit*648.)*.5+501.*unit)
 elif ship.eva.active or ship.fighter.active or ship.rover.driving:
  position.y=maxf(position.y,87.*minf(screen.x/1152.,screen.y/648.))

func _hint(key:String,action:String,why:String,station_note:=false) -> void:
 var heading:=trip.text("Pilot training")
 var signal_hint:=trip.story.preview>0.
 if signal_hint:heading=trip.story.text(trip.story.CHAPTER)
 elif voyage:heading="%d / %d   ·   "%[trip.Progress.STAGES.find(lesson)+1,trip.Progress.STAGES.size()]+trip.text(trip.TITLES[lesson][0])
 elif lesson!="":heading=LESSONS[lesson][0]
 if ship.quick.visible and not station_note and lesson not in OPERATIONS and lesson not in GOALS and lesson not in MISSIONS:why="Select a station to move there and use it." if lesson not in ["scanner","fishing","mining"] else "The lift takes you down to the surface."
 if voyage or intro or lesson in ["contract","cargo"]:
  action=trip.text(action);why=trip.text(why)
 if lesson in ["scanner","fishing"] and ship.desktop_input and not signal_hint:
  heading=Shore.t(ship,trip.text(heading))
  action=Shore.t(ship,trip.text(action),"dock" if action=="Disembark" else "shore")
  why=Shore.t(ship,trip.text(why))
  if key in ["Arrows","D-pad"]:key=Shore.t(ship,key)
 var alternate:=trip.alternative() if voyage and not signal_hint and not ship.quick.visible and not _compact() and ship.instruments.page=="" else ""
 var next:=[key,action,why,heading,step,ship.quick.visible,_compact(),ship.instruments.page,pad,_top(),ship.eva.phase,ship.fighter.active,ship.rover.driving,alternate]
 if next==cue and visible:return
 cue=next;title=heading;badge=trip.TITLES[lesson][1] if voyage else (LESSONS[lesson][1] if lesson!="" else "assigned")
 tone=Deck.AQUA if lesson!="" else Deck.GOLD
 if signal_hint:badge="radio";tone=Deck.GOLD
 _position();show();queue_redraw()

func _ribbon(font:Font) -> void:
 # Replace the generic footer only while coaching inside a full-screen terminal.
 Deck.Icons.draw(self,badge,Vector2(26,24),24,tone)
 var x:=50.
 var key:String=cue[0]
 if not key.is_empty():
  if pad and key in ["A","B","X","Y","×","△","○","□","←","→","↑","↓"]:
   Deck.Icons.pad_button(self,key,Vector2(x+13,24),Deck.GOLD,Deck.BG);x+=38.
  else:
   var w:=font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+20.
   draw_style_box(Deck.frame(Deck.GOLD,Deck.GOLD,0,0,6),Rect2(x,10,w,28))
   draw_string(font,Vector2(x,30),key,HORIZONTAL_ALIGNMENT_CENTER,w,17,Deck.BG);x+=w+12.
 var width:=minf(360.,font.get_string_size(cue[1],HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+8.)
 draw_string(font,Vector2(x,31),cue[1],HORIZONTAL_ALIGNMENT_LEFT,width,19,Deck.INK)
 x+=width+10
 var back:=_back()+"  Back"
 draw_string(font,Vector2(size.x-145,30),back,HORIZONTAL_ALIGNMENT_RIGHT,126,16,Deck.AQUA)
 var available:=size.x-x-150
 var px:=clampi(floori(17.*available/maxf(1.,font.get_string_size(cue[2],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)),13,17)
 draw_string(font,Vector2(x,30),cue[2],HORIZONTAL_ALIGNMENT_LEFT,available,px,Deck.MUTED)

func _draw() -> void:
 if cue.is_empty() or cue[6]!=_compact():return
 var font:=trip.font()
 var panel:=Deck.frame(Color("0a1b27ef"),Color(tone,.45),0,0,12)
 panel.shadow_color=Color(0,0,0,.26);panel.shadow_size=4
 draw_style_box(panel,Rect2(Vector2.ZERO,size))
 if _compact():_ribbon(font);return
 Deck.Icons.draw(self,badge,Vector2(24,21),20,tone)
 draw_string(font,Vector2(43,27),title.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,249,15,tone)
 if lesson!="" and trip.story.preview<=0.:
  var count:int=trip.Progress.STEPS[trip.Progress.STAGES.find(lesson)] if voyage else LESSONS[lesson][3]
  for i in count:
   draw_rect(Rect2(size.x-17-(count-i)*17,19,13,4),Deck.AQUA if i<step else (Deck.GOLD if i==step else Deck.LINE))
 var key:String=cue[0]
 var margin:=15.0
 if pad and key in ["A","B","X","Y","×","△","○","□","←","→","↑","↓"]:
  Deck.Icons.pad_button(self,key,Vector2(30,51),Deck.GOLD,Deck.BG)
  margin=56
 elif pad and key in ["Hold ×","Hold △","Hold ○","Hold □"]:
  draw_string(font,Vector2(15,57),"Hold",HORIZONTAL_ALIGNMENT_LEFT,45,17,Deck.GOLD)
  Deck.Icons.pad_button(self,key.right(1),Vector2(77,51),Deck.GOLD,Deck.BG)
  margin=101
 elif key!="":
  var key_width:=minf(158,font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+21)
  var key_size:=mini(17,floori(17*(key_width-12)/maxf(1,font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)))
  draw_style_box(Deck.frame(Deck.GOLD,Deck.GOLD,0,0,6),Rect2(15,37,key_width,28))
  draw_string(font,Vector2(15,51+key_size*.36),key,HORIZONTAL_ALIGNMENT_CENTER,key_width,key_size,Deck.BG)
  margin+=key_width+10
 var width:=size.x-margin-12
 var px:=mini(20,floori(20*width/maxf(1,font.get_string_size(cue[1],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)))
 draw_string(font,Vector2(margin,51+px*.35),cue[1],HORIZONTAL_ALIGNMENT_LEFT,width,px,Deck.INK)
 var note_px:=16
 var note_height:=29 if ship.quick.visible else 49
 while note_px>12 and font.get_multiline_string_size(cue[2],HORIZONTAL_ALIGNMENT_LEFT,size.x-29,note_px).y>note_height:note_px-=1
 draw_multiline_string(font,Vector2(15,82),cue[2],HORIZONTAL_ALIGNMENT_LEFT,size.x-29,note_px,2,Deck.MUTED)
 if cue.back()!="":
  # A second path on the same card, only while the matching action is available.
  draw_line(Vector2(15,117),Vector2(size.x-15,117),Deck.LINE)
  var shortcut:=_pause_key()
  var key_width:=font.get_string_size(shortcut,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+16.
  draw_style_box(Deck.frame(Color(tone,.13),tone,0,0,5),Rect2(15,124,key_width,23))
  draw_string(font,Vector2(15,141),shortcut,HORIZONTAL_ALIGNMENT_CENTER,key_width,15,tone)
  var route:="Training  →  "+str(cue.back())
  var space:=size.x-key_width-40.
  var points:=mini(16,floori(16.*space/font.get_string_size(route,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x))
  draw_string(font,Vector2(25+key_width,141),route,HORIZONTAL_ALIGNMENT_LEFT,space,points,Deck.INK)

func _process(dt:float) -> void:
 if not ship.cabin_ready or ship.paused or ship.transit_locked or ship.suspended_for_focus:return
 if pilot!=ship.profile:_switch_pilot()
 trip.payday.refresh(dt)
 if ship.flight.expedition.away():trip.story.silence();hide();return
 if display and display.request_training and pilot!="":
  display.request_training=false;ship._pause(true);ship.menu.open_training();return
 if pilot!="":trip.poll()
 if ship.paused:return
 if intro and ship.store.tracked_job!="":dismiss_intro()
 if trip.story.tick(dt):return
 if not helm_seen and pilot!="" and ship.walker.seated and not ship.flight.remote_helm and not ship.dock.visible and not ship.computer.visible and ship.instruments.page=="":
  helm_seen=true;_save()
  if lesson=="" and "flight" not in done and ship.store.tracked_job=="":
   intro=true;timer=10.
 if timer>0:
  if ship.quick.visible or ship.galley.visible or ship.fishing.phase==ship.fishing.Phase.AQUARIUM or (_compact() and intro) or ship.dock.visible or ship.fitting.active or ship.instruments.page!="":
   hide()
   if intro:dismiss_intro()
   return
  if not intro:
   if _compact():ship.prompts.strip.hide()
   if not visible or cue[6]!=_compact():
    cue[6]=_compact();_position();show();queue_redraw()
  timer=maxf(0,timer-dt)
  if intro:
   if ship.walker.seated:_hint(_pause_key(),"First time at the helm?","Training → Flight → First takeoff covers steering and braking. The Flight academy uses a practice ship.")
   else:_hint(_pause_key(),"Start with one short trip","Choose Training → First voyage. Take a delivery or go straight to an island survey.")
  if timer==0:
   if intro:dismiss_intro()
   hide()
  return
 if lesson=="":return
 # The sled owns the vehicle until handoff. Its travel cannot satisfy
 # either driving lesson. Keep the actual bay actions on screen.
 if lesson in OPERATIONS and ship.bay.active and (ship.bay.actor==ship.fighter or ship.bay.actor==ship.rover):
  operations.last_position=Vector3.ZERO
  hide();return
 if _compact():ship.prompts.strip.hide()
 elapsed+=dt
 if elapsed<.066:return
 var span:=elapsed;elapsed=0
 if voyage:trip.update(span);return
 if lesson in GOALS:tasks.update();return
 if lesson in MISSIONS:research.update();return
 if lesson in OPERATIONS:
  operations.update(span);return
 if ship.eva.active or ship.fighter.active or ship.rover.driving or ship.editing or ship.fitting.active or ship.galley.visible or ship.riding or is_instance_valid(ship.leisure) or ship.survey.visible or ship.garden.active or ship.fishing.phase==ship.fishing.Phase.AQUARIUM:
  hide();return
 if lesson in WORK:
  practice.update();return
 if ship.fabricator.visible or ship.mine.active or ship.fishing.phase!=ship.fishing.Phase.AWAY:
  hide();return
 if ship.computer.visible:
  if lesson=="deck" and step==0 and not ship.outside and ship._station()=="computer":_next()
  hide();return
 if ship.dock.visible:
  _hint(_back(),"Return to the helm","Close port services to reach the flight controls.");return
 var w=ship.walker
 if lesson=="scanner":_scanner(span);return
 if lesson=="walk":
  if w.seated:_stand_hint()
  elif ship.quick.visible:_hint(_back(),"Close Stations","Return to the deck to practise movement.")
  else:_move(w)
  return
 if ship.outside:
  _hint(ship.prompts.action_symbol(),"Board your ship","Return to the boarding lift to reach the cockpit.");return
 if lesson=="deck" and step==0:
  if w.seated:_stand_hint()
  else:_visit("computer","Ship computer","Check cargo and ship upgrades without leaving the cabin.")
  return
 if not w.seated:
  _visit("pilot","Cockpit","Take the pilot seat to reach the flight controls.");return
 if ship.flight.remote_helm:
  _hint(_pilot(),"Request the helm","Wait for control before continuing.");return
 match lesson:
  "deck":_next()
  "power":_systems()
  "flight":_fly(span)
  "local","region":_passage()

func _stand_hint() -> void:
 if ship.instruments.page!="":_close_panel()
 else:_hint(_stand(),"Leave the pilot seat","Stand up to move around the cabin.")

func _close_panel() -> void:
 _hint(_back(),"Close the panel","Return to the flight view to use the helm.")

func _visit(id:String,place:String,why:String) -> void:
 if ship.quick.visible:
  if ship.quick.selected==id:_hint(_accept(),place if id=="dock_lift" else "Open "+place,why)
  else:_hint("D-pad" if pad else "Arrows","Select "+place,why)
 elif ship._station()==id:_hint(ship.prompts.action_symbol(),"Use "+place,why)
 else:_hint(_stations(),"Open Stations","Choose "+place+" to go there directly. You can also walk up to it.")

func _move(w) -> void:
 match step:
  0:
   if absf(w.yaw-reference.x)+absf(w.pitch-reference.y)>.34:_next();return
   _hint("RS" if pad else "Mouse","Look around","Turn towards an open stretch of deck. Forward follows the camera.")
  1:
   if w.is_moving:motion+=Vector2(w.position.x-reference.x,w.position.z-reference.z).length()
   reference=w.position
   if motion>=1.2:_next();return
   var keys:="LS" if pad else "  ".join([_key(0,0,"W"),_key(0,2,"A"),_key(0,1,"S"),_key(0,3,"D")])
   _hint(keys,"Move around","Walk a few steps. Turn the camera as you move to steer.")
  2:
   if w.velocity.y>1.2 and not w.is_on_floor():_next();return
   var key:int=ship.desktop_input.physical(2,JOY_BUTTON_A) if ship.desktop_input else JOY_BUTTON_A
   _hint(ship.prompts.button_name(key) if pad else _key(0,5,"Space"),"Jump","A short jump clears low obstacles without using the jetpack.")

func _systems() -> void:
 var page:String=ship.instruments.page
 var a=ship.flight.avionics
 if step==0:
  if page=="Scope":_next();return
  if page!="":_close_panel();return
  var key:int=ship.desktop_input.physical(3,JOY_BUTTON_RIGHT_STICK) if ship.desktop_input else JOY_BUTTON_RIGHT_STICK
  _hint(ship.prompts.button_name(key) if pad else _key(1,21,"V"),"Open the scope","The locator shows nearby contacts relative to your ship.");return
 if page!="Power":
  if page!="":_close_panel()
  else:_hint("D-pad ↓" if pad else (_key(1,27,"4") if ship.desktop_input else "Y + ↓"),"Open Power","Read the split between shields, engines and equipment.")
  if step==2:step=1
  return
 if step==1:_next();return
 if a.pips!=allocation and not a.auto_power():_next();return
 if ship.instruments.cursor>=3:_hint("D-pad ↑" if pad else "↑","Select a system","Choose one of the three energy rows.");return
 _hint("←  →","Shift one power unit","Power is shared. Raising one system draws from another. Your choice stays in effect.")

func _launch() -> bool:
 var f=ship.flight
 if f.mode==f.Mode.BERTH:
  var blocker:String=f.launch_blocker()
  if not blocker.is_empty():_hint("","Launch blocked",blocker+".")
  else:_hint(_pilot(),"Launch","Lift clear of the pad before turning or using forward thrust.")
  return true
 if f.mode==f.Mode.DEPARTING:
  _hint("","Lifting off","Let the ship finish clearing the pad.");return true
 if f.mode==f.Mode.LANDING:
  if f.landing.method=="manual":
   _hint("",f.landing.status(f),f.landing.t("Align all four supports and descend gently."));return true
  _hint("","Landing","Wait for touchdown. The pilot action cancels the approach.");return true
 return false

func _fly(dt:float) -> void:
 var f=ship.flight
 if ship.instruments.page!="":_close_panel();return
 if _launch():return
 if f.autopilot.active():
  _hint(_pilot(),"Take manual control","Autopilot is flying. Take over to practise manoeuvres.");return
 if step==0:_next();return
 match step:
  1:
   if reference.angle_to(-f.attitude.z)>.13:_next();return
   var steering:="Mouse" if ship.desktop_input else _key(1,2,"A")+" / "+_key(1,3,"D")
   if pad:steering="RS" if f.guidance.simple else ship.prompts.button_name(JOY_BUTTON_LEFT_SHOULDER)+" + RS"
   _hint(steering,"Turn a little","Steer left or right towards open space. Keep the nose above the horizon.")
  2:
   if f.throttle>0.02 and f.velocity.dot(-f.attitude.z)>1.0:_next();return
   _hint(ship.prompts.trigger(true) if pad else (_key(1,12,"Space") if ship.desktop_input else "]"),"Apply gentle thrust","Use a short burst. The ship will keep moving when you release thrust.")
  3:
   if Input.is_action_pressed("pilot_brake") or (not ship.desktop_input and Input.is_physical_key_pressed(KEY_TAB)):motion+=dt
   if motion>0 and f.velocity.length()<1.0 and absf(f.throttle)<.01:_next();return
   _hint(ship.prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER) if pad else _key(1,13,"Tab"),"Hold to brake","Slow below 1 m/s before you open the atlas. Braking also cuts thrust.")

# Only an actual course selection counts. The default cockpit contact isn't a plotted trip.
func _valid(id:int) -> bool:
 var f=ship.flight
 var a=f.avionics
 if id<0 or id>=a.CATALOG.size():return false
 var data:Dictionary=a.CATALOG[id]
 if data.kind not in ["island","station"] or not data.has("site"):return false
 if f.mode==f.Mode.BERTH and data.site==f.berth:return false
 if lesson=="region":return data.sector!=origin and data.kind=="station"
 return data.sector==a.sector

func _course(id:int) -> void:
 if voyage and ship.profile==pilot:trip.course_selected(id);return
 if lesson not in ["local","region"] or ship.profile!=pilot:return
 if destination==id:return
 if _valid(id):destination=id
 else:destination=-1
 step=1 if destination>=0 else 0

func _plot(required:=-1) -> void:
 var hud=ship.instruments
 var a=ship.flight.avionics
 var remote:=lesson=="region"
 var goal:="a station in another region" if remote else "a different station or island here"
 if required>=0:
  var target:Dictionary=a.CATALOG[required]
  goal=str(target.name)+" in "+str(a.SECTORS[target.sector])
  remote=target.sector!=a.sector
 if hud.page=="":
  _hint(_chart(),"Open the atlas","Plot a course to "+goal+".");return
 var wrong_region:bool=hud.chart.region!=a.CATALOG[required].sector if required>=0 else ((remote and hud.chart.region==origin) or (not remote and hud.chart.region!=a.sector))
 if hud.page=="Chart":
  if wrong_region and required>=0:
   _hint("←  →","Choose a region","Look for "+goal+".")
  elif wrong_region:
   _hint("←  →","Choose a region","Choose a different cluster for a jump." if remote else "Select the current cluster for a local trip.")
  else:_option("Explore cluster","Open the detailed map to pick a landing site.")
  return
 if hud.page!="Local":_close_panel();return
 if hud.chart.editing:
  _hint(_back(),"Return to contacts","A custom point has no pad. Choose a station or island instead.");return
 if wrong_region:
  _hint(_back(),"Return to regions","Look for "+goal+".");return
 if (hud.chart.focus!=required if required>=0 else not _valid(hud.chart.focus)):
  _hint("←  →","Choose a landing site","Cycle through contacts. Pick "+goal+".");return
 _option("Plot route" if hud.chart.region!=a.sector else "Set course","Target "+str(a.CATALOG[hud.chart.focus].name)+". The canopy marker will guide you.")

func _option(label:String,why:String) -> void:
 var hud=ship.instruments
 var index:int=hud.chart.controls().find(label)
 if index<0:_hint(_back(),"Back to the atlas","Select a landing site to continue.")
 elif hud.cursor!=index:_hint("↑  ↓","Select "+label,why)
 else:_hint(_accept(),label,why)

func _autopilot_panel() -> void:
 var hud=ship.instruments
 var a=ship.flight.avionics
 if hud.page=="Chart" and hud.chart.region==a.sector:_option("Explore cluster","Check the destination before starting autopilot.")
 elif hud.page=="Local" and hud.chart.focus==destination and not hud.chart.editing:
  _option("Fly on autopilot","Autopilot will stop above the pad. You control the landing.")
 else:_close_panel()

func _passage(required:=-1) -> void:
 var f=ship.flight
 var a=f.avionics
 if required>=0:destination=required
 if destination<0:_plot();return
 var entry:Dictionary=a.CATALOG[destination]
 if f.mode==f.Mode.BERTH and f.berth==entry.site:
  if required>=0:return
  step=LESSONS[lesson][3]-1;_next();return
 if f.mode==f.Mode.LANDING:
  if required<0 and f.destination==entry.site:step=LESSONS[lesson][3]-1
  _launch();return
 var distant:bool=a.sector!=entry.sector
 var hud=ship.instruments
 if (a.arrival_target if a.route>=0 else a.target)!=destination or f.autopilot.mark_sector>=0:
  if required<0:step=0;destination=-1
  _plot(required);return
 if hud.page!="":
  if hud.page=="Landing":
   _hint(_pilot(),f.landing.t("Landing options"),f.landing.t("Confirm to begin. Cancel to keep flying."));return
  if f.mode==f.Mode.FLYING and not f.autopilot.active() and not distant and not f.in_approach(entry.site) and not f.guidance.simple:_autopilot_panel()
  else:_close_panel()
  return
 if _launch():return
 if required<0:step=2 if distant or lesson=="local" else 3
 if a.transit>0 or a.charge>0:
  _hint("","Crossing regions","Hold course through the jump. The next leg is selected automatically.");return
 var port:String=entry.name
 if f.autopilot.active():
  _hint("",f.autopilot.phase+" · "+port,"Autopilot will stop above the pad. Steering or braking returns control to you.");return
 if a.deployed:
  var stow:int=ship.desktop_input.physical(3,JOY_BUTTON_Y) if ship.desktop_input else JOY_BUTTON_Y
  _hint(ship.prompts.button_name(stow) if pad else _key(1,23,"T"),"Stow equipment","Retract hardpoints to enable the drive.");return
 if not distant and f.guiding_to_pad():
  var rule:String=f.clearance()
  if rule=="Request docking clearance":
   var issue:String=a.blocker("hail")
   if issue!="":_hint("","Check communications",issue);return
   _hint(_pilot(),"Request a landing pad","Within 850 m, ask "+port+" for clearance before landing.");return
  if rule=="":
   if required<0:step=LESSONS[lesson][3]-1
   _hint(_pilot(),"Land at "+port,"Pad authorised. Confirm the final descent." if entry.kind=="station" else "Islands have open pads. Confirm descent without requesting clearance.");return
  if f.in_approach(entry.site) and not f.assisted:
   var manual_key:=""
   if rule=="Slow below 2.5 m/s":manual_key=ship.prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER) if pad else _key(1,13,"Tab")
   elif rule=="Disengage cruise":manual_key=ship.prompts.button_name(JOY_BUTTON_BACK) if pad else _key(1,16,"M")
   elif rule=="Approach the pad":manual_key="LS" if pad else _key(1,9,"C")
   _hint(manual_key,rule,"Manual landing · "+f.pad_step() if f.pad_step()!="" else "Level the ship and slow down directly over the pad.");return
 if not a.enabled[0] or not a.enabled[4] or (a.fuel<1+a.Regions.passage(a.sector,entry.sector).size()*a.JUMP_COST and not f.autopilot.service_port(f,destination)):
  _hint("","Check the drive","Check fuel, thrusters and shift drive in ship systems.");return
 if distant:
  if f.guidance.simple and f.guidance.action(f) in ["Autopilot","Jump"]:
   _hint(_pilot(),f.guidance.action(f),"Follow the plotted corridor. The drive charges when the ship is aligned.")
  else:
   var rule:String=a.blocker("jump")
   var chord:String=ship.prompts.button_name(JOY_BUTTON_LEFT_SHOULDER)+" + "+ship.prompts.button_name(JOY_BUTTON_BACK) if pad else (_key(1,17,"J") if ship.desktop_input else "Shift + M")
   _hint(chord if rule=="" else "","Charge the drive" if rule=="" else rule,"Point at the course diamond and stay aligned while the drive charges.")
 elif f.guidance.simple:
  _hint(_pilot(),"Engage autopilot","Fly to "+port+". Autopilot handles cruise and stops above the pad.")
 else:
  _hint(_chart(),"Open the atlas","Explore the current cluster and choose Fly on autopilot, or fly to the marker.")

func _scanner(dt:float) -> void:
 var kit=ship.kit
 if not ship.outside:
  if ship.walker.seated:_stand_hint();return
  if ship.flight.mode!=ship.flight.Mode.BERTH:
   _hint(_pause_key(),"Land before fieldwork","Use the landing lesson to reach an island or station. Then restart Field scanner.");return
  _visit("dock_lift","Disembark","Use the boarding lift to reach the surface.");return
 if not kit.available():hide();return
 if step==0:_next();return
 if kit.slot!=1:
  step=1;motion=0
  if ship.foot.wheel:_hint("LS / RS","Choose Scanner","Point the stick at Scanner and release the button.")
  elif pad and ship.desktop_input:_hint(ship.prompts.glyph("field_swap"),"Hold to open the tool wheel","Choose Scanner to study a sample without collecting it.")
  elif pad:_hint("Hold "+ship.prompts.glyph("field_swap"),"Open the tool wheel","Choose Scanner to study a sample without collecting it.")
  else:_hint(_key(0,13,"E"),"Equip the scanner","Cycle through your tools until Scanner is selected.")
  return
 if step==1:_next();return
 if step==2:
  if ship.walker.field_aiming or kit.locked!="":_next();return
  _hint(ship.prompts.trigger(true) if pad else _key(0,11,"RMB"),"Hold to focus","Look closely at a plant, creature or survey marker to identify it.");return
 if kit.locked=="":
  motion=0;seen_scan=""
  _hint("RS" if pad else Shore.t(ship,"Mouse","controls"),"Centre a specimen",_nearest_sample());return
 if kit.known(kit.locked):
  if kit.held:motion+=dt
  if motion>.35 or seen_scan==kit.locked:_next();return
 else:seen_scan=kit.locked if kit.held else ""
 _hint(ship.prompts.trigger(false) if pad else _key(0,10,"LMB"),"Hold to scan","Keep the object centred. A complete reading is saved in the library.")


func _nearest_sample() -> String:
 var best:Node3D
 var distance:=INF
 var w=ship.walker
 for marker in get_tree().get_nodes_in_group(ship.kit.Target.GROUP):
  if not marker.is_visible_in_tree() or not ship.is_ancestor_of(marker):continue
  var meters:float=w.global_position.distance_to(marker.global_position)
  if meters>=distance or ship.kit.Catalogue.entry(marker.key).is_empty():continue
  best=marker;distance=meters
 if not best:return "Find a creature or survey marker on an island. Approach within 6 m."
 var offset:Vector3=w.camera.to_local(best.global_position)
 var direction:="Ahead"
 if offset.z>0:direction="Behind"
 elif absf(offset.x)>-offset.z*.25:direction="Right" if offset.x>0 else "Left"
 var tip:="Move within 6 m to identify a sample." if distance>ship.kit.RANGE else "Aim at the sample with a clear view."
 return Shore.t(ship,"%s  ·  %d m   —   %s")%[trip.text(direction),ceili(distance),Shore.t(ship,tip)]
