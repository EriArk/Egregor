# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Catch=preload("res://scripts/shore_catch.gd")
const NOTES={"glassfin":"A short cast reaches the glassfin shoal in the reed shallows.","loach":"Copper loaches take the bait beyond the reed shelf. Cast farther from the pier."}
# The offer, journal and hand-in read the same evidence. No copied specimens.
const FISH="fish/neri"
const HARE="hare/neri"
const JOBS=[FISH,HARE]
var choice:=FISH
var other:Button
var back:Button
var home
var talk:=preload("payday_talk.gd").new()
var camera:=Camera3D.new()
var heading:=Label.new()
var body:=Label.new()
var primary:Button
var done:=false
var slide:=-1
var lens:=ColorRect.new()

func configure(ship,layer:CanvasLayer) -> void:
 home=ship;layer.add_child(self)
 layer.add_child(lens);lens.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
 lens.offset_left=-130;lens.offset_right=130;lens.offset_top=30;lens.offset_bottom=290;lens.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var optic:=ShaderMaterial.new();optic.shader=preload("res://shaders/reference_slide.gdshader");lens.material=optic;lens.hide()
 home.add_child(camera);home.Exterior.configure_camera(camera,false);camera.fov=49
 set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 offset_left=-350;offset_right=350;offset_top=-236;offset_bottom=-28
 add_theme_stylebox_override("panel",home.computer.style(home.computer.PANEL,home.computer.LINE))
 var box:=VBoxContainer.new();box.add_theme_constant_override("separation",8);add_child(box)
 heading.text="Dr. Neri   ·   Field biology";home.computer.typeface(heading,27,home.computer.TEXT);box.add_child(heading);Deck.heading(heading,"life",Deck.AQUA,26)
 body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;home.computer.typeface(body,22,home.computer.TEXT)
 body.size_flags_vertical=Control.SIZE_EXPAND_FILL;box.add_child(body)
 var actions:=HBoxContainer.new();box.add_child(actions)
 primary=home.computer.button("",activate)
 other=home.computer.button("Other request",switch_request)
 back=home.computer.button("Back",close)
 for button:Button in [primary,other,back]:
  actions.add_child(button);home.prompts.button_hint(button,"interact" if button==primary else "next_item" if button==other else "cancel_ship");button.custom_minimum_size=Vector2(130,44);button.focus_mode=Control.FOCUS_NONE
 primary.size_flags_horizontal=Control.SIZE_EXPAND_FILL;primary.add_theme_font_size_override("font_size",21)
 hide()

func candidate() -> Dictionary:
 for fish in home._owned_fish():
  if fish.site==1 and not home.store.observations.has(fish.species):return fish
 return {}

func complete(key:String)->bool:
 return home.store.hare_note=="filed" if key==HARE else home.store.observations.size()==NOTES.size()

func accepted(key:String)->bool:
 return not complete(key) and (home.store.hare_started if key==HARE else home.store.survey_started)

func ready(key:String)->bool:
 return home.store.hare_note=="seen" if key==HARE else not candidate().is_empty()

