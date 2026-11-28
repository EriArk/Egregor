# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
## The glass remains in view while the player moves one identifiable specimen.
const Catch = preload("res://scripts/shore_catch.gd")
var fishing
var ship
var client
var selected_id := ""
var selected_index := 0
var releasing := ""
var page_anchor := ""
var follow_move := ""
var capacity := Label.new()
var title := Label.new()
var origin := Label.new()
var message := Label.new()
var buttons := {}
var marker:=Panel.new()
var saved_mouse:=Input.MOUSE_MODE_CAPTURED

func button(parent:Container, key:String, action:Callable) -> void:
 var b:=Button.new()
 b.focus_mode=Control.FOCUS_NONE
 b.custom_minimum_size=Vector2(48,42)
 b.pressed.connect(action)
 parent.add_child(b)
 buttons[key]=b

func row(parent:Container) -> HBoxContainer:
 var box:=HBoxContainer.new()
 box.add_theme_constant_override("separation",9)
 parent.add_child(box)
 return box

func configure(activity) -> void:
 fishing=activity;ship=fishing.home
 marker.size=Vector2(12,12);marker.rotation=PI/4
 marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var mark:StyleBoxFlat=ship.prompts.skin(Color("#ffe6a0"),2,0,0)
 mark.set_border_width_all(2);mark.border_color=Color("#20504d")
 marker.add_theme_stylebox_override("panel",mark);get_parent().add_child(marker);marker.hide()
 custom_minimum_size.x=345
 add_theme_stylebox_override("panel",ship.prompts.skin(Color("#173137f5"),12,15,10))
 set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
 var column:=VBoxContainer.new();add_child(column)
 var header:=row(column)
 capacity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 capacity.modulate=Color("#a9d9ce");header.add_child(capacity)
 button(header,"back",back)
 var carousel:=row(column)
 button(carousel,"prev",browse.bind(-1))
 title.add_theme_font_size_override("font_size",22);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 carousel.add_child(title);button(carousel,"next",browse.bind(1))
 column.add_child(origin)
 var actions:=row(column)
 button(actions,"use",apply)
 button(actions,"export",transfer)
 button(actions,"release",ask_release)
 button(actions,"retry",retry)
 message.modulate=Color("#ffde9b");column.add_child(message)
 hide()

func open() -> void:
 client=ship.avatar_client
 saved_mouse=Input.mouse_mode;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 selected_id="";selected_index=0;releasing="";page_anchor="";follow_move="";client.fish_move_note=""
 show()
 if ship.can_query_fish():client.read_fish()
 refresh()

func close() -> void:
 if visible:Input.mouse_mode=saved_mouse
 hide();marker.hide()

func track_swimmer() -> void:
 var swimmer:Node3D=ship.studio.aquarium.get_node_or_null(NodePath("Fish_"+selected_id))
 marker.visible=is_instance_valid(swimmer) and not fishing.view.is_position_behind(swimmer.global_position)
 if marker.visible:marker.position=fishing.view.unproject_position(swimmer.global_position+Vector3.UP*0.09)-Vector2(0,12)

func pick_swimmer(at:Vector2) -> void:
 if not releasing.is_empty():return
 var nearest:=42.0
 var picked:Node3D
 for swimmer:Node3D in ship.studio.fish:
  if fishing.view.is_position_behind(swimmer.global_position):continue
  var distance:float=fishing.view.unproject_position(swimmer.global_position).distance_to(at)
  if distance<nearest:picked=swimmer;nearest=distance
 if picked:
  selected_id=str(picked.name).trim_prefix("Fish_")
  page_anchor="";follow_move="";fishing.outcome="";client.fish_move_note=""
  refresh()

func back() -> void:
 if releasing.is_empty():fishing.close()
 else:releasing="";refresh()

func show_button(key:String, text:String, enabled:=true) -> void:
 var b:Button=buttons[key]
 b.text=text;b.visible=not text.is_empty();b.disabled=not enabled

func locate(stock:Array, id:String) -> int:
 return stock.find_custom(func(item):return item.id==id)

func browse(direction:int) -> void:
 if not releasing.is_empty():return
 var stock:Array=ship.fish_stock()
 if stock.is_empty():return
 var index:=locate(stock,selected_id)
 if direction>0 and index==stock.size()-1 and not client.fish_next.is_empty():
  if not client.fish_busy and client.fish_ready:
   page_anchor=selected_id;client.read_fish(true)
  return
 page_anchor="";follow_move="";fishing.outcome="";client.fish_move_note=""
 selected_index=posmod(index+direction,stock.size());selected_id=stock[selected_index].id
 refresh()

func retry() -> void:
 if ship.can_query_fish() and not client.fish_busy:
  fishing.outcome="";client.read_fish()

func selected() -> Dictionary:
 var stock:Array=ship.fish_stock()
 var index:=locate(stock,selected_id)
 return stock[index] if index>=0 else {}

func apply() -> void:
 if not buttons.use.visible or buttons.use.disabled:return
 var item:=selected()
 if not releasing.is_empty():
  if item.get("id")==releasing:fishing.outcome=ship.release_fish(releasing)
  releasing="";refresh();return
 if item.is_empty():return
 fishing.outcome=""
 if item.place=="sending":
  transfer();return
 if item.get("account",false):
  follow_move=item.id
  client.display_fish(item.id,item.place!="tank")
 else:
  fishing.outcome=ship.move_fish(item.id,"bag" if item.place=="tank" else "tank")
 refresh()

