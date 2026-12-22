# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
signal wardrobe_requested
const Deck=preload("res://addons/avatar/deck_ui.gd")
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
var color_title:=Label.new()
var swatches:Array[Button]=[]
var scope:=""
var entry_index:=0
var entry_id:=""
var open_next_page:=false
var requested_page:=""
var outfit_ids:Array[String]=[]

func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
 offset_left=-393;offset_right=-24;offset_top=-244;offset_bottom=244
 Deck.panel(self)
 var column:=VBoxContainer.new();column.add_theme_constant_override("separation",7);add_child(column)
 var heading:=Label.new();heading.text="Colour studio";heading.add_theme_font_size_override("font_size",29);column.add_child(heading);Deck.heading(heading,"paint",Deck.LILAC)
 for i in 5:
  if i==2:
   buttons.append(null)
   column.add_child(color_title);grid.columns=COLUMNS;column.add_child(grid)
  else:
   var button:=Button.new();button.custom_minimum_size.y=42;button.focus_mode=Control.FOCUS_NONE;buttons.append(button);Deck.button(button,["wardrobe","paint","","assigned","back"][i])
   column.add_child(button);button.pressed.connect(choose.bind(i))
 note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(note)
 hide()

func open(color_id:String="") -> void:
 if dye_online.is_valid() and not dye_online.call():return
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
 preferred_color=""
 color_index=index;cursor=2;workshop.notice="";refresh()

func show_swatches(palette:Dictionary) -> void:
 while swatches.size()>colors.size():
  var old:Button=swatches.pop_back();grid.remove_child(old);old.queue_free()
 while swatches.size()<colors.size():
  var index:=swatches.size()
  var b:=Button.new();b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size=Vector2(72,45)
  b.pressed.connect(pick_swatch.bind(index));grid.add_child(b);swatches.append(b)
 for i in colors.size():
  var key:String=colors[i]
  var b:=swatches[i]
  var spec:Dictionary=palette.get(key,{})
  var skin:=StyleBoxFlat.new();skin.bg_color=Color.from_string(spec.get("hex","#526967"),Color.GRAY)
  skin.set_corner_radius_all(5)
  skin.set_border_width_all(4 if i==color_index else 1)
  skin.border_color=Color("#ffe39d") if i==color_index and cursor==2 else (Color.WHITE if i==color_index else Color("#77918c"))
  for state in ["normal","hover","pressed"]:b.add_theme_stylebox_override(state,skin)
  b.tooltip_text=spec.get("name","Original finish")
  b.text="↺" if i==0 else ("●" if key in workshop.inventory.get("dye_block",[]) else ("✓" if key in workshop.inventory.get("palette",[]) else ""))
  b.add_theme_color_override("font_color",Color("#183537") if skin.bg_color.get_luminance()>0.36 else Color.WHITE)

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
 var title:="No printed parts"
 if not item.is_empty():
  var sku:=str(item.sku).split(".")
  var slot:=sku[1].capitalize()
  title=Garment.NAMES[sku[0]][Garment.SLOTS.find(slot)]
  if item.id in outfit_ids:title+=" · In this outfit"
  elif str(item.id).is_empty():title+=" · Preview"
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
 buttons[0].text="‹  "+title+"  ›"
 buttons[1].text="‹  "+(str(channel_names[channel_index]).capitalize() if not channel_names.is_empty() else "Channel")+"  ›"
 color_title.text=str(spec.get("name","Original finish"))
 show_swatches(palette)
 var known:bool=key in workshop.inventory.get("palette",[])
 var loaded:bool=key in workshop.inventory.get("dye_block",[])
 var held:int=workshop.units("pigment",key)
 var original:=key=="original"
 var same:bool=not item.is_empty() and item.colors.get(channel_names[channel_index],"original")==key
 buttons[3].text="Restore original finish" if original else ("Apply · 1 loaded cartridge" if loaded else "Insert cartridge")
 buttons[3].disabled=workshop.busy or item.is_empty() or same or not workshop.inventory.has("dye_block") or (not original and not loaded and held<1)
 buttons[4].text="Close"
 for i in [0,1,3,4]:Deck.selection(buttons[i],i==cursor)
 if original:note.text="Factory finish · No cartridge needed"
 else:
  color_title.text+="  ·  "+str(spec.finish).capitalize()
  note.text="Cartridge block: %s    Inventory: %d"%["loaded" if loaded else "empty",held]
  note.text+="\n"+("Colour saved in palette" if known else "Inserting a cartridge unlocks this colour")
 if same:note.text+=" · Already applied"
 if not workshop.inventory.is_empty() and not workshop.inventory.has("dye_block"):note.text="Colour changes require an updated workshop service."
 if item.is_empty() and chosen_id.is_empty():note.text="Print or buy a garment to try this colour."
 if item.is_empty() and not chosen_id.is_empty():
  buttons[0].text="‹  Select another garment  ›"
  note.text="Selected garment unavailable."
 if workshop.busy:note.text="Updating inventory…"
 elif not workshop.notice.is_empty():note.text+="\n"+workshop.notice
 elif workshop.inventory.is_empty():note.text="Connect your account to use the colour studio."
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
 var actions:Array=[["vertical","Navigate"]]
 if not workshop.busy:
  if cursor==0 and (pieces().size()>1 or (garment().is_empty() and not pieces().is_empty()) or not workshop.next_page.is_empty()):actions.append(["horizontal","Garment"])
  elif cursor==1 and channel_names.size()>1:actions.append(["horizontal","Channel"])
  elif cursor==2:
   if colors.size()>1:actions.append(["horizontal","Swatch"])
   actions.append(["interact","Choose swatch"])
  elif cursor==3 and not buttons[3].disabled:actions.append(["interact",buttons[3].text])
 actions.append(["cancel_ship","Back"])
 return actions

func choose(row:int) -> void:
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
