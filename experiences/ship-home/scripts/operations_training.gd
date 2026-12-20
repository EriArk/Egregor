# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shipboard and away-team practice. Only the actual controllers finish a sortie.
const LESSONS={
 "engineering":["Ship systems","modules","Inspect power, find the breakers and leave them as they are.",4],
 "repair":["Field repairs","tune","Patch a damaged module or test the tool on a healthy ship.",3],
 "spacewalk":["Spacewalk","user","Suit up, fly clear of the hatch and return safely.",4],
 "buggy":["Surface buggy","island","Deploy on an island, drive out and recover the buggy.",4],
 "fighter":["Kite flight","launch","Launch the scout, fly a short leg and return to the cradle.",4],
 "wand":["Wand practice","wand","Equip the wand, change its shape and release a charged spell.",4],
 "survival":["Suit & recovery","life","Try the jets, land and rest in your bunk.",4]}

var coach
var ship
var initial_form:=0
var travelled:=false
var rested:=false
var last_position:=Vector3.ZERO

func setup(owner) -> void:
 coach=owner;ship=owner.ship
 ship.eva.repaired.connect(_repaired)
 ship.eva.boarded.connect(_returned.bind("spacewalk"))
 ship.rover.stowed.connect(_returned.bind("buggy"))
 ship.fighter.recovered.connect(_returned.bind("fighter"))
 ship.echoes.channeled.connect(_channeled)

func begin() -> void:
 initial_form=ship.kit.form
 travelled=false;rested=false
 last_position=ship.fighter.position if ship.fighter.active else Vector3.ZERO

func _complete(id:String) -> void:
 if coach.lesson!=id or coach.pilot=="" or coach.pilot!=ship.profile:return
 coach.step=LESSONS[id][3]-1;coach._next()

func _returned(id:String) -> void:
 if travelled:_complete(id)

func _repaired(_id:String,_test:bool) -> void:
 _complete("repair")

func _channeled(form:int,charge:int) -> void:
 if form!=initial_form and charge>=50:_complete("wand")

func _hint(step:int,key:String,title:String,why:String) -> void:
 coach.step=step;coach._hint(key,title,why)

func _glyph(action:String) -> String:return ship.prompts.glyph(action)
func _interact() -> String:return ship.prompts.action_symbol()
func _back(title:="Return to the deck",why:="Close this panel to continue.") -> void:
 coach._hint(coach._back(),title,why)

func update(dt:float) -> void:
 var lesson:String=coach.lesson
 var w=ship.walker
 if ship.editing or ship.fitting.active or ship.galley.visible or ship.riding or ship.survey.visible or ship.garden.active or ship.mine.active or ship.fishing.phase!=ship.fishing.Phase.AWAY or ship.fabricator.visible:
  coach.hide();return
 if ship.eva.active:
  _eva();return
 if ship.fighter.active:
  _kite();return
 if ship.rover.driving:
  _drive();return
 if is_instance_valid(ship.leisure) and not (lesson=="survival" and w.resting_in_bed):
  coach._hint(_interact(),"Stand up","Leave the seat to continue.");return
 if ship.dock.visible:
  _back("Return to the helm","Close port services to continue.");return
 if ship.computer.visible and lesson not in ["engineering","repair","fighter","buggy"]:
  _back();return
 match lesson:
  "engineering","repair":_engineering()
  "spacewalk":_airlock()
  "fighter","buggy":_hangar()
  "wand":_magic()
  "survival":_suit(dt)

func _aboard() -> bool:
 if not coach.practice._inside():return false
 if ship.walker.seated:
  coach._stand_hint();return false
 return true

