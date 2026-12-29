# SPDX-License-Identifier: GPL-3.0-or-later
extends FileDialog
const Paper=preload("world_paper.gd")
const L=preload("game_language.gd")

var prompts
var guide:=Label.new()
var locations:=PackedStringArray()
var active_location:=-1
var places_ui:={}
var locale:=""

func words(key:String)->String:return L.t(key,"picture-frame")

func _ready() -> void:
 access=FileDialog.ACCESS_FILESYSTEM
 file_mode=FileDialog.FILE_MODE_OPEN_FILE
 exclusive=true
 add_child(PadNavigation.new())
 var pictures:=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
 var home:=OS.get_environment("HOME")
 current_dir=pictures if DirAccess.dir_exists_absolute(pictures) else home
 var shortcuts:=HBoxContainer.new()
 get_vbox().add_child(shortcuts);get_vbox().move_child(shortcuts,0)
 var places:Dictionary={"Home":home,"Pictures":pictures}
 var media:="/run/media/"+OS.get_environment("USER")
 if not DirAccess.dir_exists_absolute(media):media="/run/media" if DirAccess.dir_exists_absolute("/run/media") else "/media"
 places["Storage"]=media
 for label in places:
  var path:String=places[label]
  if path=="" or not DirAccess.dir_exists_absolute(path):continue
  locations.append(path)
  var button:=Button.new();shortcuts.add_child(button);button.text=label
  places_ui[label]=button
  Paper.button(button,"bag" if label=="Storage" else "camera" if label=="Pictures" else "user")
  button.pressed.connect(change_folder.bind(path))
 shortcuts.add_child(guide);guide.add_theme_color_override("font_color",Paper.INK)
 guide.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 guide.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 if prompts:prompts.device_changed.connect(update_guide)

func localize()->void:
 if locale==L.current():
  update_guide()
  return
 locale=L.current()
 # Keep the native filesystem browser and its keyboard shortcuts. Limit
 # the paper theme to this Window, including the file list and its focus.
 Paper.stationery(get_vbox(),15)
 var skin:=get_vbox().theme
 skin.set_stylebox("panel","FileDialog",Paper.frame(Paper.CREAM,Paper.LINE,10,8,14))
 skin.set_stylebox("panel","AcceptDialog",Paper.frame(Paper.CREAM,Paper.LINE,10,8,14))
 for kind in ["ItemList","Tree"]:
  skin.set_stylebox("panel",kind,Paper.frame(Paper.SURFACE,Paper.LINE,5,5,9))
  skin.set_stylebox("focus",kind,Paper.frame(Color.TRANSPARENT,Paper.HONEY,5,5,9,2))
  for state in ["selected","selected_focus"]:skin.set_stylebox(state,kind,Paper.frame(Paper.SELECTED,Paper.AQUA,4,2,7))
  for ink in ["font_color","font_selected_color","font_hovered_color"]:skin.set_color(ink,kind,Paper.INK)
 for kind in ["Button","OptionButton"]:
  for colour in ["icon_normal_color","icon_pressed_color","icon_hover_color","icon_hover_pressed_color","icon_focus_color"]:
   skin.set_color(colour,kind,Paper.HEAD)
  skin.set_color("icon_disabled_color",kind,Color(Paper.MUTED,.65))
  for state in ["normal","hover","pressed","disabled","hover_pressed"]:
   skin.set_stylebox(state,kind,Paper.frame(Paper.FERN if state in ["hover","pressed"] else Paper.CREAM,Paper.LINE,8,4,10))
  skin.set_stylebox("focus",kind,Paper.frame(Color.TRANSPARENT,Paper.HONEY,8,4,10,2))
 theme=skin
 # Only replace fixed captions from the embedded browser. Never translate
 # a filename, a system folder name or text entered by the captain.
 for label:Label in get_vbox().find_children("*","Label",true,false):
  var key:String=label.get_meta(&"picker_caption",label.text)
  if key in ["Path:","Favorites:","Recent:","Directories & Files:","File:"]:
   label.set_meta(&"picker_caption",key)
   label.text=words(key)
 title=words("Choose a picture")
 filters=PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; "+words("Pictures")])
 for label:String in places_ui:places_ui[label].text=words(label)
 get_ok_button().text=words("Open")
 get_cancel_button().text=words("Cancel")
 update_guide()

func update_guide() -> void:
 guide.visible=prompts!=null and not prompts.touch
 if guide.visible:guide.text=words("%s  Parent folder     %s  Next location")%[prompts.glyph("previous_item"),prompts.glyph("next_item")]

func change_folder(path:String) -> void:
 current_dir=path
 var index:=locations.find(path)
 if index>=0:active_location=index
 focus_files.call_deferred()

func pad_navigation(event:InputEvent) -> void:
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):
  set_input_as_handled();hide();canceled.emit()
 elif event.is_action_pressed("previous_item"):
  set_input_as_handled();change_folder(current_dir.path_join("..").simplify_path())
 elif event.is_action_pressed("next_item") and not locations.is_empty():
  set_input_as_handled();change_folder(locations[(active_location+1)%locations.size()])

func open_picker() -> void:
 localize()
 popup_centered_clamped(Vector2i(860,540),0.91)
 focus_files.call_deferred()

func focus_files() -> void:
 # Godot's other two lists are the narrow Favourites and Recent sidebars.
 var files:ItemList
 for list:ItemList in find_children("*","ItemList",true,false):
  if list.is_visible_in_tree() and (not files or list.size.x>files.size.x):files=list
 if files:
  files.grab_focus()
  if files.item_count>0 and files.get_selected_items().is_empty():files.select(0)

# FileDialog is a separate Window. It receives physical events directly
# or via Home, outside the notebook's MenuPad. Keep both routes identical.
class PadNavigation extends Node:
 var sending:=false
 func _input(event:InputEvent) -> void:
  var dialog=get_window()
  if sending or not dialog.visible:return
  if dialog.prompts:dialog.prompts._input(event)
  if event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]:
   var display=get_node_or_null("/root/GameDisplay")
   if display and display.south_accept(event.device):
    var fixed:InputEventJoypadButton=event.duplicate()
    fixed.button_index=JOY_BUTTON_B if event.button_index==JOY_BUTTON_A else JOY_BUTTON_A
    dialog.set_input_as_handled()
    sending=true
    if fixed.is_action_pressed("ui_cancel"):dialog.pad_navigation(fixed)
    else:dialog.push_input(fixed,true)
    sending=false
    return
  dialog.pad_navigation(event)
