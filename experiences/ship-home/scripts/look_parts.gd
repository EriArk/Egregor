# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
const FlightSet=preload("res://addons/avatar/items/pressure_outfit.gd")
const SUITS={"eva-dawn":preload("res://assets/eva-dawn.png"),"eva-tide":preload("res://assets/eva-tide.png")}
const SETS=6
const Deck=preload("res://scripts/world_paper.gd")
const UI=preload("activity_paper.gd")
const L=preload("res://scripts/game_language.gd")
const SET_TITLES={
 "racing-suit":"Circuit","rose-racing-suit":"Rose circuit","sundress":"Sundress",
 "reef-suit":"Reef suit","reef-set":"Reef duo","aloha-shorts":"Aloha","sunset-shorts":"Sunset"}
var localized:=false
var language:=""
# Outfits share the top recipe channel. Only the catalogue view is split.
const FIELDS=["top","bottom","shoes","headwear","socks","gloves","top"]
const FULL=["sundress","racing-suit","rose-racing-suit","reef-suit","aloha-shorts","sunset-shorts"]
const LABELS=["Top","Bottom","Shoes","Headwear","Socks","Gloves","Sets"]
var fitting
var client
var look:Dictionary
var field:=0
var item:=0
var options:Array=[]
var ticket:=0
var waiting_for_looks:=false
var wanted:=""
var displayed:=""
var title:=Label.new()
var status:=Label.new()
var categories:Array[Button]=[]
var page_label:=Label.new()
var previous:=Button.new()
var more:=Button.new()
var dye_online:Callable
var colours:=Button.new()
var back:=Button.new()
signal colours_requested
const EXAMPLES=["everyday-tee","denim-breeches","canvas-shoes","golf-cap","crew-socks","racing-gloves","racing-suit"]
const PAGE:=9
const ICONS=["aloha-shorts", "ankle-socks", "base-shorts", "botanist.boots", "botanist.bottom", "botanist.hat", "botanist.top", "canvas-shoes", "captain.boots", "captain.bottom", "captain.hat", "captain.top", "crew-socks", "denim-breeches", "denim-breeches-womens", "everyday-tee", "golf-cap", "golf-shoes-classic", "golf-shoes-sport", "golf-shorts", "golf-visor", "mage.boots", "mage.bottom", "mage.hat", "mage.top", "merchant.boots", "merchant.bottom", "merchant.hat", "merchant.top", "pleated-skirt", "polar.boots", "polar.bottom", "polar.hat", "polar.top", "polo-short-sleeve", "polo-sleeveless", "racing-boots", "racing-gloves", "racing-helmet", "racing-jacket", "racing-suit", "racing-trousers", "reef-set", "reef-shorts", "reef-suit", "reef-top", "rose-racing-boots", "rose-racing-gloves", "rose-racing-helmet", "rose-racing-jacket", "rose-racing-suit", "rose-racing-trousers", "sandals", "sundress", "sundress-skirt", "sundress-top", "sunset-shorts", "tank", "traveller.boots", "traveller.bottom", "traveller.hat", "traveller.top"]
const PIECES=preload("res://assets/wardrobe-pieces.webp")
var tiles:=GridContainer.new()
var tile_buttons:Array[Button]=[]
var apply:=Button.new()
var debounce:=Timer.new()
# Category rail, item grid, footer and (only on long lists) page controls.
var cursor:=0
var footer_button:Button
var page_direction:=1
var resume:={}
var resume_item:=""
var saving:=false

func _text(source:String,domain:="wardrobe") -> String:
 return L.t(source,domain) if localized else source

func _notice(reason:String,fallback:="Wardrobe unavailable") -> String:
 if reason.is_empty():return _text(fallback)
 if not localized:return reason.replace("_"," ").capitalize()
 var source:=reason.left(1).to_upper()+reason.substr(1).to_lower().replace("_"," ")
 var label:=_text(source)
 return _text(fallback) if label==source else label

