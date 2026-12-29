# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/clan_space.gd"
## Only the embedded visitor uses the game's paper and pad keyboard. All
## permissions, membership, construction and stock actions stay in the plaza.
const World=preload("res://scripts/world_paper.gd")
const Nav=preload("stall_controls.gd")
const Keys=preload("res://scripts/link_keys.gd")
var prompts
var keyboard:=Keys.new()
var shade:=ColorRect.new()
var draft:=Label.new()
var edit_name:Button
var previous:={}
var revision:=0

func t(source:String)->String:return Nav.t(source)

func input_surface()->String:
 return "clan/%s/%s/%s"%[page,revision,shade.visible]

func _ready() -> void:
 shade.hide()
 super()
 World.stationery(panel,18)
 World.panel(panel,22,16)
 World.stationery(bar,17)
 World.stationery(feedback,17)
 feedback.add_theme_stylebox_override("normal",World.frame(World.CREAM,World.RULE,15,4,17,2))
 feedback.add_theme_color_override("font_color",World.DARK)
 stack.add_theme_constant_override("separation",7)
 style_controls(bar)
 setup_keys()

func setup_keys():
 layer.add_child(shade);shade.hide()
 shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 shade.color=Color(World.HEAD,.45)
 var box:=PanelContainer.new()
 shade.add_child(box)
 World.stationery(box,19);World.panel(box,18,14)
 box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 box.grow_horizontal=Control.GROW_DIRECTION_BOTH
 box.grow_vertical=Control.GROW_DIRECTION_BOTH
 var body:=VBoxContainer.new();box.add_child(body)
 body.add_child(draft);draft.clip_text=true
 draft.add_theme_stylebox_override("normal",World.frame(World.SOFT,World.RULE,15,8,16))
 body.add_child(keyboard);keyboard.custom_minimum_size=Vector2(568,185)
 keyboard.finished.connect(close_keys)
 for key in keyboard.get_children():key.pressed.connect(update_keys)

func open_keys():
 if page!="create" or not is_instance_valid(name_field):return
 keyboard.field=name_field
 shade.show();keyboard.show_keys()
 update_keys()

func update_keys():
 if not shade.visible:return
 draft.text=name_field.text

func close_keys():
 shade.hide();keyboard.hide()
 keyboard.field=null
 if page=="create" and is_instance_valid(edit_name):Nav.focus(edit_name)

func found() -> void:
 super()
 edit_name=button(stack,t("Edit name"),open_keys,"user")
 stack.move_child(edit_name,name_field.get_index()+1)

func remember():
 if page!="welcome" and clan.is_empty():return
 if page not in ["menu","roster","stores","receiver","districts","welcome","industry"]:return
 var current:=get_viewport().gui_get_focus_owner()
 if current is Button and stack.is_ancestor_of(current):
  previous[page]=current.accessibility_name if current.accessibility_name!="" else current.text

func drop_world() -> void:
 previous.clear()
 super()

func card(where:String,title:String,icon:="user") -> void:
 remember()
 if shade.visible:close_keys()
 revision+=1
 # These titles are player-supplied, even when they happen to match a verb.
 var caption:=title if where in ["menu","manage","member","confirm"] else t(title)
 if where=="roster":caption=t("Members")+"   ·   "+str(crew.size())
 super(where,caption,icon)
 var site:=t("Private space") if clan.is_empty() else t("Orbital station" if clan.terrain=="station" else "Island")
 stack.get_child(0).text=t("Clan Bazaar")+"    /    "+site
 dress.call_deferred(revision)

func focus_first() -> void:
 if not overlay.visible or shade.visible:return
 var buttons:=Nav.buttons(stack)
 var saved:String=previous.get(page,"")
 for b in buttons:
  var key:String=b.accessibility_name if b.accessibility_name!="" else b.text
  if saved!="" and key==saved:Nav.focus(b);return
 if not buttons.is_empty():Nav.focus(buttons[0])

func dress(stamp:int):
 if stamp!=revision or not overlay.visible:return
 style_controls(stack)
 if page=="districts":
  for child in stack.get_children():
   if child is Control and child.get_class()=="Control" and child.get_child_count()==4:
    child.draw.connect(territory.bind(child));child.queue_redraw()
 if page=="amount":
  for b in Nav.buttons(stack):
   if b!=storage.submit:b.pressed.connect(update_amount)
  update_amount()
 if not locked:focus_first()

func update_amount():
 if page!="amount" or not is_instance_valid(storage.submit):return
 storage.submit.text=t("Donate %d to clan" if storage.source=="donate" else "Produce %d")%storage.units

func ink(old:Color)->Color:
 if old in [World.ROSE,World.GOLD,World.HEAD,World.MUTED,World.TONES[2]]:return old
 if old==Deck.ROSE:return World.ROSE
 if old==Deck.GOLD:return World.GOLD
 if old==Deck.LILAC:return World.TONES[2]
 if old==Deck.AQUA:return World.HEAD
 if old==Deck.MUTED:return World.MUTED
 return World.DARK