func request(key:String)->Dictionary:
 var fish:=key==FISH
 var finished:=complete(key)
 var active:=accepted(key)
 var submit:bool=finished or ready(key)
 var lab:int=home.flight.Regions.BERTH_CONTACT[home.flight.lab.SITE]
 var shore:int=home.flight.Regions.BERTH_CONTACT[home.hare.SITE] if not fish else home.flight.Regions.BERTH_CONTACT[1]
 var steps:=[]
 var tip:String
 if fish:
  var caught:Dictionary={}
  for item in home._owned_fish():
   if item.site==1:caught[item.species]=true
  var species:=NOTES.keys()
  if candidate().get("species","")==species[1]:species.reverse()
  for sku in species:
   var logged:bool=home.store.observations.has(sku)
   var name_text:String=Catch.SPECIES[sku][0]
   steps.append(["Keep "+name_text,logged or caught.has(sku)])
   steps.append(["Show "+name_text+" to Dr. Neri",logged])
  tip="Show your catch to Dr. Neri by the aquarium" if submit else "Fish at the reed pier on Echo Orchard"
  if not submit and home.store.observations.size()==1:tip=NOTES["loach" if home.store.observations.has("glassfin") else "glassfin"]
 else:
  steps=[["Scan a reedhare on Echo Orchard",submit],["Give the sighting to Dr. Neri",finished]]
  tip="File your sighting with Dr. Neri by the aquarium" if submit else "Follow paired tracks on Echo Orchard and scan a reedhare"
 var offer:="Keep a glassfin and a copper loach from Echo Orchard. Show me each catch for an aquarium plate. The fish stay with you." if fish else "Scan a wild reedhare on Echo Orchard and bring me the reading. Follow paired tracks in the reeds. No capture needed."
 return {"key":key,"name":"Echo Orchard survey" if fish else "Reedhare sighting","symbol":"fish" if fish else "scan",
  "art":"orchard_fish" if fish else "reedhare","active":active,"finished":finished,"steps":steps,"goal":lab if submit else shore,
  "tip":tip,"offer":offer,"result":"Aquarium plates unlocked" if fish else "Sighting filed at Lantern Biostation"}

func set_accepted(key:String,value:bool)->String:
 if key not in JOBS or complete(key) or accepted(key)==value:return "This assignment has changed."
 if value and (home.crew.bridge.guest or home.flight.remote_helm):return "Return to your ship before taking a mission."
 if value and key not in home.store.deferred_research and home.passage_site()!=home.flight.Regions.BERTH_CONTACT[home.flight.lab.SITE]:return "Visit Lantern Biostation."
 var store=home.store
 var tracked:String=store.tracked_job
 var deferred:Array=store.deferred_research.duplicate()
 store.deferred_research.erase(key)
 if not value:store.deferred_research.append(key)
 if key==FISH:store.survey_started=value
 else:store.hare_started=value
 if not value and tracked==key:store.tracked_job=""
 if store.save(home.rows):return ""
 if key==FISH:store.survey_started=not value
 else:store.hare_started=not value
 store.tracked_job=tracked;store.deferred_research=deferred
 return "Could not save. Your assignment is unchanged."

func switch_request():
 if talk.page!="":talk.secondary();return
 if done or slide>=0 or not other.visible:return
 choice=HARE if choice==FISH else FISH
 refresh_specimen()

func t(value:String)->String:
 return home.training.trip.payday.t(value)

func open() -> void:
 back.text=t("Back");other.text=t("Other request")
 heading.text=t("Dr. Neri   ·   Field biology")
 choice=FISH
 if complete(FISH) or (not complete(HARE) and (ready(HARE) or accepted(HARE)) and not ready(FISH)):choice=HARE
 done=false;home.walker.walking=false;home.walker.velocity=Vector3.ZERO
 var speaker:Vector3=home.flight.lab.keeper.global_position
 camera.global_position=speaker+Vector3(-1.48,1.52,-1.75)
 camera.look_at(speaker+Vector3(0,0.92,0));camera.make_current()
 home.walker.hide();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;show()
 refresh_specimen()

