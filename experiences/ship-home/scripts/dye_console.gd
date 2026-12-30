# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
signal wardrobe_requested
const Deck=preload("res://scripts/world_paper.gd")
const UI=preload("activity_paper.gd")
const Garment=preload("res://scripts/fitting_garment.gd")
var workshop
var dye_online:Callable
var fitting
var garment_index:=0
var channel_index:=0
var color_index:=0
var cursor:=0
var chosen_id:=""
var choice_key:=""
var preferred_color:=""
var channel_names:Array=[]
var colors:Array=[]
var buttons:Array[Button]=[]
var note:=Label.new()
const COLUMNS=4
var grid:=GridContainer.new()
var scroll:=ScrollContainer.new()
var heading:=Label.new()
var arrows:Array[Button]=[]
var color_title:=Label.new()
var swatches:Array[Button]=[]
var revealed:=-1
var scope:=""
var entry_index:=0
var entry_id:=""
var open_next_page:=false
var requested_page:=""
var outfit_ids:Array[String]=[]

func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
 offset_left=-472;offset_right=-24;offset_top=-310;offset_bottom=284
 Deck.panel(self)
 var column:=VBoxContainer.new();column.add_theme_constant_override("separation",8);add_child(column)
 heading.add_theme_font_size_override("font_size",28);column.add_child(heading);Deck.heading(heading,"paint",Deck.TONES[2])
 for i in 5:
  if i==2:
   buttons.append(null)
   color_title.add_theme_color_override("font_color",Deck.HEAD)
   color_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
   column.add_child(color_title);grid.columns=COLUMNS
   scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
   scroll.size_flags_vertical=SIZE_EXPAND_FILL;scroll.custom_minimum_size.y=109
   grid.size_flags_horizontal=SIZE_EXPAND_FILL
   grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",7)
   column.add_child(scroll);scroll.add_child(grid)
  else:
   var b:=Button.new();buttons.append(b)
   b.custom_minimum_size.y=48;b.focus_mode=FOCUS_NONE;b.size_flags_horizontal=SIZE_EXPAND_FILL
   Deck.button(b,["wardrobe","paint","","assigned","back"][i])
   if i<2:
    var line:=HBoxContainer.new();column.add_child(line)
    arrow(line,i,-1);line.add_child(b);arrow(line,i,1)
   else:column.add_child(b)
   b.pressed.connect(choose.bind(i))
 note.add_theme_color_override("font_color",Deck.MUTED)
 note.add_theme_font_size_override("font_size",17)
 note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(note)
 hide()

func arrow(line:HBoxContainer,row:int,direction:int):
 var b:=Button.new();b.focus_mode=FOCUS_NONE;b.custom_minimum_size=Vector2(47,48)
 Deck.button(b,"back" if direction<0 else "next",Deck.HEAD,8)
 line.add_child(b);arrows.append(b)
 b.pressed.connect(func():cursor=row;step(row,direction))

func open(color_id:String="") -> void:
 if dye_online.is_valid() and not dye_online.call():return
 Deck.stationery(self,19)
 heading.text=UI.t("Colour studio");heading.add_theme_font_override("font",Deck.face(950))
 for i in arrows.size():
  arrows[i].accessibility_name=UI.t("Previous" if i%2==0 else "Next")+" · "+UI.t("Garment" if i<2 else "Channel")
 scroll.scroll_vertical=0;revealed=-1
 preferred_color=color_id
 entry_index=fitting.requested
 entry_id=fitting.selected_id;open_next_page=false;requested_page=""
 scope=Garment.STYLES[entry_index-1] if entry_index>0 and entry_index<=Garment.STYLES.size() else ""
 garment_index=0;channel_index=0;color_index=0;cursor=0;chosen_id="";choice_key=""
 var look:Dictionary=fitting.selected_look(entry_index)
 if look.is_empty():
  for row in workshop.saved_looks:
   if row.worn:
    look=row;break
 var appearance:Dictionary=look.get("recipe",fitting.live_descriptor.get("recipe",{})).get("appearance",{})
 var equipment:Dictionary=appearance.get("equipment",{})
 outfit_ids.clear()
 for slot in ["top","bottom","shoes","headwear"]:
  var id:=str(equipment.get(slot,{}).get("id",""))
  if not id.is_empty() and (scope.is_empty() or str(appearance.get(slot,"")).begins_with(scope+".")):
   outfit_ids.append(id)
 if not outfit_ids.is_empty():chosen_id=outfit_ids[0]
 if not scope.is_empty():
  for slot in Garment.SLOTS:
   var id:=str(fitting.selected_pieces.get(scope+"."+slot.to_lower(),""))
   if not id.is_empty():
    chosen_id=id;break
 workshop.retry_on_open=true
 show();workshop.refresh_workshop();refresh()

