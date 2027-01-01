# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("world_paper.gd")
const Recovery=preload("nearshore/body_wait.gd")
const Footing=preload("ship_help/footing.gd")
const POINTER_SETTINGS:=["Menu pointer","Pointer speed","Pointer deadzone"]
const Style=preload("res://scripts/ship_prompts.gd")
const INK=Deck.INK
const COLORS=Deck.TONES
const SYMBOLS={Footing.LABEL:"refresh","Start":"pause","Inventory":"bag","Journal":"assigned","Encyclopedia":"search","Online":"radio","Training":"assigned","Pilot card":"ticket","First day":"course","Stop training":"clear","Emergency return":"exit","Continue":"play","Game settings":"tune","Controls":"controller","Photo mode":"camera",
 "Try again":"refresh","Save and update":"refresh","Save and quit":"exit","Save and return to OctoFox":"exit","Back":"back","Graphics":"terminal","Stick travel":"controller","Flight display":"terminal","Audio":"tune",
 "Take photo":"camera","Zoom in":"plus","Zoom out":"minus","Hide controls":"clear","Companion":"friends"}
const ENTRIES=["Continue","Game settings","Controls","Photo mode"]
var ship
var daily:=preload("res://scripts/daily_notice.gd").new()
var page:=""
var cinema:=preload("arrival_art/screening.gd").new()
var book:=preload("seeker_book.gd").new()
var pockets:=preload("personal_inventory.gd").new()
var journal=preload("job_journal.gd").new()
var strip=preload("seeker_book.gd").new()
var triggers:=[false,false]
var direct_bag:=false
var journal_from_desk:=false
var card:=PanelContainer.new()
var body:=VBoxContainer.new()
var board:=ColorRect.new()
var hint:=Label.new()
var guide=preload("res://scripts/captain_guide.gd").new()
var photo=preload("res://scripts/ship_photo.gd").new()
var return_index:=0
var items:Array[Control]=[]
var travel_readout:Label
var highlighted:=0
var modifier_preview:=false
var modifier_held:=false
var context_button:Button
var hud_hidden:=false
var setting_buttons:Dictionary={}
var desktop_settings
var training_tab:=0
const Studios=preload("campus_arch/syllabus.gd")
var courses:Control
var course
var wiki
var wiki_from:=""

func _ready() -> void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 add_child(board);board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 resized.connect(func():if visible:layout_card.call_deferred())
 board.color=Color("#102a334a");board.mouse_filter=Control.MOUSE_FILTER_IGNORE
 ship.discard_exit.focus_entered.connect(func():highlighted=items.find(ship.discard_exit))
 book.menu=self;add_child(book);book.hide()
 pockets.menu=self;add_child(pockets);pockets.hide()
 strip.menu=self;strip.strip_only=true;add_child(strip);strip.hide()
 journal.menu=self;add_child(journal);journal.hide()
 ship.prompts.device_changed.connect(func():book.queue_redraw();strip.queue_redraw();pockets.queue_redraw();journal.queue_redraw())
 Deck.panel(card,22,18)
 add_child(card);card.add_child(body);body.add_theme_constant_override("separation",9)
 guide.prompts=ship.prompts;guide.custom_minimum_size=Vector2(400,330)
 hide()

func update_button() -> void:
 var b:=button("Save and update",ship._quit.bind(true),COLORS[1])
 b.text+="   ·   "+str(daily.build)
 b.tooltip_text=daily.title
 book.arrange()

func _exit_tree() -> void:
 cinema.close(self,false)
 for node in [guide,hint,ship.save_problem,ship.discard_exit]:
  if is_instance_valid(node) and not node.get_parent():node.free()

func button(title:String,callback:Callable,tint:Color) -> Button:
 var b:=Button.new();b.text=title;b.alignment=HORIZONTAL_ALIGNMENT_LEFT
 b.custom_minimum_size.y=49;b.add_theme_font_size_override("font_size",22)
 if page=="root":book.place(b,"bag" if title=="Inventory" else SYMBOLS.get(title,""))
 else:
  Deck.button(b,SYMBOLS.get(title,""),tint)
  body.add_child(b)
 items.append(b);b.pressed.connect(callback)
 b.focus_entered.connect(func():highlighted=items.find(b))
 return b

