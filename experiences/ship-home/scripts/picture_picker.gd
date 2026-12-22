# SPDX-License-Identifier: GPL-3.0-or-later
extends FileDialog
const Deck=preload("res://addons/avatar/deck_ui.gd")

var prompts
var guide:=Label.new()
var locations:=PackedStringArray()
var active_location:=-1

func _ready() -> void:
 access=FileDialog.ACCESS_FILESYSTEM
 file_mode=FileDialog.FILE_MODE_OPEN_FILE
 filters=PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Pictures"])
 title="Choose a picture"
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
  Deck.button(button,"bag" if label=="Storage" else "camera" if label=="Pictures" else "user")
  button.pressed.connect(change_folder.bind(path))
 shortcuts.add_child(guide);guide.add_theme_color_override("font_color",Deck.INK)
 if prompts:prompts.device_changed.connect(update_guide)
 update_guide()

func update_guide() -> void:
 guide.visible=prompts!=null and not prompts.touch
 if guide.visible:guide.text="  %s  Parent folder     %s  Next location"%[prompts.glyph("previous_item"),prompts.glyph("next_item")]

func change_folder(path:String) -> void:
 current_dir=path
 var index:=locations.find(path)
 if index>=0:active_location=index
 focus_files.call_deferred()

func pad_navigation(event:InputEvent) -> void:
 if event.is_action_pressed("cancel_ship"):
  set_input_as_handled();hide();canceled.emit()
 elif event.is_action_pressed("previous_item"):
  set_input_as_handled();change_folder(current_dir.path_join("..").simplify_path())
 elif event.is_action_pressed("next_item") and not locations.is_empty():
  set_input_as_handled();change_folder(locations[(active_location+1)%locations.size()])

func open_picker() -> void:
 update_guide()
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

class PadNavigation extends Node:
 func _input(event:InputEvent) -> void:
  var dialog=get_window()
  if dialog.visible:
   if dialog.prompts:dialog.prompts._input(event)
   dialog.pad_navigation(event)
