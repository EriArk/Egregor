# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The coach observes the real ship. It never flies, equips or spends for the pilot.
const Card=preload("res://scripts/conversations/lesson_card.gd")
const Paper=Card.Paper
const Shore=preload("shore_text.gd")
const WORK=preload("res://scripts/field_training.gd").LESSONS
var practice:=preload("res://scripts/field_training.gd").new()
const FLIGHT={
 "walk":["Moving around","user","Turn the camera, walk across the deck and jump.",3],
 "deck":["Finding your way","terminal","Visit the ship computer and take the pilot seat.",2],
 "power":["Cockpit instruments","charge","Read the scope and move a unit of power between systems.",3],
 "flight":["First takeoff","launch","Lift off, change heading, apply thrust and brake.",4],
 "local":["Fly to a landing pad","pad","Island or station? Plot a course in this region and bring the ship in to land.",4],
 "region":["Between regions","chart","Plot a course to a station in another region. Fly the whole route, from first jump to docking.",5],
 "scanner":["Field scanner","scan","Ship docked? Step ashore, take out your scanner and get a reading.",4]}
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
var _opened_start:=""
var _result:=""
var _cue_lesson:=""
var _cue_language:=""
var _line:=""
var _keycap:=""
var _objective:Dictionary={}
var field_guide:=preload("ship_help/coach.gd").new()
var _field:Dictionary={}
var _field_due:=0.
var _field_dirty:=false
var _steps:=0
var helm_seen:=false
var cue:Array=[]
var title:=""
var badge:=""
var tone:=Paper.SOFT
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
 ship.instruments.coach=self
 get_viewport().size_changed.connect(_position)
 # Some screens open between coach ticks. Hide immediately, including
 # on the handoff from a speaker to a service. Never show from a close signal.
 for layer:CanvasItem in [ship.speech,ship.comms,ship.companion.panel,ship.survey,
  ship.computer,ship.fabricator,ship.dock,ship.galley,ship.quick,ship.contact_ring,ship.foot,
  ship.fishing.panel,ship.garden.guide,ship.mine.guide]:
  layer.visibility_changed.connect(_layer_changed.bind(layer))
 ship.menu.visibility_changed.connect(_start_changed)
 ship.instruments.page_changed.connect(_instrument_changed)

func _layer_changed(layer:CanvasItem)->void:
 if layer.is_visible_in_tree():hide()

func _start_changed()->void:
 if not ship.menu.visible:return
 hide()
 if _field_dirty and pilot!="" and pilot==ship.profile:_save()
 if ship.cabin_ready and ship.paused:_opened_start=ship.profile

func _instrument_changed()->void:
 if ship.instruments.page!="":hide()

# Gate presentation, not observation. Transactions, acknowledgements and
# controller movement still belong to their original owners behind a sheet.
func _covered()->bool:
 if not ship.cabin_ready or ship.paused or ship.menu.visible or ship.transit_locked or ship.suspended_for_focus:return true
 if ship.speech.visible or ship.comms.visible or ship.companion.panel.is_visible_in_tree() or ship.survey.visible:return true
 if _compact() or ship.quick.visible or ship.galley.visible or ship.fitting.active or ship.picture_picker.visible:return true
 if ship.instruments.page!="" or ship.contact_ring.visible or ship.foot.visible or ship.crew.seat:return true
 if ship.frontier.active or ship.harbour.active or ship.clan_visit or (ship.flight.market and ship.flight.market.modal):return true
 if ship.market_sheet and ship.market_sheet.visible:return true
 if ship.lantern_visit and ship.lantern_visit.optics.active:return true
 if ship.walker.helm_transfer.active or ship.riding or ship.lift_passage.active or ship.bay.active or ship.editing:return true
 if ship.fishing.phase!=ship.fishing.Phase.AWAY or ship.mine.active or ship.garden.active:return true
 if ship.echoes.started and ship.echoes.gate:return true
 if is_instance_valid(ship.leisure) and not (lesson=="survival" and ship.walker.resting_in_bed):return true
 return ship.eva.phase==ship.eva.Phase.LOCKER