func heading(title:String) -> void:
 var text:=Label.new();text.text=title;text.add_theme_color_override("font_color",INK)
 text.add_theme_font_size_override("font_size",30);body.add_child(text)
 Deck.heading(text,SYMBOLS.get(title,"pause"),Deck.AQUA,28)

func footer(value:String) -> void:
 if not hint.get_parent():body.add_child(hint)
 hint.text=value;hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 hint.add_theme_font_size_override("font_size",17);hint.add_theme_color_override("font_color",INK)
 layout_card.call_deferred()

const PAGES={"Start":"root","Inventory":"inventory","Journal":"journal","Encyclopedia":"wiki"}

func section_name()->String:
 return "Online" if ship.comms.visible and ship.comms.in_menu else str(PAGES.find_key(page))

func sections()->Array:
 return PAGES.keys()

func online():
 if not ship.paused or page!="root" or ship.comms.visible:return
 var at:=items.find_custom(func(b):return book.title_of(b)=="Online")
 if at>=0:
  return_index=at
  items[at].grab_focus()
 ship.comms.open()

func draw_strip(bar:Control):
 bar.reset()
 for title in sections():
  var tab:=Button.new()
  tab.text=title;tab.focus_mode=FOCUS_NONE
  bar.place(tab,SYMBOLS[title])
  tab.pressed.connect(change_section.bind(title))
 bar.arrange();bar.fit(size);bar.show()

func change_section(title:String):
 if not ship.paused or title not in sections() or title==section_name():return
 if ship.comms.visible:ship.comms.close()
 if page=="wiki":wiki.finish_search();wiki.hide()
 direct_bag=false;journal_from_desk=false
 if page!="root" or title=="Start":
  return_index=0
  build("root")
 match title:
  "Inventory":open_bag()
  "Journal":open_journal()
  "Encyclopedia":open_wiki()

func turn_page(e:InputEvent)->bool:
 if not e.is_action_pressed("previous_item") and not e.is_action_pressed("next_item"):return false
 var titles:=sections()
 change_section(titles[posmod(titles.find(section_name())+(1 if e.is_action_pressed("next_item") else -1),titles.size())])
 return true

func topic_step(e:InputEvent)->int:
 if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
  var i:=int(e.axis==JOY_AXIS_TRIGGER_RIGHT)
  if e.axis_value<.35:triggers[i]=false
  if e.axis_value>.6 and not triggers[i]:
   triggers[i]=true;return 1 if i else -1
 elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_COMMA,KEY_PERIOD]:
  return -1 if e.keycode==KEY_COMMA else 1
 return 0