func close(resume_wardrobe:=true) -> void:
 hide()
 fitting.restore_colors()
 if not entry_id.is_empty():
  entry_index=0
  var saved:Array=fitting.saved_rows()
  for i in saved.size():
   if saved[i].id==entry_id:entry_index=fitting.LOOKS.size()+i;break
 fitting.select(entry_index)
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 if resume_wardrobe and fitting.active and not fitting.returning and workshop.looks_supported:
  fitting.select(0);fitting.change()
  wardrobe_requested.emit()

func pieces() -> Array:
 if scope.is_empty():return workshop.garments
 return workshop.garments.filter(func(piece):return str(piece.sku).get_slice(".",0)==scope)

func garment() -> Dictionary:
 var rows:=pieces()
 if garment_index<0 or garment_index>=rows.size():return {}
 var item:Dictionary=rows[garment_index]
 return item if chosen_id.is_empty() or item.id==chosen_id else {}

func pick_swatch(index:int) -> void:
 if index<0 or index>=colors.size():return
 preferred_color=""
 color_index=index;cursor=2;workshop.notice="";refresh()

func show_swatches(palette:Dictionary) -> void:
 while swatches.size()>colors.size():
  var old:Button=swatches.pop_back();grid.remove_child(old);old.queue_free()
 while swatches.size()<colors.size():
  var index:=swatches.size()
  var b:=Button.new();b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size=Vector2(80,51);b.size_flags_horizontal=SIZE_EXPAND_FILL
  b.pressed.connect(pick_swatch.bind(index));grid.add_child(b);swatches.append(b)
  b.draw.connect(func():
   if index==color_index:
    # The gold focus stroke alone disappears on a saffron sample.
    var ring:=Deck.frame(Color.TRANSPARENT,Deck.DARK,0,0,10,2)
    b.draw_style_box(ring,Rect2(Vector2.ZERO,b.size).grow(-4)))
 for i in colors.size():
  var key:String=colors[i]
  var b:=swatches[i]
  var spec:Dictionary=palette.get(key,{})
  var shade:=Color.from_string(spec.get("hex","#526967"),Color.GRAY)
  var chosen:=i==color_index
  var edge:=Deck.HONEY if chosen and cursor==2 else Deck.HEAD if chosen else Deck.RULE
  var skin:=Deck.frame(shade,edge,0,0,14,4 if chosen else 1)
  b.add_theme_stylebox_override("normal",skin)
  var hover:=Deck.frame(shade,Deck.HONEY if chosen else Deck.HEAD,0,0,14,4)
  for state in ["hover","pressed","hover_pressed"]:b.add_theme_stylebox_override(state,hover)
  b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
  b.tooltip_text=UI.t(spec.get("name","Original finish"))
  b.accessibility_name=b.tooltip_text
  b.text="↺" if i==0 else ("●" if key in workshop.inventory.get("dye_block",[]) else ("✓" if key in workshop.inventory.get("palette",[]) else ""))
  var ink:=Deck.DARK if shade.get_luminance()>.36 else Deck.CREAM
  for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]:b.add_theme_color_override(state,ink)
 if cursor==2 or revealed!=color_index:reveal_swatch.call_deferred()

func reveal_swatch():
 if visible and color_index<swatches.size():
  revealed=color_index;scroll.ensure_control_visible(swatches[color_index])