func _intro_allowed()->bool:
 if pilot=="" or _opened_start==pilot or lesson!="" or not done.is_empty():return false
 if trip.progress.decision!="unset" or ship.store.tracked_job!="" or ship.outside:return false
 if ship.walker.seated:
  return not ship.flight.remote_helm and ship.flight.mode==ship.flight.Mode.BERTH
 return trip.safe_deck()

# The book can expand this exact step, including a second route, without
# running an observer again or replaying a fragment. No references to live data.
func lesson_note(id:String)->Dictionary:
 if lesson=="" or id!=("voyage" if voyage else lesson) or _cue_lesson!=lesson:return {}
 if pilot!=ship.profile or cue.is_empty() or cue[4]!=step or trip.story.preview>0. or _cue_language!=Card.L.current():return {}
 return {"title":title,"badge":badge,"key":_keycap,"action":cue[1],"why":cue[2],
  "step":step,"count":_steps,"alternate":cue.back()}

func _switch_pilot() -> void:
 stop()
 pilot=ship.profile;done.clear();record=0.;helm_seen=false
 field_guide.read({});_field={};_field_due=0.;_field_dirty=false
 if _opened_start!=pilot:_opened_start=""
 trip.reset({});trip.story.reset({});trip.payday.reset({})
 ship.finds.reset([])
 if pilot=="":return
 var file:=ConfigFile.new()
 var path:=_file()
 if file.load(path)==OK:
  field_guide.read(file.get_value("training","field_guide",{}))
  var progress=file.get_value("training","voyage",{})
  if progress is Dictionary:trip.reset(progress)
  trip.story.reset(file.get_value("training","return_flight",{}))
  trip.payday.reset(file.get_value("training","payday",{}))
  helm_seen=file.get_value("training","helm",false)==true
  ship.finds.reset(file.get_value("training","finds",[]))
  record=maxf(0.,float(file.get_value("training","trial",0.)))
  for id in LESSONS:
   if file.get_value("lessons",id,false)==true:done.append(id)
 elif not ship.store.pilot:
  intro=true;timer=5.0

func _file() -> String:
 if ship.store.pilot:return ship.store.path()+"-training.cfg"
 return ship.store.directory.path_join(pilot.sha256_text()+"-training.cfg")

func _save() -> bool:
 if pilot=="" or pilot!=ship.profile:return false
 var file:=ConfigFile.new()
 trip.save(file);trip.payday.save(file)
 if not trip.story.record.is_empty():file.set_value("training","return_flight",trip.story.record)
 file.set_value("training","seen",true)
 file.set_value("training","field_guide",field_guide.snapshot())
 file.set_value("training","helm",helm_seen)
 file.set_value("training","finds",ship.finds.known.keys())
 file.set_value("training","trial",record)
 for id in done:file.set_value("lessons",id,true)
 var path:=_file()
 if DirAccess.make_dir_recursive_absolute(ship.store.directory)!=OK or file.save(path+".tmp")!=OK or DirAccess.rename_absolute(path+".tmp",path)!=OK:
  ship.notify(Card.t("Could not save training progress"))
  return false
 _field_dirty=false
 return true

# Only an offered tip can be dismissed. Recall affects the next relevant
# station, not the rest of the profile or the actual emergency controls.
func help_action() -> String:
 if not _field.is_empty() and not _field.danger:return "Hide this tip"
 return "Hint here"

func help_here() -> void:
 if pilot=="" or pilot!=ship.profile or ship.crew.bridge.guest or ship.flight.remote_helm:return
 if not _field.is_empty() and not _field.danger:
  if field_guide.dismiss(_field.id) and not _save():_field_dirty=true
 else:
  field_guide.recall()
 _field={};_field_due=0.
 hide()

func dismiss_intro() -> void:
 if pilot!=ship.profile:_switch_pilot()
 if intro:_save()
 intro=false;_result="";timer=0.0;hide()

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
 _result="";_cue_lesson="";_cue_language="";_line="";_keycap="";_steps=0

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
 hide();step+=1
 if voyage:trip.next();return
 if step<LESSONS[lesson][3]:
  _checkpoint();return
 if lesson not in done:done.append(lesson)
 var finished:=lesson
 stop();_save();timer=6.0;_result=finished
 _result_hint()