func _engineering() -> void:
 if not _aboard():return
 var pc=ship.computer
 var panel=pc.engineering
 var p=ship.flight.avionics.plant
 var repair:bool=coach.lesson=="repair"
 if pc.visible and not panel.visible:_back();return
 if not repair and coach.step==3 and not pc.visible:
  _complete("engineering");return
 var unit:String=p.weakest() if repair else ""
 if p.health.get(unit,100.)>=p.FIELD_LIMIT:unit=p.BUS
 var name:String=p.TITLES[p.PARTS.find(unit)]
 if pc.visible:
  if panel.compact() and (not repair or panel.station!=unit):
   _back("Return to the deck","Visit "+(name if repair else "Power distribution")+" on the lower deck.");return
  if panel.armed:
   _back("Cancel shutdown","Keep the circuit online during practice.");return
  if not repair:
   if panel.selected>=3:
    _hint(3,coach._back(),"Leave circuits online","Each breaker shows its draw in MW. Back leaves everything powered as before.")
   elif panel.selected==0:
    _hint(1,"↓","Select Engines","Read the drive gauges on the left. Each lit square assigns one unit of power.")
   else:
    _hint(2,"↓","Find the breakers","Move down past Emitters. Highlight a circuit to inspect its draw.")
   return
  if panel.can_patch() or panel.calibration_available():
   var test:bool=panel.calibration_available()
   _hint(1,coach._accept() if panel.compact() else _glyph("next_item"),"Test the tool" if test else "Equip the repair tool","No module needs a patch. A test leaves integrity unchanged." if test else "An internal patch restores 75%. Finish outside or at a port.")
  elif panel.locked()!="":_back("Service unavailable",panel.locked())
  else:_back("Find the "+name,"Close Engineering and follow the directions to the faulty unit.")
  return
 coach.step=0
 if not ship.quick.visible and ship._station()==unit:
  _hint(0,_interact(),"Inspect "+name,"Read the panel at the module itself.");return
 if unit!=p.BUS and not ship.quick.visible and absf(ship.walker.position.y-ship.Art.LOWER_Y)<1.:
  coach.practice._walk_to(ship.studio.machines.panels[unit].global_position,unit,name,0);return
 coach._visit("switchboard","Engineering","Use the lower deck to reach the "+name+"." if repair else "Inspect the ship's power distribution.")

func _airlock() -> void:
 if not coach.practice._inside():return
 var f=ship.flight
 var a=f.avionics
 coach.step=0
 if ship.walker.seated:
  if f.remote_helm:coach._hint(coach._pilot(),"Request the helm","Take local control before leaving the ship.");return
  if ship.instruments.page!="":coach._close_panel();return
  if coach._launch():return
  if a.transit>0 or a.charge>0:coach._hint("","Wait for arrival","The hatch is locked during jumps.");return
  if not ship.eva.in_space():
   coach._hint(ship.prompts.trigger(true) if coach.pad else (coach._key(1,12,"Space") if ship.desktop_input else "]"),"Clear the landing pad","Move clear of the surface before using the airlock.");return
  if f.autopilot.active() or a.cruise or f.velocity.length()>1. or absf(f.throttle)>.01:
   coach._hint(ship.prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER) if coach.pad else coach._key(1,13,"Tab"),"Brake to a stop","Stop the ship and disengage automatic flight to unlock the hatch.");return
  coach._stand_hint();return
 if not ship.eva.in_space() or ship.eva.blocker()!="":
  coach._visit("pilot","Cockpit","Lift off and bring the ship to a stop clear of the surface.");return
 coach._visit("dock_lift","Spacewalk","Pick a sealed suit in the airlock.")

func _eva() -> void:
 var e=ship.eva
 match e.phase:
  e.Phase.WORK:
   if coach.lesson!="repair":_back("Stow the tool");return
   var verb:="Calibrate" if e.calibrating else "Repair"
   _hint(2,"Hold "+_glyph("field_use"),"%s  ·  %d%%"%[verb,roundi(e.progress*100)],"Hold for two seconds. Releasing early stops the beam and resets progress.")
  e.Phase.LOCKER:
   if coach.lesson!="spacewalk":_back("Close the locker");return
   travelled=false
   _hint(1,_interact(),"Seal and exit","Choose either suit with ← →. The airlock checks your helmet before opening.")
  e.Phase.SPACE:
   var distance:float=e.at.distance_to(e.HATCH)
   if coach.lesson=="spacewalk" and distance>=4.:travelled=true
   if coach.lesson=="spacewalk" and not travelled:
    _hint(2,"LS" if coach.pad else _movement(),"Fly clear  ·  %.1f / 4 m"%distance,"Move sideways from the hatch. Release the stick or keys to brake.")
   else:
    if coach.lesson=="spacewalk" and travelled:coach.step=3
    coach._hint(coach._stations(),"Reel back aboard","The tether follows your path around obstacles to the hatch.")
  e.Phase.REEL:coach._hint("","Returning to the hatch","Wait for the tether to bring you inside.")

func _movement() -> String:
 if not ship.desktop_input:return "WASD"
 return " ".join([coach._key(0,0,"W"),coach._key(0,2,"A"),coach._key(0,1,"S"),coach._key(0,3,"D")])

