# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
const Deck=preload("res://scripts/world_paper.gd")
const UI=preload("activity_paper.gd")
const Plate=preload("res://scripts/fabricator_plate.gd")
var fitting
var column:=VBoxContainer.new()
var scroll:=ScrollContainer.new()
var cards:=VBoxContainer.new()
var action:=Button.new()
var parts:=Button.new()
var colours:=Button.new()
var close_button:=Button.new()
var heading:=Label.new()
var focused:Button
var language:=""
signal pieces_requested(row:Dictionary)
var note:=Label.new()
var entries:Array=[]
signal appearance_requested
func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
 offset_left=25;offset_right=377;offset_top=-296;offset_bottom=271
 Deck.panel(self,16,16);add_child(column)
 column.add_theme_constant_override("separation",10)
 var head:=HBoxContainer.new();column.add_child(head)
 heading.add_theme_font_size_override("font_size",26);head.add_child(heading);Deck.heading(heading,"wardrobe")
 heading.size_flags_horizontal=SIZE_EXPAND_FILL
 head.add_child(close_button);Deck.button(close_button)
 close_button.custom_minimum_size=Vector2(49,46);close_button.focus_mode=FOCUS_NONE;close_button.text="×"
 close_button.pressed.connect(func():fitting.leave())
 Deck.button(action,"assigned");Deck.button(parts,"modules",Deck.TONES[2])
 Deck.button(colours,"paint",Deck.TONES[2])
 note.add_theme_color_override("font_color",Deck.MUTED)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;column.add_child(scroll)
 cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(cards)
 column.add_child(note);note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 action.custom_minimum_size.y=46;action.focus_mode=Control.FOCUS_NONE
 action.pressed.connect(activate);column.add_child(action)
 for b:Button in [parts,colours]:
  b.custom_minimum_size.y=46;b.focus_mode=Control.FOCUS_NONE;column.add_child(b)
 parts.pressed.connect(open_parts)
 colours.pressed.connect(func():appearance_requested.emit())
 hide()

func refresh() -> void:
 if not is_instance_valid(fitting):return
 if not fitting.active:focused=null;hide();return
 if language!=UI.Language.current():
  language=UI.Language.current();Deck.stationery(self,18)
  heading.text=UI.t("Wardrobe","wardrobe");heading.add_theme_font_override("font",Deck.face(950))
  close_button.tooltip_text=UI.t("Close","devices");close_button.accessibility_name=close_button.tooltip_text
  parts.text=UI.t("Change a piece");colours.text=UI.t("Garment colours")
  entries=[]
 var rows:Array=[[UI.t("Profile outfit"),UI.t("Equipped","wardrobe"),0]]
 if is_instance_valid(fitting.workshop):
  for row in fitting.workshop.saved_looks:
   if row.worn:rows[0]=[UI.t("Everyday","wardrobe") if row.get("id")=="current" and row.name=="Everyday" else row.name,UI.t("Equipped","wardrobe"),0];break
 var saved:Array=fitting.saved_rows()
 for i in saved.size():rows.append([saved[i].name,UI.t("Saved outfit"),fitting.LOOKS.size()+i])
 for i in range(1,fitting.LOOKS.size()):
  var count:int=fitting.owned_slots(i).size()
  if count:rows.append([UI.t(fitting.LOOKS[i]),UI.t("%d / 4 pieces owned")%count,i])
 if entries!=rows:
  entries=rows
  for b in cards.get_children():cards.remove_child(b);b.queue_free()
  for i in entries.size():
   var b:=Button.new();b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=49;Deck.button(b)
   b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
   b.text=str(entries[i][0]);b.tooltip_text=b.text
   var key:int=entries[i][2]
   if key>0 and key<fitting.LOOKS.size():
    for state in ["normal","hover","pressed","disabled"]:b.get_theme_stylebox(state).content_margin_left=56
    var icon:=Plate.new();icon.position=Vector2(6,2);icon.size=Vector2(44,44)
    icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(icon);icon.present(key-1,0,false)
   b.pressed.connect(pick.bind(key));cards.add_child(b)
 var index:=selected_card()
 reveal_card.call_deferred()
 var selected:Dictionary=fitting.selected_look(fitting.requested)
 note.text=str(entries[index][1])
 if is_instance_valid(fitting.workshop) and not fitting.workshop.look_notice.is_empty():note.text=UI.t(fitting.workshop.look_notice)
 if not fitting.preview_error.is_empty():note.text=UI.t(fitting.preview_error,"wardrobe")
 var can_edit:=not editable().is_empty()
 parts.visible=can_edit and not selected.is_empty()
 parts.disabled=not parts.visible or not is_instance_valid(fitting.workshop) or fitting.workshop.wearing or fitting.current!=fitting.requested or (not selected.is_empty() and fitting.resolved_key!=selected.id)
 action.text=UI.t("Wear outfit" if not selected.is_empty() else "Change a piece" if can_edit else "Garment colours")
 colours.visible=can_edit and is_instance_valid(fitting.workshop) and not fitting.workshop.garments.is_empty()
 colours.disabled=not colours.visible or fitting.workshop.wearing
 action.disabled=(not can_edit and (fitting.requested==0 or fitting.owned_slots(fitting.requested).is_empty())) or can_edit and (fitting.current!=fitting.requested or fitting.workshop.wearing or fitting.workshop.looks_loading or (not selected.is_empty() and fitting.resolved_key!=selected.id))

 if focused and (focused.disabled or not focused.visible):focused=null
 for i in entries.size():UI.highlight(cards.get_child(i),i==index and not focused,i==index)
 for b:Button in [action,parts,colours,close_button]:
  UI.fit(b,254,20 if b!=close_button else 28)
  UI.highlight(b,b==focused)