func _result_hint()->void:
 var finished:=Card.title(LESSONS[_result][0])
 var complete:=Card.L.t("Training complete","shore")
 var progress:=Card.L.t("%s   ·   %d / %d complete. More lessons in Training.","shore")
 _hint("",complete,progress%[finished,done.size(),LESSONS.size()-1])

func _pause_key() -> String:return Card.pause_key(ship.prompts,pad)
func _accept() -> String:return ship.prompts.menu_key(true) if pad else "Enter"
func _back() -> String:return ship.prompts.menu_key(false) if pad else "Esc"
func _key(group:int,index:int,fallback:String) -> String:
 return ship.desktop_input.caption(group,index) if ship.desktop_input else fallback
func _helm(id:int)->String:
 return Card.button(ship.prompts,ship.desktop_input,3,id)
func _pilot() -> String:return _helm(JOY_BUTTON_B) if pad else _key(1,15,"Enter")
func _stations() -> String:
 var key:String=ship.prompts.glyph("quick_ship")
 if key!="":return key
 return ship.prompts.button_name(JOY_BUTTON_BACK) if pad else _key(0,16,"M")
func _chart() -> String:
 if pad:return _helm(JOY_BUTTON_DPAD_UP)
 return _key(1,26,"3") if ship.desktop_input else "Y + ↑"
func _stand() -> String:
 return "Hold "+_helm(JOY_BUTTON_A) if pad else "Esc"

func _compact() -> bool:
 return ship.computer.visible or ship.fabricator.visible or ship.dock.visible

func _top() -> float:
 if display and display.meter.visible:return 56.
 return 18.

func _encounter_display() -> bool:
 return ship.outside and not _compact() and (ship.echoes.on_crown() or (ship.echoes.started and ship.echoes.gate!=null))

func _position() -> void:
 var screen:=get_viewport_rect().size
 # Keep within the original 408 × 121 safe area. Only the receiver
 # needs a second line of context. Menus own their own entire footer.
 size=Vector2(408,121 if trip.story.preview>0. else 80 if not _objective.is_empty() else 64)
 scale=Vector2.ONE*minf(1.0,screen.x/900.0)
 position=Vector2(18,_top())
 if _encounter_display():
  position=ship.echo_hud.ribbon_origin(position,screen,size*scale)
 if ship.eva.active or ship.fighter.active or ship.rover.driving:
  position.y=maxf(position.y,87.*minf(screen.x/1152.,screen.y/648.))

func _step_count()->int:
 if lesson=="" or voyage or trip.story.preview>0.:return 0
 return LESSONS[lesson][3]

func _hint(key:String,action:String,why:String,station_note:=false,short:="",objective:Dictionary={}) -> void:
 var explain:=action in ["Launch blocked","Check communications","Cargo offline","Check the drive"]
 var goal:bool=not voyage and lesson in GOALS and action==GOALS[lesson][0]
 if key=="WASD" and not pad:key=_walk_keys()
 if action=="Brake to a stop" and pad:key=_helm(JOY_BUTTON_RIGHT_SHOULDER)
 var heading:=Card.title("Pilot training")
 var signal_hint:=trip.story.preview>0.
 if signal_hint:heading=trip.story.text(trip.story.CHAPTER)
 elif voyage:heading=trip.text(trip.TITLES[lesson][0])
 elif lesson!="":heading=Card.title(LESSONS[lesson][0])
 if not voyage and ship.quick.visible and not station_note and lesson not in OPERATIONS and lesson not in GOALS and lesson not in MISSIONS:why="Select a station to move there and use it." if lesson not in ["scanner","fishing","mining"] else "The lift takes you down to the surface."
 if voyage or intro or lesson in ["contract","cargo"]:
  action=trip.text(action);why=trip.text(why)
 if lesson in ["scanner","fishing"] and ship.desktop_input and not signal_hint:
  heading=Shore.t(ship,trip.text(heading))
  action=Shore.t(ship,trip.text(action),"dock" if action=="Disembark" else "shore")
  why=Shore.t(ship,trip.text(why))
  if key in ["Arrows","D-pad"]:key=Shore.t(ship,key)
 if goal:
  action=Card.title(action)
  why=Card.L.t(why.replace("Pause → Field link","Start → Online").replace("Field link","Online"),"insets-paper")
 elif not signal_hint:
  action=Card.field_action(action) if lesson in OPERATIONS or lesson in WORK or lesson in MISSIONS else Card.caption(action)
  why=Card.caption(why)
 var alternate:=trip.alternative() if voyage and not signal_hint and not ship.quick.visible and not _compact() and ship.instruments.page=="" else ""
 var next:=[key,action,why,heading,step,ship.quick.visible,_compact(),ship.instruments.page,pad,_top(),ship.eva.phase,ship.fighter.active,ship.rover.driving,alternate,_encounter_display()]
 var blocked:=_covered() or _redundant(key,action,signal_hint)
 var symbol:="" if ship.prompts.touch and not pad else key
 var language:=Card.L.current()
 var brief:=short if short!="" else why if explain and why!="" else action
 if _result!="":brief=action+" · "+Card.title(LESSONS[_result][0])
 if brief==_line and next==cue and objective==_objective and _cue_lesson==lesson and language==_cue_language and symbol==_keycap and visible and not blocked:return
 cue=next;title=heading;badge=trip.TITLES[lesson][1] if voyage else (LESSONS[lesson][1] if lesson!="" else "assigned")
 _cue_lesson=lesson;_cue_language=language;_steps=_step_count()
 _keycap=symbol;_line=brief;_objective=objective
 tone=Paper.SOFT if lesson!="" else Paper.SUN
 if signal_hint:badge="radio";tone=Paper.BLUE
 elif _result!="":badge=LESSONS[_result][1]
 if blocked:hide();return
 _position();show();queue_redraw()