func paint_preview() -> void:
 if not visible or not is_instance_valid(fitting.garment) or colors.is_empty() or channel_names.is_empty():return
 var item:=garment()
 if item.is_empty():return
 var sku:=str(item.sku).split(".")
 if fitting.current!=Garment.STYLES.find(sku[0])+1:return
 var selected:Dictionary=item.colors.duplicate()
 selected[channel_names[channel_index]]=colors[color_index]
 fitting.garment.tint(sku[1].capitalize(),selected,workshop.inventory.get("colors",{}))

func refresh() -> void:
 if not visible:return
 var rows:=pieces()
 if not chosen_id.is_empty():
  garment_index=rows.find_custom(func(piece):return piece.id==chosen_id)
 if not workshop.busy:
  var seeking:=garment_index<0 or (open_next_page and garment_index>=rows.size())
  if seeking and not workshop.next_page.is_empty() and requested_page!=workshop.next_page:
   requested_page=workshop.next_page
   workshop.more_garments();return
  if open_next_page:
   open_next_page=false
   garment_index=posmod(garment_index,rows.size()) if not rows.is_empty() else 0
  if garment_index>=0:requested_page=""
 var item:=garment()
 var palette:Dictionary=workshop.inventory.get("colors",{})
 colors=["original"];colors.append_array(palette.keys())
 color_index=colors.find(preferred_color) if preferred_color in colors else clampi(color_index,0,colors.size()-1)
 channel_names=[]
 var title:=UI.t("No printed parts")
 if not item.is_empty():
  var sku:=str(item.sku).split(".")
  var slot:=sku[1].capitalize()
  title=Garment.NAMES[sku[0]][Garment.SLOTS.find(slot)]
  var source:=str(item.sku).capitalize()
  var nameplate:=UI.t(source,"pilot")
  if nameplate!=source:title=nameplate
  if item.id in outfit_ids:title+=" · "+UI.t("In this outfit")
  elif str(item.id).is_empty():title+=" · "+UI.t("Preview")
  channel_names=Garment.channels(sku[0],slot)
  channel_index=clampi(channel_index,0,channel_names.size()-1)
  chosen_id=item.id
  if not chosen_id.is_empty():fitting.selected_pieces[item.sku]=item.id
  var identity:String=item.sku+"/"+chosen_id+"/"+str(channel_names[channel_index])
  if identity!=choice_key:
   choice_key=identity
   var swatch:String=preferred_color if preferred_color in colors else item.colors.get(channel_names[channel_index],"original")
   color_index=maxi(0,colors.find(swatch))
  fitting.select(Garment.STYLES.find(sku[0])+1)
 var key:String=colors[color_index]
 var spec:Dictionary=palette.get(key,{})
 buttons[0].text=title
 buttons[1].text=UI.t(str(channel_names[channel_index]).capitalize() if not channel_names.is_empty() else "Channel")
 color_title.text=UI.t(spec.get("name","Original finish"))
 show_swatches(palette)
 var known:bool=key in workshop.inventory.get("palette",[])
 var loaded:bool=key in workshop.inventory.get("dye_block",[])
 var held:int=workshop.units("pigment",key)
 var original:=key=="original"
 var same:bool=not item.is_empty() and item.colors.get(channel_names[channel_index],"original")==key
 buttons[3].text=UI.t("Restore original finish" if original else "Apply · 1 loaded cartridge" if loaded else "Insert cartridge")
 buttons[3].disabled=workshop.busy or item.is_empty() or same or not workshop.inventory.has("dye_block") or (not original and not loaded and held<1)
 buttons[4].text=UI.t("Close","devices")
 buttons[0].disabled=workshop.busy
 buttons[1].disabled=workshop.busy or channel_names.is_empty()
 for i in arrows.size():arrows[i].disabled=buttons[i/2].disabled
 for i in [0,1,3,4]:UI.highlight(buttons[i],i==cursor)
 if original:note.text=UI.t("Factory finish · No cartridge needed")
 else:
  color_title.text+="  ·  "+UI.t(str(spec.finish).capitalize())
  note.text=UI.t("Cartridge block: %s    Inventory: %d")%[UI.t("loaded" if loaded else "empty"),held]
  note.text+="\n"+UI.t("Colour saved in palette" if known else "Load the cartridge to add this colour to your palette")
 if same:note.text+=" · "+UI.t("Already applied")
 if not workshop.inventory.is_empty() and not workshop.inventory.has("dye_block"):note.text=UI.t("Colour changes require an updated workshop service.")
 if item.is_empty() and chosen_id.is_empty():note.text=UI.t("Print or buy a garment to see how this colour looks on it.")
 if item.is_empty() and not chosen_id.is_empty():
  buttons[0].text=UI.t("Select another garment")
  note.text=UI.t("Selected garment unavailable.")
 if workshop.busy:note.text=UI.t("Updating inventory…")
 elif not workshop.notice.is_empty():note.text+="\n"+UI.t(workshop.notice)
 elif workshop.inventory.is_empty():note.text=UI.t("Connect your account to use the colour studio.")
 for i in [0,1,3,4]:
  UI.fit(buttons[i],252 if i<2 else 351,19)
  buttons[i].tooltip_text=buttons[i].text
 paint_preview()