func build(section:String,studio:="") -> void:
 cinema.close(self,false)
 if is_instance_valid(courses):
  remove_child(courses);courses.queue_free();courses=null
 book.reset();pockets.close();journal.close();strip.hide()
 page=section
 if is_instance_valid(desktop_settings):desktop_settings.hide()
 for node in body.get_children():
  body.remove_child(node)
  if node not in [guide,hint,ship.save_problem,ship.discard_exit]:node.queue_free()
 items.clear();setting_buttons.clear();highlighted=0
 modifier_held=false
 board.visible=page!="photo"
 board.color=Color("173e3687") if page in ["training","voyage_invite","voyage_end"] else Color("102a334a")
 card.show();hud_hidden=false
 card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
 card.offset_left=32
 match page:
  Footing.PAGE:
   Footing.confirm(self)
  Recovery.ROUTE:
   board.color=Color("0c211ed1")
   Recovery.build(self)
  "root":
   card.hide();book.show()
   board.color=Color("0c211ed1")
   direct_bag=false;journal_from_desk=false
   for i in ENTRIES.size():button(ENTRIES[i],select_entry.bind(i),COLORS[i])
   if ship.frontier.active:
    button(ship.frontier.t("Return to helm"),func():ship._pause(false);ship.frontier.finish(),COLORS[2])
   elif ship.harbour.active:
    button("Return to beacon",func():ship._pause(false);ship.harbour.finish(),COLORS[2])
   elif ship.get(&"day") and ship.day.in_school():
    button("Pilot card" if ship.day.pilot.course.completed("pass_claim") else "First day",open_card,COLORS[0])
   else:
    button("Training",open_training,COLORS[0])
    if ship.get(&"day") and ship.day.ready():button("Pilot card",open_card,COLORS[0])
   button("Online",online,COLORS[0])
   button("Encyclopedia",open_wiki,COLORS[2])
   button("Inventory",open_bag,COLORS[1])
   button("Journal",open_journal,COLORS[2])
   button("Start",func():items[0].grab_focus(),COLORS[0])
   if ship.fold_space:button("Emergency return",emergency_return,COLORS[2])
   elif ship.get("footing") and Footing.option(ship)!="":button(Footing.LABEL,_unstick,COLORS[2])
   if OS.has_environment("EGREGORE_TITLE"):
    button("Save and quit",ship._quit,COLORS[0])
    if daily.build>0 and not ship.save_problem.visible:update_button()
   elif OS.get_environment("OCTOFOX_DESKTOP_SESSION")=="1":button("Save and return to OctoFox",ship._quit,COLORS[0])
   if ship.save_problem.visible:
    book.add_child(ship.save_problem);book.place(ship.discard_exit,"exit");items.append(ship.discard_exit)
   book.arrange()
  "campus":
   card.hide();board.color=Color("0c211ed1")
  "journal":
   card.hide();board.color=Color("0c211ed1");journal.open()
  "inventory":
   card.hide();board.color=Color("102327bc");pockets.open()
  "training","voyage_invite","voyage_end":
   card.hide()
   courses=load("res://scripts/training_board.gd").new()
   add_child(courses);courses.open(self,studio)
   return
  "settings","optics","audio":
   var optics:=["Frame limit","Full flight hints","Field brightness","Nearby field fibres","Effect intensity"]
   heading({"settings":"Game settings","optics":"Flight display","audio":"Audio"}[page])
   for key:String in ship.preferences.OPTIONS:
    if key in POINTER_SETTINGS:continue
    var group:="optics" if key in optics else ("audio" if key in ship.sound.VOLUMES else "settings")
    if group!=page:continue
    setting_buttons[key]=button("",adjust.bind(key,1),COLORS[1]);setting_label(key)
   if page=="settings":
    button("Stick travel",build.bind("travel"),COLORS[1])
    button("Flight display",build.bind("optics"),COLORS[1])
    button("Audio",build.bind("audio"),COLORS[1])
    button(preload("game_language.gd").t("Replay intro","watch-controls"),replay_intro,COLORS[1])
    button("Graphics",open_graphics,COLORS[1])
   if page=="audio":
    footer(track_caption())
   button("Back",back,COLORS[0])
  "travel":
   heading("Stick travel")
   for right in [false,true]:travel_slider(right)
   for key in POINTER_SETTINGS:
    if ship.preferences.values.has(key):
     setting_buttons[key]=button("",adjust.bind(key,1),COLORS[1]);setting_label(key)
   travel_readout=Label.new();travel_readout.add_theme_color_override("font_color",INK);body.add_child(travel_readout)
   button("Back",back,COLORS[0])
   footer("Set full input to the travel your stick can reach. At 60%, pushing the stick 60% gives full speed.")
  "controls":
   heading("Controls")
   layout_button=button("",layout_step.bind(1),COLORS[1]);layout_step(0)
   context_button=button("",change_context.bind(1),COLORS[1])
   body.add_child(guide)
   button(ship.prompts.button_name(JOY_BUTTON_LEFT_SHOULDER)+" · Alternate bindings",toggle_alternate,COLORS[2]);button("Back",back,COLORS[0])
   update_guide()
  "photo":
   heading("Photo mode")
   button("Take photo",shoot,COLORS[0]);button("Zoom in",zoom.bind(-5),COLORS[1]);button("Zoom out",zoom.bind(5),COLORS[1])
   if photo.companion.valid(ship):
    photo.companion.button=button("Companion",photo.companion.cycle.bind(self),COLORS[1])
    photo.companion.button.text=photo.companion.action(ship)
   button("Hide controls",toggle_hud,COLORS[2]);button("Back",back,COLORS[3])
   footer("LS Move   RS Look   Triggers Height   ·   WASD / drag")
   photo.localize(body,hint)
 if page in ["inventory","journal"]:draw_strip(strip)
 layout_card()
 layout_card.call_deferred()
 if not items.is_empty():
  var focus_index:=return_index if page=="root" else 0
  items[clampi(focus_index,0,items.size()-1)].grab_focus()