func _redundant(key:String,action:String,signal_hint:bool)->bool:
 if signal_hint or lesson=="":return false
 if ship.prompts.bubble.is_visible_in_tree() and ship.prompts.bubble.text==action:return true
 # Passive flight phases already have instrument readouts. Keep the
 # actionable takeover, clearance and fault prompts.
 if not ship.walker.seated or key!="":return false
 var f=ship.flight
 return f.mode in [f.Mode.DEPARTING,f.Mode.LANDING] or f.autopilot.active() or f.avionics.transit>0 or f.avionics.charge>0

func _draw() -> void:
 if _covered():return
 if not _field.is_empty():
  Card.ribbon(self,"sos" if _field.danger else "tune",Paper.PEACH if _field.danger else Paper.SOFT,_field.key,_field.hint,pad,0,0)
  return
 if cue.is_empty() or _cue_lesson!=lesson or cue[4]!=step:return
 if trip.story.preview>0.:Card.recording(self,title,cue[1],cue[2])
 elif not _objective.is_empty():Card.objective(self,_objective)
 else:Card.ribbon(self,badge,tone,_keycap,_line,pad,step,_steps)

func pilot_advice() -> bool:
 return not _field.is_empty() or ship.day.in_school() or lesson in FLIGHT

func _process(dt:float) -> void:
 _coach_tick(dt)
 if visible and ship.walker.seated and ship.instruments.visible and ship.instruments.glass_first():
  hide()

func _coach_tick(dt:float) -> void:
 # Keep the lesson and its timers running under a safety instruction.
 # Both use one surface. Neither gets to handle a second input event.
 _lessons(dt)
 if not ship.cabin_ready or ship.paused or ship.transit_locked or ship.suspended_for_focus or pilot=="":return
 if field_guide.tick(ship,dt):
  if not _save():_field_dirty=true
 _field_due-=dt
 if _field_due>0. and _field.is_empty():return
 if _field_due<=0. or _covered() or ship.outside or ship.module_hold!="" or ship.pressing!="":
  _field_due=.1
  var row:=field_guide.hint(ship)
  if _field!=row:
   _field=row
   if row.is_empty():
    hide();elapsed=.11
    return
   _position();queue_redraw()
 if not _field.is_empty() and not visible:show();queue_redraw()