func _look_name(row:Dictionary) -> String:
 if row.get("id")=="current" and row.name=="Everyday":return _text("Everyday")
 return row.name

func _piece_name(option:Dictionary,sku:String) -> String:
 # Translate the catalogue SKU, never a player's saved name or item ID.
 if not localized or option.has("saved"):return option.name
 if sku in FlightSet.IDS:return _text(option.name,"pilot")
 if sku in SET_TITLES:return _text(SET_TITLES[sku],"pilot")
 if sku!="none" and sku not in ICONS:return option.name
 var key:=sku.replace("-"," ").capitalize()
 return _text(key,"wardrobe" if sku.ends_with("-gloves") else "pilot")

func _fit_label(button:Button,width:int,size_px:int) -> void:
 # expand_icon uses only the space left by the caption. Reserve the
 # original icon area even for longer category names on a handheld.
 var font:=button.get_theme_font("font")
 while size_px>14 and font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x>width:
  size_px-=1
 button.add_theme_font_size_override("font_size",size_px)

func _refresh_language() -> void:
 # Game settings can change after boarding. Refresh between visits without
 # rebuilding the controls or changing the selected appearance.
 var next:=L.current() if ProjectSettings.get_setting("application/egregore/desktop",false) else "en"
 if language==next:return
 language=next;localized=language!="en"
 Deck.stationery(self,18)
 title.add_theme_font_override("font",Deck.face(950))
 for b:Button in [previous,more,back,colours,apply]:b.add_theme_font_override("font",Deck.face())
 previous.tooltip_text=UI.t("Previous page");more.tooltip_text=UI.t("Next page")
 previous.accessibility_name=previous.tooltip_text;more.accessibility_name=more.tooltip_text
 for i in categories.size():
  var b:=categories[i]
  b.text=_text(LABELS[i],"wardrobe" if FIELDS[i]=="gloves" else "pilot")
  b.add_theme_font_override("font",Deck.face())
  _fit_label(b,109,18)
 for button in tile_buttons:button.add_theme_font_override("font",Deck.face())
 back.text=_text("Done")

func _ready() -> void:
 debounce.one_shot=true;debounce.wait_time=0.12;add_child(debounce);debounce.timeout.connect(request_preview)
 set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
 offset_left=-708;offset_right=-26;offset_top=-308;offset_bottom=280
 Deck.panel(self,17,16)
 var column:=VBoxContainer.new();add_child(column);column.add_theme_constant_override("separation",10)
 var header:=HBoxContainer.new();column.add_child(header)
 title.add_theme_font_size_override("font_size",24);title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title);Deck.heading(title,"wardrobe")
 for b in [previous,more]:
  b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size=Vector2(48,44);header.add_child(b)
  Deck.button(b,"back" if b==previous else "next",Deck.AQUA,9)
  b.pressed.connect(page.bind(-1 if b==previous else 1))
 header.add_child(page_label);header.move_child(page_label,2)
 var body:=HBoxContainer.new();body.add_theme_constant_override("separation",12)
 column.add_child(body);body.size_flags_vertical=Control.SIZE_EXPAND_FILL
 var rail:=VBoxContainer.new();body.add_child(rail)
 for i in FIELDS.size():
  var b:=Button.new();b.focus_mode=Control.FOCUS_NONE
  b.custom_minimum_size=Vector2(168,48);b.size_flags_vertical=Control.SIZE_EXPAND_FILL
  b.icon=icon_for(EXAMPLES[i]);b.expand_icon=true;b.add_theme_constant_override("icon_max_width",35)
  b.pressed.connect(category.bind(i));rail.add_child(b);categories.append(b);Deck.button(b,"",Deck.HEAD,8)
 rail.move_child(categories[SETS],0)
 tiles.columns=3;tiles.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 tiles.add_theme_constant_override("h_separation",7);tiles.add_theme_constant_override("v_separation",7);body.add_child(tiles)
 for n in PAGE:
  var button:=Button.new()
  button.focus_mode=Control.FOCUS_NONE;button.expand_icon=true;button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
  button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;button.custom_minimum_size=Vector2(144,116)
  button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  button.add_theme_font_size_override("font_size",14);button.pressed.connect(choose_tile.bind(n))
  Deck.button(button,"",Deck.AQUA,5);tiles.add_child(button);tile_buttons.append(button)
 status.add_theme_color_override("font_color",Deck.MUTED)
 status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;column.add_child(status)
 var footer:=HBoxContainer.new();column.add_child(footer)
 back.pressed.connect(done);Deck.button(back,"back")
 colours.pressed.connect(open_colours);Deck.button(colours,"paint",Deck.TONES[2])
 Deck.button(apply,"assigned")
 for b in [back,colours,apply]:
  b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=49;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;footer.add_child(b)
 apply.pressed.connect(save)
 _refresh_language()
 hide()