func desk_journal(key:String):
 if ship.paused or not ship.computer.visible:return
 ship._pause(true)
 open_journal()
 journal_from_desk=true
 var section:int=journal.ACTIVE
 if key==journal.Wharf.KEY and journal.Wharf.finished(ship.flight.avionics.world):section=journal.HISTORY
 if key==journal.Cutter.KEY and journal.Cutter.archive(ship.flight.avionics.world):section=journal.HISTORY
 if key==journal.Cutter.Refit.KEY and ship.flight.avionics.world.siskin.released():section=journal.HISTORY
 if journal.tab!=section:journal.section(section)
 journal.select_job(key)

func open_journal():
 return_index=items.find_custom(func(item):return book.title_of(item)=="Journal")
 build("journal")

# The debrief is a receipt. The next playable step lives in the ordinary
# journal, alongside accepted contracts, even after closing this report.
func voyage_journal():
 open_journal()
 if journal.tab!=journal.ACTIVE:journal.section(journal.ACTIVE)
 if journal.Entries.Through.can_refer(ship):journal.select_job(journal.Voyage.PAYDAY)
 elif not journal.Entries.find(ship,journal.Entries.Through.CASE).is_empty():journal.select_job(journal.Entries.Through.CASE)
 else:
  journal.section(journal.HISTORY);journal.select_job(journal.Voyage.KEY)

func open_bag(direct:=false) -> void:
 direct_bag=direct
 return_index=items.find_custom(func(item):return book.title_of(item)=="Inventory")
 build("inventory")

func open_wiki() -> void:
 ship.training.dismiss_intro()
 wiki_from=page
 if page=="root":return_index=items.find_custom(func(item):return book.title_of(item)=="Encyclopedia")
 if not is_instance_valid(wiki):
  wiki=preload("academy_wiki.gd").new()
  wiki.menu=self;add_child(wiki)
 if is_instance_valid(courses):courses.hide()
 page="wiki";card.hide();book.hide();wiki.open()
 if wiki_from=="root":draw_strip(strip)

func close_wiki() -> void:
 wiki.hide();build(wiki_from)
 if wiki_from=="training":
  for b in items:
   if b.text=="Encyclopedia":b.grab_focus();break

func open_card() -> void:
 if ship.get(&"day") and ship.day.ready():ship.day.desk.open("card")

func open_training() -> void:
 if ship.get(&"day") and ship.day.in_school():
  open_card();return
 return_index=ENTRIES.size()
 ship.training.dismiss_intro()
 var coach=ship.training
 training_tab=coach.active_tab()
 build("training")

func open_studio(id:String) -> void:
 if ship.paused or not Studios.available(ship,id):return
 ship._pause(true)
 if not ship.paused:return
 training_tab=ship.training.SCHOOL_TAB
 build("training",id)

func _studio() -> String:
 return courses.studio if is_instance_valid(courses) else ""

func switch_training(tab:int) -> void:
 if not _studio().is_empty():return
 if page!="training" or training_tab==tab:return
 training_tab=posmod(tab,ship.training.TABS.size());build("training")

func close_course(return_to_list:=true) -> void:
 if not is_instance_valid(course):return
 var id:String=course.choice
 course.process_mode=Node.PROCESS_MODE_DISABLED
 remove_child(course);course.queue_free();course=null
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 if return_to_list:
  get_viewport().disable_3d=false
  var studio:=_studio()
  if not studio.is_empty() and not Studios.available(ship,studio):
   ship._pause(false);return
  build("training",studio)
  var slot:int=courses.slot_for(id)
  if slot>=0:items[slot].grab_focus()