func transfer() -> void:
 var item:=selected()
 if not item.is_empty() and item.place in ["bag","sending"] and ship.can_export() and not client.fish_busy:
  ship.export_fish(item);refresh()

func ask_release() -> void:
 if buttons.release.visible and not buttons.release.disabled:
  releasing=selected_id;refresh()

func refresh() -> void:
 if not visible:return
 var stock:Array=ship.fish_stock()
 var index:=locate(stock,selected_id)
 if not page_anchor.is_empty() and not client.fish_busy:
  var anchor:=locate(stock,page_anchor);page_anchor=""
  if anchor>=0 and anchor+1<stock.size():index=anchor+1
 if follow_move!="" and not client.fish_busy and client.fish_ready:
  if index<0 and not client.fish_next.is_empty():
   client.read_fish(true);return
  follow_move=""
 var item:Dictionary={}
 if not stock.is_empty():
  selected_index=clampi(selected_index if index<0 else index,0,stock.size()-1)
  item=stock[selected_index]
  # Keep the identity while verifying a move or recovering a lost reply.
  if follow_move.is_empty() or index>=0:selected_id=item.id
 else:selected_index=0
 if releasing!="" and item.get("id")!=releasing:releasing=""
 var confirming:=not releasing.is_empty()
 var waiting:bool=client.fish_busy
 var failed:bool=ship.can_query_fish() and not client.fish_error.is_empty() and not waiting
 var more:bool=stock.size()>1 or not client.fish_next.is_empty()
 var place:String=item.get("place","")
 var owned:bool=item.get("account",false)
 var uncertain:bool=not follow_move.is_empty() and item.get("id")!=follow_move
 capacity.text="Aquarium   %d / %d"%[ship.studio.fish.size(),Catch.TANK_LIMIT]
 show_button("back",ship.prompts.glyph("cancel_ship")+("  Cancel" if confirming else "  Close"))
 show_button("prev","‹  "+ship.prompts.glyph("previous_item") if more and not confirming else "")
 show_button("next",ship.prompts.glyph("next_item")+"  ›" if more and not confirming else "")
 title.text="Release this fish?" if confirming else ("No fish here yet" if item.is_empty() else Catch.title(item))
 origin.text="%s   ·   %s"%[{"tank":"In aquarium","bag":"In livewell","inventory":"In inventory","sending":"Inventory transfer"}.get(place,""),Catch.WATERS[int(item.site)]] if not item.is_empty() else "Keep a catch at Echo Orchard or Table Isle."
 if confirming:origin.text=Catch.title(item)+"   ·   This releases it into the wild."
 var action:=""
 if confirming:action="Release fish"
 elif place=="tank":action="Return to inventory" if owned else "Return to livewell"
 elif place=="sending":action="Retry transfer"
 elif place!="":action="Add to aquarium"
 var full:bool=place in ["bag","inventory"] and ship.tank_full()
 var can_move:bool=not uncertain and not full and (not owned or (client.fish_ready and not waiting)) and (place!="sending" or (ship.can_export() and not waiting))
 show_button("use",ship.prompts.glyph("interact")+"  "+action if action!="" else "",can_move)
 var exportable:bool=place=="bag" and ship.can_export() and not confirming
 show_button("export",ship.prompts.glyph("pick_item")+"  To inventory" if exportable else "",not waiting)
 show_button("release",ship.prompts.glyph("decorate")+"  Release…" if place=="bag" and not confirming else "")
 show_button("retry",ship.prompts.glyph("interact" if item.is_empty() else "pick_item")+"  Retry inventory" if failed and not confirming else "")
 message.text=client.fish_move_note if not client.fish_move_note.is_empty() else fishing.outcome
 if failed:
  message.text="Sign in to your OctoFox account to see inventory fish." if client.fish_error=="Sign In Required" else "Couldn’t verify profile inventory."
 elif waiting:message.text="Checking inventory…"
 elif full:message.text="Aquarium full. Return a fish to make room."
 elif place=="sending" and not ship.can_export():message.text="Reconnect to finish this transfer."
 elif item.is_empty() and not ship.can_query_fish():message.text="Connect your profile to see inventory fish."
 if item.is_empty() and (failed or waiting):
  title.text="Profile inventory";origin.text=""
 origin.visible=not origin.text.is_empty()
 message.visible=not message.text.is_empty() and not confirming
 reset_size();position=Vector2(20,get_viewport_rect().size.y-size.y-18)

func control(event:InputEvent) -> void:
 if event is InputEventScreenTouch and event.pressed:pick_swimmer(event.position)
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:pick_swimmer(event.position)
 elif event.is_action_pressed("cancel_ship"):back()
 elif event.is_action_pressed("interact"):
  if not buttons.use.visible and buttons.retry.visible:retry()
  else:apply()
 elif not releasing.is_empty():return
 elif event.is_action_pressed("pick_item") and buttons.retry.visible:retry()
 elif event.is_action_pressed("next_item") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):browse(1)
 elif event.is_action_pressed("previous_item") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):browse(-1)
 elif event.is_action_pressed("decorate"):ask_release()
 elif event.is_action_pressed("pick_item"):transfer()
