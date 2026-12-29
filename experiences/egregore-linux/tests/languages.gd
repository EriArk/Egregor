# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run on the staged standalone project with a disposable XDG_DATA_HOME.
const L=preload("res://scripts/game_language.gd")
var title
var failed:=false

func _initialize() -> void:
 if OS.get_environment("EGREGORE_TEST_DIR").is_empty() or OS.get_environment("EGREGORE_TEST_DIR")!=OS.get_environment("XDG_DATA_HOME"):
  push_error("Use a disposable test directory");quit(1);return
 run.call_deferred()

func check(ok:bool,note:String) -> void:
 if not ok:
  push_error(L.current()+": "+note)
  failed=true

func tap(action:String) -> void:
 for down in [true,false]:
  var ev:=InputEventAction.new()
  ev.action=action;ev.pressed=down
  root.push_input(ev,true)

func pad(button:JoyButton) -> void:
 for down in [true,false]:
  var ev:=InputEventJoypadButton.new()
  ev.button_index=button;ev.pressed=down
  root.push_input(ev,true)

func click(button:Button) -> void:
 var pos:=button.get_global_rect().get_center()
 var motion:=InputEventMouseMotion.new()
 motion.position=pos;motion.global_position=pos
 root.push_input(motion,true)
 for down in [true,false]:
  var ev:=InputEventMouseButton.new()
  ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=down
  ev.position=pos;ev.global_position=pos
  root.push_input(ev,true)

func run() -> void:
 for entry in [["ru_RU","ru"],["zh-CN","zh_Hans"],["pt-PT","pt_BR"],["es-419","es"],["ja_JP","ja"],["fr","en"]]:
  check(L.detect(entry[0])==entry[1],"system locale")
 check(L.choose(0) and not L.choose(6),"reject invalid language")
 title=load("res://title/main.tscn").instantiate()
 title.status_file="user://lang-test.json"
 var file:=FileAccess.open(title.status_file,FileAccess.WRITE)
 file.store_string('{"state":"signed_out","ready":false,"detail":""}')
 file.close()
 root.add_child(title);current_scene=title
 title._read()
 await process_frame
 var settings=title.settings
 var picker=settings.title_picker
 var first=title.menu.get_child(0)
 var original=settings.display.values.duplicate(true)
 var bindings=settings.mapping.slots.duplicate(true)
 for i in L.LANGS.size():
  first.grab_focus()
  tap("ui_right");tap("ui_accept")
  check(picker.panel.visible,"open language panel")
  if i:tap("ui_down")
  tap("ui_accept")
  check(L.current()==L.LANGS[i] and picker.chosen==i and first.has_focus(),"change language and restore focus")
  check(first.text==L.t("Sign in with Fluxer","title"),"translated welcome")
  check(L.t("unpublished","title")=="unpublished","fallback")
  check(FileAccess.get_file_as_string(L.FILE).strip_edges()==L.current(),"saved language")
  tap("ui_right");tap("ui_accept");tap("ui_down");tap("ui_cancel")
  check(first.has_focus() and title.mode=="welcome" and L.current()==L.LANGS[i],"cancel inside language picker")
  title._settings()
  tap("ui_up");tap("ui_accept");tap("ui_down");tap("ui_accept")
  check(settings.visible and settings.lines[0].has_focus() and picker.chosen==(i+1)%6,"change from settings")
  tap("ui_up");tap("ui_accept");tap("ui_up");tap("ui_accept")
  check(settings.heading.text==L.t("Settings","settings") and L.current()==L.LANGS[i],"same language on both surfaces")
  for j in settings._visible_tabs():
   settings._page(j)
   for k in settings.fields[j].size():
    settings._focus(k)
    var key:String=settings.fields[j][k]
    var domain:="pointer-options" if key in ["Menu pointer","Pointer speed","Pointer deadzone"] else "settings"
    check(settings.lines[k].text==L.t(key,domain),"row caption "+key)
  settings.controls(false,false)
  check(not settings.picker.visible and settings.lines[0].text==L.t("Forward","controls"),"control guide")
  settings._close()
  check(settings.mapping.slots==bindings and settings.display.values==original,"persistent keys intact")
  await process_frame
 var card=JSON.parse_string(FileAccess.get_file_as_string("res://title/news.json"))
 check(L.daily_catalog(card.build,card.title,["Changed source"]).is_empty(),"reject changed release notes")
 for layout in ["Xbox","PlayStation","Switch"]:
  settings.display.values["Controller layout"]=layout
  first.grab_focus()
  pad(JOY_BUTTON_DPAD_RIGHT)
  pad(JOY_BUTTON_B if layout=="Switch" else JOY_BUTTON_A)
  check(picker.panel.visible,"gamepad confirm "+layout)
  pad(JOY_BUTTON_DPAD_UP)
  pad(JOY_BUTTON_A if layout=="Switch" else JOY_BUTTON_B)
  check(first.has_focus() and not picker.panel.visible and L.current()=="ja","gamepad cancel "+layout)
 settings.display.values["Controller layout"]=original["Controller layout"]
 click(picker.launch)
 await process_frame
 check(picker.panel.visible,"mouse open")
 click(picker.entries[0])
 check(L.current()=="en" and not picker.panel.visible,"mouse select")
 title._menu("name")
 title.nick.text="Settings"
 picker.toggle();picker._select(1)
 check(title.nick.text=="Settings" and title.mode=="name","keep typed name")
 title.access=title.Link.new()
 title.add_child(title.access)
 title._menu("pair")
 title.access.state="pairing";title.access.code="DEMO47-TEST47"
 title._login_status()
 for i in L.LANGS.size():
  picker.toggle()
  title._login_status()
  check(picker.entries[picker.chosen].has_focus(),"poll preserves focus")
  picker._select(i)
  await process_frame
  check(title.access.code==title.pair_code.text and title.pair_code.text=="DEMO47-TEST47","preserve code and pairing")
  check(title.detail.get_rect().end.y<=title.menu.position.y,"pairing instructions above actions")
  check(title.menu.get_rect().end.y<title.footer.position.y,"pairing actions above hints")
 title.queue_free()
 await process_frame
 if not failed:print("PASS: six languages, navigation, settings, pairing, name input, fallbacks and persistence")
 quit(1 if failed else 0)