func _island() -> bool:
 var f=ship.flight
 var a=f.avionics
 if f.mode==f.Mode.BERTH and f.Regions.BERTH_CONTACT[ship.visit_berth()] in f.Regions.ISLANDS:return true
 var target:=-1
 for contact in f.Regions.BERTH_CONTACT:
  if contact not in f.Regions.ISLANDS:continue
  if contact==a.target:
   target=contact;break
  if target<0:target=contact
  if a.CATALOG[contact].sector==a.sector and a.CATALOG[target].sector!=a.sector:target=contact
 coach.step=0
 if target>=0:coach.practice._travel(target)
 else:coach._hint("","Find an island","There is no suitable surface in this chart.")
 return false

func _hangar() -> void:
 var buggy:bool=coach.lesson=="buggy"
 var id:="buggy-bay" if buggy else "fighter-bay"
 var name:="Surface buggy" if buggy else "Kite"
 var pc=ship.computer
 var cart=ship.rover
 if buggy:
  if cart.touring():
   if ship._station()=="field_buggy":_hint(1,_interact(),"Get back in","Recover the buggy from the driver seat.")
   else:coach.practice._walk_to(cart.global_position,"field_buggy","buggy",1)
   return
  if cart.surveying() or not cart.berthed():
   coach._hint(coach._pause_key(),"Survey in progress","Finish the survey before practising a free drive.");return
  if not _island():return
 if not _aboard():return
 travelled=false;last_position=Vector3.ZERO
 if not pc.visible:
  if ship._station()==id:_hint(1,_interact(),"Open the bay","Use the local console for "+name+".")
  else:
   coach.step=0
   coach._visit("computer","Ship computer","Select Systems → Deck equipment to visit the bay.")
  return
 if pc.engineering.visible and pc.engineering.station==id:
  var issue:String=pc.engineering.local.buggy_block(ship) if buggy else ship.fighter.blocker()
  if issue!="":_back("Awaiting clearance",issue);return
  if pc.engineering.local.selected!=0:_hint(1,"↑","Select launch","Choose the launch control.");return
  _hint(1,coach._accept(),"Deploy buggy" if buggy else "Launch Kite","Drive out and recover to board." if buggy else "Keep an eye on the cell and range.")
  return
 if not pc.engineering.visible and pc.page==0 and not pc.items.is_empty():
  var ready:bool=pc.items[pc.index].id=="deck-equipment"
  _hint(1,coach._accept() if ready else "↓  →","Deck equipment","Choose Deck equipment under Systems to find "+name+".");return
 if pc.engineering.visible or pc.page!=pc.DECK or pc.items.is_empty():
  _back("Return to Systems","Choose Deck equipment to find the hangar.");return
 var row:Dictionary=pc.items[pc.index]
 var local:bool=ship._station()==id
 var desired:String=id
 if local:desired="dispatch" if buggy else "fighter"
 if row.get("field_op","")!=desired:
  _hint(1,"←  →","Choose "+name,"Select the vehicle to visit its bay.");return
 if pc.action.disabled:
  _back("Awaiting clearance",ship.fighter.blocker() if not buggy else "Land on an island with a clear exit lane.");return
 _hint(1,coach._accept(),pc.action.text,"Take a short drive near the ship." if buggy else "Fly the scout locally. Keep an eye on its cell and range.")

func _drive() -> void:
 var cart=ship.rover
 if not cart.touring():
  coach.hide();return
 var d:float=cart.distance(cart.garage())
 if coach.lesson=="buggy" and d>=2.:travelled=true
 if coach.lesson=="buggy" and not travelled:
  _hint(2,_glyph("field_use"),"Drive out  ·  %.1f / 2 m"%d,"Steer with "+("LS" if coach.pad else coach._key(0,2,"A")+" / "+coach._key(0,3,"D"))+". Use "+_glyph("field_aim")+" to reverse if the path is blocked.");return
 if coach.lesson=="buggy":coach.step=3
 if d<=5.:
  coach._hint(_interact(),"Stow the buggy","Near the pad this action brings you back aboard.")
 else:
  coach._hint(_glyph("field_swap"),"Recover to the bay","Away from the pad, use recovery to bring both you and the buggy home.")