func _lessons(dt:float) -> void:
 if visible and (_covered() or _cue_lesson!=lesson or (not cue.is_empty() and cue[4]!=step)):hide()
 if not ship.cabin_ready or ship.paused or ship.transit_locked or ship.suspended_for_focus:return
 if pilot!=ship.profile:_switch_pilot()
 if not _covered() and (ship.study.hint(self) or ship.weapons.hint(self)):return
 if ship.day.in_school() or (ship.day.pilot and ship.day.suit.coaching()):
  elapsed+=dt
  if elapsed>=.1:
   elapsed=0.
   if _covered() or not ship.day.hint(self):hide()
  return
 trip.payday.refresh(dt)
 if ship.flight.expedition.away():trip.story.silence();hide();return
 if display and display.request_training and pilot!="" and not _covered():
  display.request_training=false;ship._pause(true);ship.menu.open_training();return
 if pilot!="":trip.poll()
 if ship.paused:return
 if intro and (_opened_start==pilot or ship.store.tracked_job!="" or trip.progress.decision!="unset" or ship.outside or not done.is_empty()):
  dismiss_intro()
 if trip.story.tick(dt) and not intro:return
 if not helm_seen and pilot!="" and ship.walker.seated and not ship.flight.remote_helm and not ship.dock.visible and not ship.computer.visible and ship.instruments.page=="":
  helm_seen=true;_save()
 if timer>0.:
  if _covered():hide();return
  if intro:
   if not _intro_allowed():hide();return
   _hint(_pause_key(),Card.t("Training is in Start") if ship.prompts.touch and not pad else Card.L.t("Training","notebook"),"")
  elif _result!="":_result_hint()
  timer=maxf(0,timer-dt)
  if timer==0.:
   if intro:dismiss_intro()
   _result="";hide()
  return
 if lesson=="":return
 # The sled owns the vehicle until handoff. Its travel cannot satisfy
 # either driving lesson. Keep the actual bay actions on screen.
 if lesson in OPERATIONS and ship.bay.active and (ship.bay.actor==ship.fighter or ship.bay.actor==ship.rover):
  operations.last_position=Vector3.ZERO
  hide();return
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
  if ship.quick.selected==id:_hint(_accept(),place if id=="dock_lift" else Card.visit("Open %s",place),why)
  else:_hint("D-pad" if pad else "Arrows",Card.visit("Select %s",place),why)
 elif ship._station()==id:_hint(ship.prompts.action_symbol(),Card.visit("Use %s",place),why)
 else:
  var route:=Card.L.t("Stations","devices")+" → "+Card.caption(place)
  _hint(_stations(),"Open Stations",Card.visit("Choose %s to go there directly. You can also walk up to it.",place),true,route)

func _walk_keys()->String:
 return "LS" if pad else "  ".join([_key(0,0,"W"),_key(0,2,"A"),_key(0,1,"S"),_key(0,3,"D")])

func _move(w) -> void:
 match step:
  0:
   if absf(w.yaw-reference.x)+absf(w.pitch-reference.y)>.34:_next();return
   _hint("RS" if pad else "Mouse","Look around","Turn towards an open stretch of deck. Forward follows the camera.")
  1:
   if w.is_moving:motion+=Vector2(w.position.x-reference.x,w.position.z-reference.z).length()
   reference=w.position
   if motion>=1.2:_next();return
   _hint(_walk_keys(),"Move around","Walk a few steps. Turn the camera as you move to steer.")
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
  _hint(_helm(JOY_BUTTON_RIGHT_STICK) if pad else _key(1,21,"V"),"Open the scope","The locator shows nearby contacts relative to your ship.");return
 if page!="Power":
  if page!="":_close_panel()
  else:_hint(_helm(JOY_BUTTON_DPAD_DOWN) if pad else (_key(1,27,"4") if ship.desktop_input else "Y + ↓"),"Open Power","Read the split between shields, engines and equipment.")
  if step==2:step=1
  return
 if step==1:_next();return
 if a.pips!=allocation and not a.auto_power():_next();return
 if ship.instruments.cursor>=3:_hint("↑","Select a system","Choose one of the three energy rows.");return
 _hint("←  →","Shift one power unit","Power is shared. Raising one system draws from another. Your choice stays in effect.")