func decline_voyage(answer:String) -> void:
 ship.training.trip.progress.mark(answer)
 ship._pause(false)

func survey() -> void:
 ship.training.trip.survey_only()
 ship._pause(false)

func finish_scan() -> void:
 if ship.training.trip.can_finish_scan():ship.training.trip.enter("finish")
 ship._pause(false)

func academy() -> void:
 training_tab=ship.training.SCHOOL_TAB
 build("training")

func begin_voyage() -> void:
 ship.training.begin_voyage()
 ship._pause(false)

func begin_lesson(id:String) -> void:
 var studio:=_studio()
 if page=="training" and not studio.is_empty():
  if id not in Studios.PROGRAMS[studio] or not Studios.available(ship,studio):return
 if id in ship.training.DRILLS or id in ship.training.SCHOOL:
  if is_instance_valid(courses):courses.hide()
  page="course";card.hide();board.hide();get_viewport().disable_3d=true
  if id in ship.training.SCHOOL:
   training_tab=ship.training.SCHOOL_TAB
   course=preload("flight_school.gd").new()
  else:
   training_tab=ship.training.PARKOUR_TAB
   course=preload("holo_course.gd").new()
  add_child(course);course.start(self,id)
  return
 ship.training.begin(id)
 ship._pause(false)

func stop_training() -> void:
 ship.training.stop()
 build("root")

func emergency_return() -> void:
 ship._pause(false)
 ship.computer.close()
 if ship.fold_space:
  ship.kit.stow()
  ship.fold_space.close(ship,true)
  ship.notify("Back on the entrance bridge")

func layout_card() -> void:
 if not visible:return
 if page=="root":book.fit(size);return
 if page=="campus":ship.day.desk.fit();return
 if strip.visible:strip.fit(size)
 if page in ["inventory","journal"]:
  var surface=pockets if page=="inventory" else journal
  var top:=minf(size.x/1280.,size.y/720.)*59
  surface.fit(size-Vector2(0,top))
  surface.position.y+=top
  return
 var extent:=card.get_combined_minimum_size()
 extent.x=maxf(extent.x,462.0 if page in ["controls","audio"] else 392.0)
 var factor:=minf(1.0,minf((size.y-34)/extent.y,(size.x-56)/extent.x))
 card.pivot_offset=Vector2(0,extent.y*.5)
 card.scale=Vector2.ONE*factor
 card.offset_right=card.offset_left+extent.x
 card.offset_top=-extent.y/2;card.offset_bottom=extent.y/2

func replay_intro() -> void:
 if page in ["settings","desktop"] and ship.paused and is_visible_in_tree() and not ship.closing:
  cinema.start(self)

func open_graphics() -> void:
 if not is_instance_valid(desktop_settings):
  desktop_settings=preload("res://scripts/game_settings.gd").new()
  add_child(desktop_settings)
  desktop_settings.closed.connect(_graphics_back)
 page="desktop";book.hide();card.hide();desktop_settings.open_aboard(ship)

func _graphics_back() -> void:
 build("settings")
 items[items.size()-2].grab_focus()

func select_entry(i:int) -> void:
 return_index=i
 match i:
  0:ship._pause(false)
  1,2:
   if ProjectSettings.get_setting("application/egregore/desktop",false):
    if not is_instance_valid(desktop_settings):
     desktop_settings=preload("res://scripts/game_settings.gd").new()
     add_child(desktop_settings)
     desktop_settings.closed.connect(build.bind("root"))
    page="desktop";book.hide();card.hide();desktop_settings.open_aboard(ship)
    if i==2:desktop_settings.controls(ship.walker.seated,ship.prompts.gamepad)
   elif i==1:build("settings")
   else:
    guide.context=1 if ship.walker.seated else (3 if ship.computer.visible or ship.fabricator.visible or ship.quick.visible else (guide.FIELD if ship.outside else 0))
    modifier_held=false;modifier_preview=false;build("controls")
  3:
   photo.enter(ship)
   if is_instance_valid(photo.camera):build("photo")
   else:ship.notify("Camera unavailable")