func _kite() -> void:
 var kite=ship.fighter
 if kite.returning:
  coach._hint("","Recovering Kite","Wait for the scout to reach its cradle.");return
 if coach.lesson=="fighter" and not travelled:
  if last_position==Vector3.ZERO:last_position=kite.position
  var d:float=kite.position.distance_to(last_position)
  var thrust:String=ship.prompts.trigger(true) if coach.pad else (coach._key(1,12,"Space") if ship.desktop_input else "]")
  if d>=5. and (Input.get_action_strength("pilot_thrust")>.05 or absf(Input.get_axis("throttle_down","throttle_up"))>.05):travelled=true
  else:
   _hint(2,thrust,"Fly out  ·  %d / 5 m"%int(d),"Apply a little thrust. Keep the scout in sight of the carrier.");return
 if coach.lesson=="fighter":coach.step=3
 coach._hint(ship.prompts.glyph("kite_recall"),"Recall Kite","Ease off the thrust. Recall flies the scout back to its cradle.")

func _magic() -> void:
 if not _island():return
 var kit=ship.kit
 if not ship.outside:
  coach.step=0
  if ship.walker.seated:coach._stand_hint()
  else:coach._visit("dock_lift","Disembark","Practise outside on an island.")
  return
 if not kit.available():coach.hide();return
 if kit.slot!=kit.WAND:
  if ship.foot.wheel:_hint(1,"LS / RS","Choose Wand","Point at Wand and release the button.")
  elif coach.pad:_hint(1,"Hold "+ship.prompts.glyph("field_swap"),"Open the tool wheel","Select Wand to practise away from other travellers.")
  else:_hint(1,coach._key(0,13,"E"),"Equip the wand","Cycle through the tool belt until Wand is selected.")
  return
 if kit.form==initial_form:
  _hint(2,"←  →" if coach.pad else coach._key(0,20,"R"),"Change spell shape","Try a different shape. Flow travels, Link binds briefly and AoE covers the ground.");return
 if ship.walker.vitals.mana<8.:
  _hint(3,"","Recover mana","Pause to regenerate mana before casting.");return
 var charge:int=roundi(kit.windup*100./kit.Spell.MAX_HOLD)
 var action:=_glyph("field_use")
 var form:String=kit.Spell.FORMS[kit.form]
 if kit.charging and charge>=50:
  _hint(3,"Release "+action,"Cast "+form,"Aim at clear ground, then release. A successful cast spends mana.")
 else:
  _hint(3,"Hold "+action,"Charge "+form+"  ·  %d%%"%charge,"Aim at open ground. Keep holding until the charge reaches 50%.")

func _suit(dt:float) -> void:
 var w=ship.walker
 if not _aboard():return
 if ship.quick.visible:_back("Close Stations","Practise on foot inside the cabin.");return
 var jet:String=coach._key(0,8,"J")
 if coach.pad:jet=ship.prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER)+" + "+ship.prompts.button_name(ship.desktop_input.physical(2,JOY_BUTTON_A) if ship.desktop_input else JOY_BUTTON_A)
 if coach.step==0:
  if w.motor.gait!="jetpack" or w.is_on_floor():
   _hint(0,"Hold "+jet,"Try the jets","Lift off the deck with a short burst. The jets work even at zero energy.");return
  coach.step=1
 if coach.step==1:
  if w.motor.gait=="jetpack":
   _hint(1,"Release "+jet,"Cut thrust","Let go of the jets to land on the deck.");return
  if not w.is_on_floor():
   _hint(1,"","Land on deck","Steer clear of the furniture as you descend.");return
  coach.step=2
 if w.resting_in_bed:
  coach.motion+=dt
  if coach.motion>=.8:rested=true
  _hint(3,_interact() if rested else "…","Get up" if rested else "Rest in the bunk","The bunk restores health and mana. Shield pulse spends mana to refill shields.");return
 if rested:_complete("survival");return
 coach.motion=0.
 if ship._station()=="rest" and ship._rest_place().get_meta("rest")=="bed":
  _hint(2,_interact(),"Lie down","Rest here to recover health and mana.");return
 if ship.walker.position.y<ship.Art.LOWER_Y*.5:
  _hint(2,coach._stations(),"Return upstairs","Visit an upper-deck station or use the lift to reach the bunk.");return
 for bed in ship.get_tree().get_nodes_in_group("ship_rest"):
  if ship.cabin.is_ancestor_of(bed) and bed.get_meta("rest")=="bed":
   coach.practice._walk_to(bed.to_global(bed.get_meta("approach")),"bunk","bunk",2);return
