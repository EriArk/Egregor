# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
const Speech=preload("conversations/page.gd")
const Paper=preload("world_paper.gd")
var paper:VBoxContainer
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
 mouse_filter=MOUSE_FILTER_IGNORE
 home.add_child(camera);home.Exterior.configure_camera(camera,false);camera.fov=49
 set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 offset_left=-350;offset_right=350;offset_top=-236;offset_bottom=-28
 paper=VBoxContainer.new()
 var box:=paper;box.add_theme_constant_override("separation",8);add_child(box)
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
 Paper.stationery(paper)
 for label:Label in [heading,body]:
  label.add_theme_font_override("font",Paper.face(850))
  label.add_theme_color_override("font_color",Paper.INK)
 for button:Button in [primary,other,back]:Paper.button(button)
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
 var offer:="I need two plates for the aquarium. Keep a glassfin and a copper loach from Echo Orchard and show me each one. Both stay with you." if fish else "A reedhare leaves prints in pairs. Follow them through the reeds on Echo Orchard. Bring me a scan of the hare. Let it run free."
 return {"key":key,"name":"Echo Orchard survey" if fish else "Reedhare sighting","symbol":"fish" if fish else "scan",
  "art":"orchard_fish" if fish else "reedhare","active":active,"finished":finished,"steps":steps,"goal":lab if submit else shore,
  "tip":tip,"offer":offer,"result":"Aquarium plates unlocked" if fish else "Sighting filed at Lantern Biostation"}

func set_accepted(key:String,value:bool)->String:
 if key not in JOBS or complete(key) or accepted(key)==value:return "This assignment has changed."
 if value and (home.crew.bridge.guest or home.flight.remote_helm):return "Take this job when you’re back in command of your own ship."
 if value and key not in home.store.deferred_research and home.passage_site()!=home.flight.Regions.BERTH_CONTACT[home.flight.lab.SITE]:return "Dr. Neri offers this job at Lantern Biostation."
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

# The same mission logic also backs the journal and the test harness. Its
# strings and buttons remain the source of truth, the common conversation
# displays those choices only once the player has finished reading them.
var _answering:=false
var _speaker_id:=""

func converse()->void:
 if _answering or not visible or slide>=0:return
 var desk:=talk.page!=""
 var who:Node3D
 if desk:
  if not is_instance_valid(talk.bench):close();return
  who=talk.bench.worker.person
 else:who=home.flight.lab.keeper
 if not is_instance_valid(who):close();return
 _speaker_id="station/%d/workbench"%home.visit_berth() if desk else "lantern/neri"
 var label:String=heading.text.get_slice("·",0).strip_edges()
 var note:String=heading.text.trim_prefix(label).strip_edges().trim_prefix("·").strip_edges()
 var replies:=[{"id":"main","title":primary.text}]
 if other.visible:replies.append({"id":"switch","title":other.text,"shortcut":"next_item"})
 var voice=home.speech
 var pages:=Speech.sections(body.text)
 if voice.visible:
  if voice.page.identity==_speaker_id:voice.update_reply(_speaker_id,label,pages,replies,note)
  return
 var settings:={"choices":replies,"note":note,"done":_reply}
 paper.hide();mouse_filter=MOUSE_FILTER_IGNORE
 add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 if not voice.begin(_speaker_id,label,pages,who,settings):close()

func _reply(id:String)->void:
 if not visible:return
 match id:
  "main":activate()
  "switch":switch_request()
  _:close()

func switch_request():
 _answering=true
 _next_request()
 _answering=false
 converse()

func _next_request():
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
 # Speech owns the portrait for both desks. The extra lens is only for slides.
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;show()
 refresh_specimen()

func refresh_specimen() -> void:
 if not visible or done or slide>=0 or talk.page!="":return
 _describe()
 converse()