func travel_slider(right:bool) -> void:
 var sticks=ship.walker.sticks
 var nameplate:=Label.new();nameplate.add_theme_color_override("font_color",INK);body.add_child(nameplate)
 var slider:=HSlider.new()
 slider.min_value=sticks.MIN_PERCENT;slider.max_value=100;slider.step=5
 slider.value=sticks.right if right else sticks.left
 var title:="Right stick" if right else "Left stick"
 nameplate.text="%s     %d%%"%[title,slider.value]
 slider.custom_minimum_size=Vector2(320,32)
 slider.add_theme_stylebox_override("slider",Style.skin(Color("779093"),3,0,3))
 slider.add_theme_stylebox_override("grabber_area",Style.skin(Deck.AQUA,3,0,3))
 body.add_child(slider);items.append(slider)
 slider.focus_entered.connect(func():highlighted=items.find(slider))
 slider.value_changed.connect(func(value:float):
  if sticks.set_travel(right,roundi(value))!=OK:
   slider.set_value_no_signal(sticks.right if right else sticks.left);footer("Could not save stick travel")
  nameplate.text="%s     %d%%"%[title,slider.value])

func setting_label(key:String) -> void:
 var button:Button=setting_buttons[key]
 button.text=key+"     "+ship.preferences.display(ship,key)
 if key in POINTER_SETTINGS:
  var lang=preload("game_language.gd")
  button.text=lang.t(key,"pointer-options")+"     "+lang.t(ship.preferences.display(ship,key),"pointer-options")
 if page!="audio":return
 var bar:=button.get_node_or_null("Volume") as ProgressBar
 if not bar:
  bar=ProgressBar.new();bar.name="Volume";bar.show_percentage=false
  bar.mouse_filter=Control.MOUSE_FILTER_IGNORE;button.add_child(bar)
  bar.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
  bar.offset_left=-128;bar.offset_right=-15;bar.offset_top=-4;bar.offset_bottom=4
  Deck.meter(bar)
 bar.value=ship.preferences.values[key]

func adjust(key:String,step:int) -> void:
 if ship.preferences.change(ship,key,step)!=OK:footer("Could not save this setting")
 setting_label(key)
 if page=="audio" and key in ["Effects","Game volume"]:ship.sound.cue("ping",-9.)
 if key=="Flight mode":
  footer("Automatic roll and approach speed · RS steers" if ship.flight.guidance.simple else "Manual approach · RS rolls · Hold L1 to steer")

var layout_button:Button
func layout_step(step:int):
 var display=get_node("/root/GameDisplay")
 var key:="Controller layout"
 var choices:Array=display.OPTIONS[key]
 if step:
  var next:Dictionary=display.values.duplicate()
  next[key]=choices[posmod(choices.find(next[key])+step,choices.size())]
  if not display.save(next):footer("Could not save controller layout")
 layout_button.text="%s    ‹ %s ›    %s Select   %s Back"%[key,display.values[key],ship.prompts.menu_key(true),ship.prompts.menu_key(false)]
 guide.queue_redraw()

func change_context(step:int) -> void:
 guide.context=posmod(guide.context+step,guide.CONTEXTS.size());update_guide()

func toggle_alternate() -> void:
 modifier_preview=not modifier_preview;update_guide()

func update_guide() -> void:
 guide.simple=ship.flight.guidance.simple
 guide.alternate=modifier_preview or modifier_held
 context_button.text="‹   "+guide.CONTEXTS[guide.context]+"   ›"
 guide.queue_redraw()

func _unstick() -> void:
 return_index=items.find_custom(func(item):return book.title_of(item)==Footing.LABEL)
 build(Footing.PAGE)