func step(row:int, amount:int) -> void:
 if workshop.busy:return
 workshop.notice=""
 if row==0:
  var rows:=pieces()
  var missing:=garment().is_empty()
  chosen_id="";requested_page=""
  if missing:garment_index=-1 if amount>0 else 0
  if garment_index+amount>=rows.size() and not workshop.next_page.is_empty():
   open_next_page=true;garment_index=rows.size();workshop.more_garments();return
  # Restore previous part before showing another part of the same set.
  if is_instance_valid(fitting.garment):fitting.restore_colors()
  if rows.is_empty():return
  garment_index=posmod(garment_index+amount,rows.size());channel_index=0
 elif row==1 and not channel_names.is_empty():channel_index=posmod(channel_index+amount,channel_names.size())
 elif row==2 and not colors.is_empty():
  pick_swatch(clampi(color_index+amount,0,colors.size()-1));return
 refresh()

func action_hints() -> Array:
 var actions:Array=[["vertical",UI.t("Navigate")]]
 if not workshop.busy:
  if cursor==0 and (pieces().size()>1 or (garment().is_empty() and not pieces().is_empty()) or not workshop.next_page.is_empty()):actions.append(["horizontal",UI.t("Garment")])
  elif cursor==1 and channel_names.size()>1:actions.append(["horizontal",UI.t("Channel")])
  elif cursor==2:
   if colors.size()>1:actions.append(["horizontal",UI.t("Swatch")])
   actions.append(["interact",UI.t("Choose swatch")])
  elif cursor==3 and not buttons[3].disabled:actions.append(["interact",buttons[3].text])
 actions.append(["cancel_ship",UI.t("Back","devices")])
 return actions

func choose(row:int) -> void:
 if not visible or (workshop.busy and row!=4):return
 cursor=row
 if row<2:step(row,1)
 elif row==2:cursor=3;refresh()
 elif row==4:close()
 elif not buttons[3].disabled:
  var item:=garment()
  if item.is_empty() or item.id!=chosen_id:return
  var key:String=colors[color_index]
  var owner:String=workshop.inventory.player_id
  if key!="original" and key not in workshop.inventory.dye_block:
   workshop.commit("activate",{"player_id":owner,"color":key},"load_dye")
  else:
   workshop.commit("paint",{"player_id":owner,"item":item.id,"color":key,"channel":channel_names[channel_index]},"apply_dye")

func vertical(amount:int) -> void:
 if cursor==2:
  var adjacent:=color_index+amount*COLUMNS
  if adjacent>=0 and adjacent<colors.size():
   pick_swatch(adjacent);return
  if amount>0 and color_index/COLUMNS<(colors.size()-1)/COLUMNS:
   pick_swatch(colors.size()-1);return
 cursor=posmod(cursor+amount,5);refresh()

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree() or event is InputEventMouse:return
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):close()
 elif event.is_action_pressed("ui_up",true):vertical(-1)
 elif event.is_action_pressed("ui_down",true):vertical(1)
 elif event.is_action_pressed("ui_left",true):step(cursor,-1)
 elif event.is_action_pressed("ui_right",true):step(cursor,1)
 elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):choose(cursor)
 else:return
 get_viewport().set_input_as_handled()