func _describe()->void:
 other.visible=not complete(HARE) and not complete(FISH)
 if complete(choice):
  done=true;heading.text=t("Dr. Neri   ·   Field biology")
  body.text=t("Both fish and a wild reedhare. Thanks to you, you can look up all three in the library now.")
  primary.text=t("Finish conversation");return
 var job:=request(choice)
 heading.text=home.beacons.text("Dr. Neri")+"   ·   "+t(job.name)
 if not job.active:
  var logbook=home.training.trip.payday
  var field:Dictionary=logbook.facts.get("study",{})
  if logbook.owner_here() and not field.is_empty():
   var thanks:=t("I’ve put your reading on file, %s. See the label? “%s”.")%[field.call,logbook.study_name(field)]
   body.text=thanks+" "+t("Could I have a look at two fish from Echo Orchard? A glassfin and a copper loach. You keep them both." if choice==FISH else "See pairs of prints in the reeds on Echo Orchard? Follow them and scan the reedhare for me. I’d love to see the reading.")
  else:body.text=t(job.offer)
  primary.text=t("Accept");return
 if choice==HARE and ready(HARE):
  body.text=t("A reedhare in Lantern Reach! May I put your sighting in the station records?")
  primary.text=t("Submit field note");return
 if choice==FISH:
  var fish:=candidate()
  if not fish.is_empty():
   body.text=t("Let’s see… %s. From Echo Orchard, too! May I take down the details? The fish stays aboard your ship.")%(t("%s · %d cm")%[t(Catch.SPECIES[fish.species][0]),Catch.length_cm(fish)])
   primary.text=t("Record observation");return
 body.text=home.beacons.text(job.tip).trim_suffix(".")+"." if not home.desktop_input or preload("game_language.gd").current()=="en" else home.beacons.text(job.tip)
 primary.text=t("Open journal")

func inspect() -> void:
 _speaker_id=""
 paper.show();mouse_filter=MOUSE_FILTER_STOP
 Paper.panel(self)
 back.text=t("Back")
 var scope:Vector3=home.flight.lab.to_global(home.flight.lab.SCOPE)
 home.walker.walking=false;home.walker.velocity=Vector3.ZERO
 camera.global_position=scope+Vector3(-0.73,0.94,-1.10)*home.flight.lab.SCOPE_SCALE;camera.look_at(scope+Vector3(0,0.36,0)*home.flight.lab.SCOPE_SCALE);camera.make_current()
 home.walker.hide();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;show();lens.show();show_slide(0)

func show_slide(index:int) -> void:
 slide=index;lens.material.set_shader_parameter("loach",slide==1)
 other.hide()
 heading.text=Speech.t("Reference collection   ·   40×")
 if slide==0:body.text=Speech.t("Glassfin   /   Scale impression")+"\n"+Speech.t("Wide, translucent scales. Growth rings are visible in transmitted light.")
 else:body.text=Speech.t("Copper loach   /   Scale impression")+"\n"+Speech.t("Small scales sit close together. Compare the spacing of the growth rings.")
 primary.text=Speech.t("Next slide")

func activate() -> void:
 _answering=true
 _perform()
 _answering=false
 converse()

func _perform()->void:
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
 var deed = preload("pilot_deeds/deeds.gd").watch(home,"observation")
 var fish:Dictionary={}
 if choice==HARE:
  store.hare_note="filed";store.hare_started=false
 else:
  fish=candidate()
  store.observations[fish.species]={"id":fish.id,"species":fish.species,"site":fish.site,"place":"bag"}
 if complete(choice) and pin==choice:store.tracked_job=""
 if not deed.save():
  if choice==HARE:store.hare_note="seen";store.hare_started=true
  else:store.observations.erase(fish.species)
  store.tracked_job=pin
  body.text=store.error if store.error!="" else "Could not save this observation. Try again."
  return
 if choice==HARE:body.text=t("Filed! Have a look at the reedhare in your bestiary. Your report’s there now.")
 else:body.text=t("%s. There, it’s in your bestiary. The plate’s up on the aquarium, too.\n%s")%[t(Catch.SPECIES[fish.species][0]),home.beacons.text(NOTES[fish.species])]
 done=true;other.hide();primary.text=t("Finish conversation")

func close() -> void:
 if not visible:return
 hide()
 if home.speech.visible and home.speech.page.identity==_speaker_id:home.speech.interrupt()
 _speaker_id=""
 if talk.page!="":talk.end()
 slide=-1;lens.hide();home.walker.show();home.walker.camera.make_current();home.walker.walking=not home.paused
 home.walker.require_neutral=true
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _input(event:InputEvent) -> void:
 if slide<0 or not is_visible_in_tree() or event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or event.is_action_pressed("pause_ship"):return
 if event.is_action_pressed("cancel_ship"):close()
 elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("next_item") or event.is_action_pressed("previous_item"):switch_request()
 elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):activate()
 get_viewport().set_input_as_handled()