func refresh_specimen() -> void:
 if not visible or done or slide>=0 or talk.page!="":return
 other.visible=not complete(HARE) and not complete(FISH)
 if complete(choice):
  done=true;heading.text=t("Dr. Neri   ·   Field biology")
  body.text=t("Thank you for both fish records and the reedhare sighting. You can review them in the library.")
  primary.text=t("Finish conversation");return
 var job:=request(choice)
 heading.text=home.beacons.text("Dr. Neri")+"   ·   "+t(job.name)
 if not job.active:
  var logbook=home.training.trip.payday
  var field:Dictionary=logbook.facts.get("study",{})
  if logbook.owner_here() and not field.is_empty():
   var thanks:=t("I filed your reading, %s. The label says “%s”.")%[field.call,t(field.id.capitalize())]
   body.text=thanks+" "+t("Bring me a glassfin and a copper loach from Echo Orchard. I only need a look." if choice==FISH else "Follow the tracks in the reeds on Echo Orchard. Scan a reedhare and bring me the reading.")
  else:body.text=t(job.offer)
  primary.text=t("Accept");return
 if choice==HARE and ready(HARE):
  body.text=t("You saw a reedhare in Lantern Reach? I can file your sighting with the station.")
  primary.text=t("Submit field note");return
 if choice==FISH:
  var fish:=candidate()
  if not fish.is_empty():
   body.text=t("A %s from Echo Orchard! May I record this specimen? It stays aboard your ship.")%(t("%s · %d cm")%[t(Catch.SPECIES[fish.species][0]),Catch.length_cm(fish)])
   primary.text=t("Record observation");return
 body.text=home.beacons.text(job.tip).trim_suffix(".")+"." if not home.desktop_input or preload("game_language.gd").current()=="en" else home.beacons.text(job.tip)
 primary.text=t("Open journal")

func inspect() -> void:
 back.text=t("Back")
 var scope:Vector3=home.flight.lab.to_global(home.flight.lab.SCOPE)
 home.walker.walking=false;home.walker.velocity=Vector3.ZERO
 camera.global_position=scope+Vector3(-0.73,0.94,-1.10)*home.flight.lab.SCOPE_SCALE;camera.look_at(scope+Vector3(0,0.36,0)*home.flight.lab.SCOPE_SCALE);camera.make_current()
 home.walker.hide();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;show();lens.show();show_slide(0)

func show_slide(index:int) -> void:
 slide=index;lens.material.set_shader_parameter("loach",slide==1)
 other.hide()
 heading.text="Reference collection   ·   40×"
 if slide==0:body.text="Glassfin   /   Scale impression\nWide, translucent scales. Growth rings are visible in transmitted light."
 else:body.text="Copper loach   /   Scale impression\nSmall scales sit close together. Compare the spacing of the growth rings."
 primary.text="Next slide"

func activate() -> void:
 if talk.page!="":talk.primary();return
 if slide>=0:show_slide(1-slide);return
 if done:close();return
 var store:ShipLayoutStore=home.store
 if complete(choice):close();return
 if not accepted(choice):
  var issue:=set_accepted(choice,true)
  if issue!="":body.text=t(issue);return
  refresh_specimen()
  if not ready(choice):body.text=t("Accepted")+"  ·  "+body.text
  return
 if not ready(choice):
  close();home._pause(true);home.menu.open_journal();home.menu.journal.select_job(choice);return
 var pin:String=store.tracked_job
 var fish:Dictionary={}
 if choice==HARE:
  store.hare_note="filed";store.hare_started=false
 else:
  fish=candidate()
  store.observations[fish.species]={"id":fish.id,"species":fish.species,"site":fish.site,"place":"bag"}
 if complete(choice) and pin==choice:store.tracked_job=""
 if not store.save(home.rows):
  if choice==HARE:store.hare_note="seen";store.hare_started=true
  else:store.observations.erase(fish.species)
  store.tracked_job=pin
  body.text=store.error if store.error!="" else "Could not save this observation. Try again."
  return
 if choice==HARE:body.text=t("Observation filed. Your sighting is in the bestiary.")
 else:body.text=t("%s recorded in your bestiary. Its plate is now on the aquarium.\n%s")%[t(Catch.SPECIES[fish.species][0]),home.beacons.text(NOTES[fish.species])]
 done=true;other.hide();primary.text=t("Finish conversation")

func close() -> void:
 if not visible:return
 if talk.page!="":talk.end()
 slide=-1;lens.hide();hide();home.walker.show();home.walker.camera.make_current();home.walker.walking=not home.paused
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree() or event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or event.is_action_pressed("pause_ship"):return
 if event.is_action_pressed("cancel_ship"):close()
 elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("next_item") or event.is_action_pressed("previous_item"):switch_request()
 elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):activate()
 get_viewport().set_input_as_handled()