func _launch() -> bool:
 var f=ship.flight
 if f.mode==f.Mode.BERTH:
  var blocker:String=f.launch_blocker()
  if not blocker.is_empty():_hint("","Launch blocked",Card.caption(blocker)+".")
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
   if pad:steering="RS" if f.guidance.simple else _helm(JOY_BUTTON_LEFT_SHOULDER)+" + RS"
   _hint(steering,"Turn a little","Steer left or right towards open space. Keep the nose above the horizon.")
  2:
   if f.throttle>0.02 and f.velocity.dot(-f.attitude.z)>1.0:_next();return
   _hint(ship.prompts.trigger(true) if pad else (_key(1,12,"Space") if ship.desktop_input else "]"),"Apply gentle thrust","Use a short burst. The ship will keep moving when you release thrust.")
  3:
   if Input.is_action_pressed("pilot_brake") or (not ship.desktop_input and Input.is_physical_key_pressed(KEY_TAB)):motion+=dt
   if motion>0 and f.velocity.length()<1.0 and absf(f.throttle)<.01:_next();return
   _hint(_helm(JOY_BUTTON_RIGHT_SHOULDER) if pad else _key(1,13,"Tab"),"Hold to brake","Slow below 1 m/s before you open the atlas. Braking also cuts thrust.")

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
 hide()
 if _valid(id):destination=id
 else:destination=-1
 step=1 if destination>=0 else 0

func _plot(required:=-1) -> void:
 var hud=ship.instruments
 var a=ship.flight.avionics
 var remote:=lesson=="region"
 var goal:=Card.t("a station in another region" if remote else "a different station or island here")
 if required>=0:
  var target:Dictionary=a.CATALOG[required]
  goal=Card.t("%s in %s")%[target.name,a.SECTORS[target.sector]]
  remote=target.sector!=a.sector
 if hud.page=="":
  _hint(_chart(),"Open the atlas",Card.t("Plot a course to %s.")%goal);return
 var wrong_region:bool=hud.chart.region!=a.CATALOG[required].sector if required>=0 else ((remote and hud.chart.region==origin) or (not remote and hud.chart.region!=a.sector))
 if hud.page=="Chart":
  if wrong_region and required>=0:
   _hint("←  →","Choose a region",Card.t("Look for %s.")%goal)
  elif wrong_region:
   _hint("←  →","Choose a region","Choose a different cluster for a jump." if remote else "Select the current cluster for a local trip.")
  else:_option("Explore cluster","Open the detailed map to pick a landing site.")
  return
 if hud.page!="Local":_close_panel();return
 if hud.chart.editing:
  _hint(_back(),"Return to contacts","A custom point has no pad. Choose a station or island instead.");return
 if wrong_region:
  _hint(_back(),"Return to regions",Card.t("Look for %s.")%goal);return
 if (hud.chart.focus!=required if required>=0 else not _valid(hud.chart.focus)):
  _hint("←  →","Choose a landing site",Card.t("Cycle through contacts. Pick %s.")%goal);return
 _option("Plot route" if hud.chart.region!=a.sector else "Set course",Card.t("Target %s. The canopy marker will guide you.")%a.CATALOG[hud.chart.focus].name)