static func icon_for(sku:String) -> Texture2D:
 if sku in SUITS:return SUITS[sku]
 var index:=ICONS.find(sku)
 if index<0:return null
 var region:=AtlasTexture.new();region.atlas=PIECES
 region.region=Rect2((index%6)*96,floori(index/6.)*96,96,96)
 return region

func category(index:int) -> void:
 if saving or look.is_empty():return
 cursor=1
 if field!=index:field=index;resume_item="";load_field()
 else:refresh()

func page(direction:int) -> void:
 if saving or options.size()<=PAGE:return
 cursor=1;item=clampi(item-item%PAGE+PAGE*direction,0,options.size()-1);preview()

func open_colours() -> void:
 if saving or client.wearing or client.garments.is_empty() or (dye_online.is_valid() and not dye_online.call()):return
 # Only the same booth visit may resume this selection. No inventory copies.
 resume={"visit":fitting.visit,"owner":client.profile_id,"look":look.get("id",""),"field":field,
  "piece":str(options[item].id) if not options.is_empty() else ""}
 close();colours_requested.emit()

func begin() -> void:
 if not fitting.active or fitting.returning:return
 _refresh_language()
 # Own the entire visit, including the first server round trip.
 waiting_for_looks=true;saving=false;cursor=1;field=SETS;resume_item=""
 if resume.get("visit",-1)!=fitting.visit or resume.get("owner","")!=client.profile_id:resume.clear()
 options=[];look={};item=0;wanted="";displayed=""
 fitting.editing_parts=true;fitting.camera.h_offset=.73
 title.text=_text("Wardrobe");status.text=_text("Loading wardrobe…");show();refresh()
 sync()

func done() -> void:
 if saving or client.wearing:return
 close()
 fitting.leave()

func open(row:Dictionary) -> void:
 if row.is_empty() or fitting.returning:return
 _refresh_language()
 waiting_for_looks=false
 look=row;field=SETS if row.get("worn",false) else 0;cursor=1;saving=false;title.text=_look_name(row);show()
 if not resume.is_empty() and resume.visit==fitting.visit and resume.owner==client.profile_id and resume.look==row.get("id",""):
  field=resume.field;resume_item=resume.piece
 resume.clear()
 fitting.camera.h_offset=.73
 fitting.editing_parts=true;load_field()

func load_field() -> void:
 fitting.loading_piece=true
 debounce.stop()
 options=[];item=0;wanted="";displayed="";ticket+=1;status.text=_text("Loading pieces…")
 client.get_parts(look,FIELDS[field],ticket);refresh()