func back() -> void:
 if page==Recovery.ROUTE:
  if not items.is_empty():items[0].grab_focus()
  return
 if page=="intro":cinema.close(self);return
 if photo.rendering:return
 if page=="training" and not _studio().is_empty():ship._pause(false);return
 if page=="campus":
  if ship.day.desk.kind=="appearance":ship.day.desk.dressing.depart(ship.day.desk)
  else:ship.day.desk.back()
  return
 if page=="voyage_invite":decline_voyage("later");return
 if page=="inventory" and pockets.dismiss():return
 if page in ["root","voyage_end"] or (page=="inventory" and direct_bag):ship._pause(false);return
 if page=="journal" and journal.dismiss():return
 if page=="journal" and journal_from_desk:ship._pause(false);return
 if page=="photo":photo.leave(ship)
 if page in ["travel","optics","audio"]:
  var slot:=["travel","optics","audio"].find(page)
  build("settings");items[setting_buttons.size()+slot].grab_focus();return
 build("root")

func toggle_hud() -> void:
 hud_hidden=not hud_hidden;card.visible=not hud_hidden
 if not hud_hidden:items[0].grab_focus()

func shoot() -> void:
 if photo.rendering:return
 var result:String=await photo.capture(ship,self)
 if page=="photo" and not result.is_empty():
  if hud_hidden:toggle_hud()
  footer(photo.text(result))

func zoom(step:int) -> void:
 if is_instance_valid(photo.camera):photo.camera.fov=clampf(photo.camera.fov+step,30,95)

func track_caption() -> String:
 if ship.preferences.values.Music==0 or ship.preferences.values["Game volume"]==0:return "Music off"
 var track:String=ship.sound.score.title()
 return "Now playing   ·   "+track if not track.is_empty() else "Between tracks"

func _physics_process(delta:float) -> void:
 if visible and page=="audio":
  var text:=track_caption()
  if hint.text!=text:footer(text)
 if visible and page=="travel":
  var left:=0.0;var right:=0.0
  for device in Input.get_connected_joypads():
   left=maxf(left,ship.walker.sticks.physical(device,false));right=maxf(right,ship.walker.sticks.physical(device,true))
  travel_readout.text="Physical input     L  %d%%     R  %d%%"%[roundi(left*100),roundi(right*100)]
 if visible and page=="photo" and not ship.suspended_for_focus:photo.move(ship,delta)