func _option(label:String,why:String) -> void:
 var hud=ship.instruments
 var index:int=hud.chart.controls().find(label)
 if index<0:_hint(_back(),"Back to the atlas","Select a landing site to continue.")
 elif hud.cursor!=index:_hint("↑  ↓",Card.caption("Select %s")%Card.caption(label),why)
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
  _hint("",Card.caption(f.autopilot.phase)+" · "+port,"Autopilot will stop above the pad. Steering or braking returns control to you.");return
 if a.deployed:
  _hint(_helm(JOY_BUTTON_Y) if pad else _key(1,23,"T"),"Stow equipment","Retract hardpoints to enable the drive.");return
 if not distant and f.guiding_to_pad():
  var rule:String=f.clearance()
  if rule=="Request docking clearance":
   var issue:String=a.blocker("hail")
   if issue!="":_hint("","Check communications",issue);return
   _hint(_pilot(),"Request a landing pad",Card.t("Within 850 m, ask %s for clearance before landing.")%port);return
  if rule=="":
   if required<0:step=LESSONS[lesson][3]-1
   _hint(_pilot(),Card.t("Land at %s")%port,"Pad authorised. Confirm the final descent." if entry.kind=="station" else "Islands have open pads. Confirm descent without requesting clearance.");return
  if f.in_approach(entry.site) and not f.assisted:
   var manual_key:=""
   if rule=="Slow below 2.5 m/s":manual_key=_helm(JOY_BUTTON_RIGHT_SHOULDER) if pad else _key(1,13,"Tab")
   elif rule=="Disengage cruise":manual_key=_helm(JOY_BUTTON_BACK) if pad else _key(1,16,"M")
   elif rule=="Approach the pad":manual_key="LS" if pad else _key(1,9,"C")
   _hint(manual_key,rule,Card.t("Manual landing · %s")%Card.caption(f.pad_step()) if f.pad_step()!="" else "Level the ship and slow down directly over the pad.");return
 if not a.enabled[0] or not a.enabled[4] or (a.fuel<1+a.Regions.passage(a.sector,entry.sector).size()*a.JUMP_COST and not f.autopilot.service_port(f,destination)):
  _hint("","Check the drive","Check fuel, thrusters and shift drive in ship systems.");return
 if distant:
  if f.guidance.simple and f.guidance.action(f) in ["Autopilot","Jump"]:
   _hint(_pilot(),Card.L.t(f.guidance.action(f),"helm"),"Follow the plotted corridor. The drive charges when the ship is aligned.")
  else:
   var rule:String=a.blocker("jump")
   var chord:String=_helm(JOY_BUTTON_LEFT_SHOULDER)+" + "+_helm(JOY_BUTTON_BACK) if pad else (_key(1,17,"J") if ship.desktop_input else "Shift + M")
   _hint(chord if rule=="" else "","Charge the drive" if rule=="" else rule,"Point at the course diamond and stay aligned while the drive charges.")
 elif f.guidance.simple:
  _hint(_pilot(),"Engage autopilot",Card.t("Fly to %s. Autopilot handles cruise and stops above the pad.")%port)
 else:
  _hint(_chart(),"Open the atlas","Explore the current cluster and choose Fly on autopilot, or fly to the marker.")

func _scanner(dt:float) -> void:
 var kit=ship.kit
 if not ship.outside:
  if ship.walker.seated:_stand_hint();return
  if ship.flight.mode!=ship.flight.Mode.BERTH:
   _hint(_pause_key(),"Land before fieldwork","Land on an island or station, then restart Field scanner. Try the landing lesson if you need it.");return
  _visit("dock_lift","Disembark","Use the boarding lift to reach the surface.");return
 if not kit.available():hide();return
 if step==0:_next();return
 if kit.slot!=1:
  step=1;motion=0
  if ship.foot.wheel:_hint("LS / RS","Choose Scanner","Point the stick at Scanner and release the button.")
  elif pad and ship.desktop_input:_hint(ship.prompts.glyph("field_swap"),"Hold to open the tool wheel","Use the scanner to study a specimen without taking it with you.")
  elif pad:_hint("Hold "+ship.prompts.glyph("field_swap"),"Open the tool wheel","Use the scanner to study a specimen without taking it with you.")
  else:_hint(_key(0,13,"E"),"Equip the scanner","Cycle through your tools until Scanner is selected.")
  return
 if step==1:_next();return
 if step==2:
  if ship.walker.field_aiming or kit.locked!="":_next();return
  _hint(ship.prompts.trigger(true) if pad else _key(0,11,"RMB"),"Hold to focus","Focus on a plant, creature or survey marker to identify it.");return
 if kit.locked=="":
  motion=0;seen_scan=""
  _hint("RS" if pad else Shore.t(ship,"Mouse","controls"),"Centre a specimen",_nearest_sample());return
 if kit.known(kit.locked):
  if kit.held:motion+=dt
  if motion>.35 or seen_scan==kit.locked:_next();return
 else:seen_scan=kit.locked if kit.held else ""
 _hint(ship.prompts.trigger(false) if pad else _key(0,10,"LMB"),"Hold to scan","Keep it centred. The full reading goes into your library.")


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
 var tip:="Move within 6 m to identify a sample." if distance>ship.kit.RANGE else "Aim at the specimen with nothing in the way."
 return Shore.t(ship,"%s  ·  %d m   —   %s")%[trip.text(direction),ceili(distance),Shore.t(ship,tip)]