func reveal_card():
 if is_visible_in_tree() and not entries.is_empty():scroll.ensure_control_visible(cards.get_child(selected_card()))

func pick(key:int):
 focused=null
 if key==fitting.requested:refresh()
 else:fitting.select(key)

func _input(event:InputEvent):
 if not is_visible_in_tree() or not fitting.active or fitting.returning or fitting.editing_parts or fitting.workshop.looks_supported:return
 if event is InputEventMouse or event is InputEventScreenTouch:return
 var next:=event.is_action_pressed("ui_right",true)
 var prev:=event.is_action_pressed("ui_left",true)
 if next or prev:
  var choices:Array[Button]=[null]
  for b:Button in [action,parts,colours,close_button]:
   if b.visible and not b.disabled:choices.append(b)
  focused=choices[posmod(choices.find(focused)+(1 if next else -1),choices.size())]
  refresh()
 elif focused and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
  if focused.visible and not focused.disabled:focused.pressed.emit()
 else:return
 get_viewport().set_input_as_handled()

func action_hints(gamepad:bool)->Array:
 var rows:Array=[["grid",UI.t("Outfit","pilot")]]
 if focused:rows.append(["interact",close_button.tooltip_text if focused==close_button else focused.text])
 elif not action.disabled:rows.append(["interact",action.text])
 if parts.visible and not parts.disabled:rows.append(["decorate",parts.text])
 if colours.visible and not colours.disabled:rows.append(["pick_item",UI.t("Colours","pilot")])
 if gamepad:rows.append(["turn",UI.t("Turn")])
 rows.append(["cancel_ship",UI.t("Leave","payday")])
 return rows

func selected_card() -> int:
 for i in entries.size():
  if entries[i][2]==fitting.requested:return i
 return 0

func move(direction:int) -> void:
 if not entries.is_empty():
  pick(entries[posmod(selected_card()+direction,entries.size())][2])

func editable() -> Dictionary:
 if fitting.requested!=0:return fitting.selected_look(fitting.requested)
 if is_instance_valid(fitting.workshop):
  for row in fitting.workshop.saved_looks:
   if row.worn:return row
 return {}

func open_parts() -> void:
 if parts.visible and not parts.disabled:pieces_requested.emit(editable())

func activate() -> void:
 if fitting.returning or action.disabled:return
 var row:Dictionary=fitting.selected_look(fitting.requested)
 if row.is_empty() and not editable().is_empty():pieces_requested.emit(editable())
 elif row.is_empty():appearance_requested.emit()
 else:fitting.workshop.wear_look(row)