func receive(id:int,items:Array,error:String) -> void:
 if not visible or ticket!=id:return
 options=items;item=0
 if FIELDS[field]=="top":
  var sets:=field==SETS
  options=items.filter(func(entry):return (entry.id in FULL or entry.id=="reef-set")==sets)
  if sets and look.get("worn",false):
   for i in FlightSet.IDS.size():
    options.insert(i,{"id":FlightSet.IDS[i],"name":"EVA · "+FlightSet.Kit.STYLES[i],"recipe":look.recipe})
   for saved in fitting.saved_rows():
    options.append({"id":"look/"+str(saved.id),"name":saved.name,"recipe":saved.recipe,"saved":saved})
 if options.is_empty():
  resume_item=""
  fitting.loading_piece=false
  status.text=_text("No pieces available") if error.is_empty() else _notice(error)
  refresh();return
 for i in options.size():
  if options[i].id==equipped_piece():item=i;break
 if not resume_item.is_empty():
  var restored:=options.find_custom(func(option):return option.id==resume_item)
  resume_item=""
  if restored>=0:item=restored
 if field==SETS and fitting.equipped_set=="" and options[item].id in FlightSet.IDS:
  # Opening Sets must leave a new pilot in their everyday clothes.
  fitting.restore_avatar();fitting.show_set("")
  fitting.loading_piece=false;status.text=_text("Select a set to wear it");refresh();return
 if field==SETS and options[item].id in FlightSet.IDS:
  preview();return
 if look.get("worn",false) and options[item].id==equipped_piece() and not fitting.preview_installed:
  fitting.show_set("")
  fitting.loading_piece=false;status.text=_text("Equipped");refresh()
 else:preview()

func equipped_piece() -> String:
 if field==SETS and look.get("worn",false) and fitting.equipped_set!="":return fitting.equipped_set
 var appearance:Dictionary=look.recipe.appearance
 if FIELDS[field]=="bottom" and appearance.get("top") in FULL:return ""
 if field==FIELDS.size()-1 and appearance.get("top")=="reef-top" and appearance.get("bottom")=="reef-shorts":return "reef-set"
 if FIELDS[field]=="gloves" and not appearance.has("gloves"):
  return appearance.top.replace("-suit","-gloves") if appearance.get("top") in ["racing-suit","rose-racing-suit"] else "none"
 return appearance.get("equipment",{}).get(FIELDS[field],{}).get("id",appearance.get(FIELDS[field],""))

func preview() -> void:
 fitting.loading_piece=true
 wanted="part/%d/%d"%[ticket,item];displayed=""
 if options[item].id in FlightSet.IDS:
  debounce.stop()
  fitting.restore_avatar()
  fitting.loading_piece=false
  if fitting.show_set(options[item].id):
   displayed=wanted
   status.text=_text("Full suit   ·   Helmet, gloves and boots")
  else:status.text=_text("Preview unavailable")
  refresh();return
 status.text=_text("Previewing…");refresh();debounce.start()

func request_preview() -> void:
 if visible and not options.is_empty() and options[item].id not in FlightSet.IDS and debounce.is_stopped() and not wanted.is_empty() and client.resolving_key.is_empty():
  if not client.resolve_recipe(options[item].recipe,wanted):failed(wanted,"Preview unavailable")

func resolved(key:String,descriptor:Dictionary) -> void:
 if not visible:return
 if key!=wanted:request_preview();return
 var selected:=func():return visible and fitting.active and not fitting.returning and key==wanted
 var ok:bool=await fitting.install_preview(descriptor,selected)
 if not selected.call():return
 fitting.loading_piece=false
 if ok:
  displayed=key;status.text=""
 else:status.text=_text("Preview unavailable")
 refresh()

func failed(key:String,error:String) -> void:
 if not visible:return
 if key!=wanted:request_preview();return
 fitting.loading_piece=false
 status.text=_notice(error,"Preview unavailable");refresh()

func step(row:int,direction:int) -> void:
 if saving or look.is_empty():return
 cursor=row
 if row==0:field=posmod(field+direction,FIELDS.size());load_field()
 elif row==1 and not options.is_empty():item=posmod(item+direction,options.size());preview()
 else:refresh()