func style_controls(root:Control):
 for c in root.find_children("*","Control",true,false):
  var mark:Array=c.get_meta("deck_mark",[])
  if c is Button:
   var tone:=ink(mark[1]) if not mark.is_empty() else World.HEAD
   if not c.text.is_empty() and c!=presence:c.text=t(c.text)
   World.button(c,mark[0] if not mark.is_empty() else "",tone,8)
   c.custom_minimum_size.y=maxf(42,c.custom_minimum_size.y)
   if page!="build":c.add_theme_font_size_override("font_size",17)
  elif c is Label:
   var tone:=ink(c.get_theme_color("font_color"))
   if c.get_parent()==stack:c.add_theme_font_size_override("font_size",maxi(16,c.get_theme_font_size("font_size")))
   c.add_theme_color_override("font_color",tone)
   if not mark.is_empty():
    if c.get_parent() is Button:
     c.add_theme_stylebox_override("normal",World.frame(World.CREAM,World.RULE,36,5,17))
    World.mark(c,mark[0],ink(mark[1]),mark[2],mark[3])
   # The roster and member headings can include arbitrary personal names.
   if c.get_parent()!=stack or c.get_index()>1:
    if page=="roster" and c.get_parent()!=stack:
     # Preserve member names, which are the first line in each tile.
     if c.get_index()==1:c.text=t(c.text)
    elif page!="retry":c.text=t(c.text)
  elif c is LineEdit:
   c.add_theme_font_override("font",World.face())
   c.custom_minimum_size.y=44
  elif c is ProgressBar:World.meter(c)
  elif c is ScrollContainer:c.follow_focus=true
  elif not mark.is_empty():World.mark(c,mark[0],ink(mark[1]),mark[2],mark[3])

# Keep the plaza's actual site controls, hit targets and bridge directions.
func territory(map:Control):
 var hub:=map.size*.5
 var here:=current_slot()
 map.draw_rect(Rect2(Vector2.ZERO,map.size),World.CREAM)
 World.card(map,Rect2(Vector2.ZERO,map.size),World.FERN,21,false)
 for i in 4:
  var end:Vector2=map.get_child(i).get_rect().get_center()
  if plan.sites[i]:map.draw_line(hub,end,World.SEA,5,true)
  else:map.draw_dashed_line(hub,end,World.MUTED,2,6)
 map.draw_circle(hub,48,World.CREAM)
 map.draw_circle(hub,48,World.SEA,false,3,true)
 World.Icons.draw(map,clan.terrain,hub-Vector2(0,11),34,World.HEAD)
 World.print_at(map,hub+Vector2(-44,26),t("Plaza"),88,16,World.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
 var pin:Vector2=hub+Vector2(40,-33) if here<0 else map.get_child(here).position+Vector2(8,0)
 map.draw_circle(pin,9,World.HEAD)
 map.draw_circle(pin,6,World.HONEY)

func tell(txt:="") -> void:
 super(t(txt))

func build(slot:=-1,job:="") -> void:
 remember()
 super(slot,job)
 if not editor or editor.draw.is_connected(builder_help):return
 World.stationery(editor,17)
 for box in editor.find_children("*","PanelContainer",true,false):World.panel(box,12,8)
 style_controls(editor)
 editor.draw.connect(builder_help,CONNECT_DEFERRED)

func builder_help():
 if not editor or not prompts:return
 editor.note.modulate=Color.WHITE
 editor.note.add_theme_color_override("font_color",World.ROSE if editor.issue!="" else World.DARK)
 if editor.issue!="":return
 var keys:Array=[prompts.glyph("tab_pair"),prompts.button_name(JOY_BUTTON_X),prompts.button_name(JOY_BUTTON_Y),prompts.menu_key(true)] if prompts.gamepad else ["Q / E","R","F","Enter"]
 editor.note.text=t("%s Browse   ·   %s Turn   ·   %s Move   ·   %s Place")%keys

func walk() -> void:
 remember()
 super()

func receive(op:String,data:Dictionary) -> void:
 var stamp:=revision
 super(op,data)
 # In-place stock updates also restore the SDK's dark-theme label colours.
 if revision==stamp and page in ["research","stores","industry","amount"]:style_controls(stack)

func _input(event:InputEvent) -> void:
 if shade.visible:
  if event is InputEventJoypadButton or event is InputEventKey:
   keyboard.handle(event)
   if shade.visible:update_keys()
   get_viewport().set_input_as_handled()
  return
 if not locked and not closing and page=="create" and event is InputEventJoypadButton and event.is_action_pressed("ui_accept") and name_field.has_focus():
  open_keys();get_viewport().set_input_as_handled();return
 super(event)