func _input(e:InputEvent) -> void:
 # Releasing a chapter trigger still counts with an editor or a reply on top.
 if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT] and e.axis_value<.35:
  triggers[int(e.axis==JOY_AXIS_TRIGGER_RIGHT)]=false
 if page=="intro" and ship.paused:
  if e is InputEventKey and e.keycode==KEY_F11:return
  cinema.handle(self,e)
  get_viewport().set_input_as_handled()
  return
 if ship.comms.visible or (ship.get(&"speech") and ship.speech.visible):return
 if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F4 and not e.alt_pressed and not (ship.harbour.active or ship.frontier.active) and not ship.paused and ship._free_look():
  ship.comms.open(false);get_viewport().set_input_as_handled();return
 if not ship.cabin_ready or ship.transit_locked or ship.suspended_for_focus:return
 # A confirmation owns the page until the pilot answers or goes back.
 var turning:bool=page=="root" or (page=="inventory" and pockets.confirming.is_empty()) or (page=="journal" and journal.mode=="" and not journal.letter.visible)
 if ship.paused and (turning or (page=="wiki" and wiki_from=="root" and not wiki.editing(e))):
  if turn_page(e):get_viewport().set_input_as_handled();return
  var step:=topic_step(e)
  if step and page!="root":
   if page=="inventory":pockets.cycle(step)
   elif page=="journal":journal.cycle(step)
   else:wiki.turn(step)
   get_viewport().set_input_as_handled();return
 if page=="wiki" and (not e.is_action_pressed("pause_ship") or (e is InputEventKey and wiki.editing(e))):
  if wiki.handle(e):get_viewport().set_input_as_handled()
  return
 if page=="campus" and ship.paused:
  if not (e is InputEventKey and e.keycode==KEY_F11):
   ship.day.desk.handle(e)
   get_viewport().set_input_as_handled()
  return
 if page=="course":
  course.input(e)
  if not (e is InputEventKey and e.keycode==KEY_F11):get_viewport().set_input_as_handled()
  return
 if e.is_action_pressed("pause_ship"):
  # START may be the first input after a mouse or touch. This handler
  # consumes it before the in-world prompts get their usual _input.
  ship.prompts._input(e)
  if page==Recovery.ROUTE:back()
  elif page=="voyage_invite":decline_voyage("later")
  elif not photo.rendering:ship._pause(not ship.paused)
 elif not ship.paused or page=="desktop":return
 elif photo.rendering:pass
 elif e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"):back()
 elif page!="photo" and e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
  # A mouse binding for Interact must not activate the focused control before the click.
  return
 elif page=="journal":
  if not journal.handle(e):return
 elif page=="inventory":
  if not pockets.handle(e):return
 elif page=="root" and book.navigate(e):pass
 elif is_instance_valid(courses) and courses.visible and courses.navigate(e):pass
 elif page=="training" and (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right") or e.is_action_pressed("next_item") or e.is_action_pressed("previous_item")):
  switch_training(training_tab+(-1 if e.is_action_pressed("ui_left") or e.is_action_pressed("previous_item") else 1))
 elif page=="controls" and e is InputEventJoypadButton and e.button_index==JOY_BUTTON_LEFT_SHOULDER:
  modifier_held=e.pressed;update_guide()
 elif page=="controls" and (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right") or e.is_action_pressed("next_item")):
  if layout_button.has_focus():layout_step(-1 if e.is_action_pressed("ui_left") else 1)
  else:change_context(-1 if e.is_action_pressed("ui_left") else 1)
 elif page=="travel" and items[highlighted] is HSlider and (e.is_action_pressed("ui_left",true) or e.is_action_pressed("ui_right",true)):
  var slider:=items[highlighted] as HSlider
  slider.value+=slider.step*(-1 if e.is_action_pressed("ui_left",true) else 1)
 elif page in ["settings","optics","audio","travel"] and (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right")):
  var key=setting_buttons.find_key(items[highlighted])
  if key!=null:adjust(key,-1 if e.is_action_pressed("ui_left") else 1)
 elif page=="photo" and (e.is_action_pressed("pick_item") or (hud_hidden and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT)):toggle_hud()
 elif page=="photo" and e is InputEventScreenDrag:photo.pan+=e.relative*0.09
 elif page=="photo" and e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:photo.pan+=e.relative*0.09
 elif page=="photo" and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:zoom(-4 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 4)
 elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):
  if hud_hidden:shoot()
  elif not items.is_empty() and items[highlighted] is Button and not items[highlighted].disabled:(items[highlighted] as Button).pressed.emit()
 elif e.is_action_pressed("ui_up",true) or e.is_action_pressed("ui_down",true):
  if not hud_hidden and not items.is_empty():items[posmod(highlighted+(-1 if e.is_action_pressed("ui_up",true) else 1),items.size())].grab_focus()
 else:return
 get_viewport().set_input_as_handled()

func _process(delta:float) -> void:
 if ship.paused and page==Recovery.ROUTE:Recovery.poll(self)
 if cinema.active():cinema.update(self,delta)
 if page=="campus" and ship.paused and ship.day.desk.kind=="appearance":ship.day.desk.dressing.poll(ship.day.desk,delta)
 if page=="campus" and ship.paused and ship.day.desk.kind=="smith":ship.day.desk.poll_smith()
 if page!="course" and ship.paused and not ship.suspended_for_focus and not ship.training.voyage and ship.training.lesson in ship.training.GOALS:ship.training.tasks.update()
 if daily.poll(delta):
  if visible and page=="root" and not ship.save_problem.visible:
   if not items.is_empty() and book.title_of(items[-1])=="Save and update":
    items[-1].text=book.words("Save and update")+"   ·   "+str(daily.build)
   else:update_button()
  elif not visible:ship.notify("Daily %d available   ·   Pause to save and update"%daily.build)