func refresh() -> void:
 var pages:=maxi(1,ceili(options.size()/float(PAGE)))
 var current:=floori(item/float(PAGE))
 page_label.text="  %d / %d  "%[current+1,pages] if pages>1 else _text("%d items")%options.size()
 previous.visible=pages>1;more.visible=pages>1
 previous.disabled=saving or current==0;more.disabled=saving or current+1>=pages
 colours.visible=not client.garments.is_empty()
 var offline:bool=dye_online.is_valid() and not dye_online.call()
 colours.disabled=offline or saving or client.wearing
 colours.text=_text("Dyes offline" if offline else "Dyes")
 back.disabled=saving or client.wearing
 if cursor==3:
  if pages==1:cursor=1
  elif previous.disabled:page_direction=1
  elif more.disabled:page_direction=-1
 UI.highlight(previous,cursor==3 and page_direction<0)
 UI.highlight(more,cursor==3 and page_direction>0)
 for i in categories.size():
  categories[i].disabled=saving or look.is_empty()
  UI.highlight(categories[i],i==field and (cursor==0 or (cursor==1 and options.is_empty())),i==field)
 for n in tile_buttons.size():
  var button:=tile_buttons[n]
  var index:=item-item%PAGE+n
  # Keep the grid stable for categories with fewer than three items.
  button.disabled=saving or index>=options.size()
  button.modulate.a=0.0 if index>=options.size() else 1.0
  if index>=options.size():button.tooltip_text="";continue
  var option:Dictionary=options[index]
  var sku:String=option.recipe.get("appearance",{}).get(FIELDS[field],option.id)
  if option.id=="reef-set" or option.id in FlightSet.IDS:sku=option.id
  if button.get_meta("sku","")!=sku:
   button.set_meta("sku",sku);button.icon=icon_for(sku)
  var caption:=_piece_name(option,sku)
  if button.text!=caption:
   button.text=caption
   _fit_label(button,133,16)
  button.tooltip_text=caption
  UI.highlight(button,index==item and cursor==1,index==item)

 apply.text=_text("Equipped" if not options.is_empty() and options[item].id==equipped_piece() else "Wear")
 apply.disabled=saving or client.wearing or client.looks_loading or options.is_empty() or options[item].id==equipped_piece() or options[item].recipe==look.recipe

 if not options.is_empty() and options[item].id in FlightSet.IDS:
  apply.text=_text("Take off" if options[item].id==equipped_piece() else "Wear set")
  apply.disabled=saving or client.wearing or client.looks_loading
 if cursor==2 and (not footer_button or not footer_button.visible or footer_button.disabled):footer_button=back
 for b:Button in [back,colours,apply]:
  UI.fit(b,150,19)
  UI.highlight(b,cursor==2 and b==footer_button)

func choose_tile(n:int) -> void:
 if saving or item-item%PAGE+n>=options.size():return
 cursor=1;item=item-item%PAGE+n;refresh();save()

func vertical(direction:int) -> void:
 if saving:return
 if cursor==0 and not look.is_empty():
  category(posmod(field+direction,FIELDS.size()));cursor=0
 elif cursor==2:
  cursor=1
 elif cursor==3:
  cursor=0 if direction<0 else 1
 elif item%PAGE+direction*3>=0 and item+direction*3<options.size():
  item+=direction*3;preview();return
 elif direction>0 and item/3<(options.size()-1)/3:
  item=options.size()-1;preview();return
 elif direction<0 and not look.is_empty():
  cursor=3 if previous.visible or more.visible else 0
 else:
  cursor=2;footer_button=apply if not apply.disabled else back
 refresh()

func horizontal(direction:int) -> void:
 if saving:return
 if cursor==2:
  var actions:Array[Button]=[back]
  if colours.visible and not colours.disabled:actions.append(colours)
  if not apply.disabled:actions.append(apply)
  footer_button=actions[posmod(actions.find(footer_button)+direction,actions.size())]
 elif cursor==3:page_direction=direction
 elif cursor==0:cursor=1
 else:step(1,direction);return
 refresh()

func confirm() -> void:
 if saving:return
 if cursor==0:cursor=1;refresh()
 elif cursor==3:page(page_direction)
 elif cursor==2 and footer_button==back:done()
 elif cursor==2 and footer_button==colours:open_colours()
 else:save()

func action_hints() -> Array:
 var actions:Array=[["tab_pair",_text("Category")],["grid",_text("Browse")]]
 if cursor==2 and footer_button and not footer_button.disabled:actions.append(["interact",footer_button.text])
 elif cursor==3:actions.append(["interact",previous.tooltip_text if page_direction<0 else more.tooltip_text])
 elif cursor==0:actions.append(["interact",_text("Browse")])
 elif not apply.disabled:actions.append(["interact",apply.text])
 if colours.visible and not colours.disabled:actions.append(["pick_item",_text("Dyes")])
 actions.append(["cancel_ship",_text("Done")])
 return actions

func save() -> void:
 if apply.disabled or saving or options.is_empty():return
 # The selected recipe is authoritative. A late preview cannot replace it.
 debounce.stop();wanted="";displayed="";fitting.loading_piece=false
 if options[item].id in FlightSet.IDS:
  fitting.restore_avatar()
  var id:String=options[item].id if options[item].id!=equipped_piece() else ""
  if not fitting.show_set(id) or not fitting.wear_set(id):
   fitting.show_set(fitting.equipped_set)
   status.text=_text("Could not save set");return
  if id=="":
   wanted="";displayed="";status.text=_text("Set removed");refresh()
  else:
   status.text=_text("Equipped   ·   Also ready in the airlock");refresh()
  return
 saving=true;status.text=_text("Saving outfit…")
 if options[item].has("saved"):client.wear_look(options[item].saved)
 else:client.wear_look(look,FIELDS[field],options[item].id)
 refresh()

func sync() -> void:
 if not visible or client.wearing:return
 if waiting_for_looks:
  if client.looks_loading:return
  for row in client.saved_looks:
   if row.worn:open(row);return
  status.text=_notice(client.look_notice)
  refresh();return
 if not saving:return
 if client.look_notice=="Outfit equipped":
  if client.looks_loading:return
  if fitting.equipped_set!="":fitting.wear_set("")
  for row in client.saved_looks:
   if row.worn:
    saving=false;look=row;title.text=_look_name(row);cursor=1;load_field();return
  saving=false;begin()
 else:saving=false;status.text=_notice(client.look_notice);refresh()

func close() -> void:
 if not visible:return
 waiting_for_looks=false;saving=false
 hide();ticket+=1;wanted="";fitting.editing_parts=false;fitting.camera.h_offset=0;debounce.stop()
 fitting.loading_piece=false;fitting.current=-1
 fitting.selection_changed.emit()

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree():return
 if event is InputEventMouseMotion:
  if event.button_mask&MOUSE_BUTTON_MASK_LEFT and event.position.x<global_position.x:
   fitting.walker.visual.rotation.y+=event.relative.x*.011
  return
 if event is InputEventMouse:return
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):done()
 elif event.is_action_pressed("previous_item"):category(posmod(field-1,FIELDS.size()))
 elif event.is_action_pressed("next_item"):category(posmod(field+1,FIELDS.size()))
 elif event.is_action_pressed("pick_item"):open_colours()
 elif event.is_action_pressed("ui_up",true):vertical(-1)
 elif event.is_action_pressed("ui_down",true):vertical(1)
 elif event.is_action_pressed("ui_right",true):horizontal(1)
 elif event.is_action_pressed("ui_left",true):horizontal(-1)
 elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):confirm()
 else:return
 get_viewport().set_input_as_handled()
