# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A read-only view of existing supplies. Never move stock or resolve a purchase on pause.
const Book=preload("seeker_book.gd")
const Icons=Book.Icons
const Deck=Book.Deck
const Catalogue=preload("field_catalogue.gd")
const Parts=preload("look_parts.gd")
const CREAM=Color("fffae9")
const MINT=Color("167e6d")
const YELLOW=Color("fed771")
const INK=Color("254c43")
const TOOLS=[null,preload("res://assets/field-kit/plates/field_scanner.png"),preload("res://assets/field-kit/plates/folding_rod.png"),preload("res://assets/field-kit/plates/pulse_sidearm.png"),preload("res://assets/field-kit/plates/prism.png"),preload("res://assets/field-kit/plates/tide_wand.png")]
const NOTES=["","Scan a specimen to add it to your field atlas.","Cast from a fishing spot near the water.","An energy sidearm for field combat.","Focus a pulse through the prism.","Channel a spell. Hold to charge, release to cast."]
const GROUPS={"garment":"Clothing","material":"Cartridges","pigment":"Colours","blueprint":"Blueprints","ore":"Samples","botanical":"Samples","ingredient":"Ingredients"}
const FILTERS=["All","Gear","Fishing","Materials","Clothing","Plans","Meals"]
const COLS=6
const COUNT=18
var menu
var ship:
 get:return menu.ship
var rows:Array[Dictionary]=[]
var shown:Array[Dictionary]=[]
var groups:Array[String]=[]
var group:="All"
var index:=0
var cells:Array[Button]=[]
var preview:Control
var action:Button
var title:=Label.new()
var note:=Label.new()
var tabs:Array[Button]=[]
var prev:Button
var next:Button
var portrait:TextureRect
var pilot_id:=""
var queued:=false

func _ready():
 size=Book.BASE
 for j in FILTERS.size():tabs.append(button(FILTERS[j],filter.bind(FILTERS[j])))
 for j in COUNT:
  var tile:=button("",choose.bind(j))
  tile.position=Vector2(82+(j%COLS)*108,229+floori(j/float(COLS))*110)
  tile.size=Vector2(94,94)
  cells.append(tile)
 prev=button("‹",turn.bind(-1));prev.position=Vector2(287,556);prev.size=Vector2(52,42)
 next=button("›",turn.bind(1));next.position=Vector2(454,556);next.size=prev.size
 var back:=button("Back",menu.back)
 back.position=Vector2(1080,57);back.size=Vector2(139,47)
 for label in [title,note]:
  label.mouse_filter=MOUSE_FILTER_IGNORE
  label.add_theme_color_override("font_color",INK)
  label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  label.add_theme_font_size_override("font_size",29 if label==title else 20)
  add_child(label)
 title.add_theme_font_override("font",menu.book.heavy)
 title.position=Vector2(820,384);title.size=Vector2(386,48);title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 note.position=Vector2(828,444);note.size=Vector2(370,104);note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 note.max_lines_visible=4;note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 action=button("",activate);action.position=Vector2(851,550);action.size=Vector2(323,58)
 style(action,MINT,CREAM,26)

func button(caption:String,callback:Callable)->Button:
 var b:=Button.new();add_child(b);b.text=caption;b.focus_mode=FOCUS_NONE
 b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 b.add_theme_font_override("font",menu.book.heavy);b.add_theme_font_size_override("font_size",19)
 style(b,Color("e3efd9"),INK,23)
 b.pressed.connect(callback)
 return b

func style(b:Button,fill:Color,ink:Color,radius:int,selected:=false):
 for state in ["normal","pressed","hover"]:
  var edge:=MINT if selected else (Book.HONEY if state!="normal" else Color.TRANSPARENT)
  b.add_theme_stylebox_override(state,Deck.frame(fill,edge,0,0,radius,4 if selected else 2))
 for key in ["font_color","font_pressed_color","font_hover_color"]:b.add_theme_color_override(key,ink)

func fit(area:Vector2):
 scale=Vector2.ONE*minf(area.x/size.x,area.y/size.y)
 position=(area-size*scale)*.5

func open():
 if not ship.avatar_client.workshop_changed.is_connected(schedule):
  ship.avatar_client.workshop_changed.connect(schedule)
  ship.avatar_client.fish_stock_changed.connect(schedule)
 pilot_id=ship.profile;index=0;group="All"
 portrait=preload("inventory_portrait.gd").new()
 add_child(portrait)
 if not portrait.load_pilot(ship.walker,pilot_id):portrait.free();portrait=null
 show();refresh()

func close():
 if portrait:portrait.queue_free();portrait=null
 hide();pilot_id="";rows.clear();shown.clear()
 if preview:preview.queue_free();preview=null

func schedule():
 if visible and not queued:
  queued=true;refresh.call_deferred()

func append(sku:String,label:String,kind:String,category:String,units:int,body:String,slot:=0):
 if units<=0:return
 rows.append({"id":sku,"name":label,"group":kind,"category":category,"units":units,"note":body,"slot":slot})
 if category not in groups:groups.append(category)

func refresh():
 queued=false
 if not visible:return
 if pilot_id!=ship.profile:
  menu.back();return
 var previous:Dictionary=shown[index] if index<shown.size() else {}
 groups.assign(["All"]);rows.clear()
 for slot in range(1,ship.kit.ITEMS.size()):
  append(ship.kit.IDS[slot],ship.kit.NAMES[slot],"Tools","Gear",1,NOTES[slot],slot)
 var fish:={}
 for caught in ship._owned_fish():
  if caught.place=="bag":fish[caught.species]=fish.get(caught.species,0)+1
 for key in fish:
  append(key,ship.Catch.SPECIES[key][0],"Fish","Fishing",fish[key],"In your creel. Visit the aquarium aboard your ship to put a fish on display.")
 # Fish have instance IDs. Never add the aggregate stock to their bag count.
 # The drift hold, sealed manifests, aquarium and installed hardware stay out.
 var synced:bool=ship.sample_player()!=""
 if synced:
  var data:Dictionary=ship.avatar_client.inventory
  for row in data.get("stock",[]):
   if not GROUPS.has(row.kind):continue
   var sku:String=row.sku
   var kind:String=GROUPS[row.kind]
   var label:String=sku.capitalize()
   var category:="Materials"
   match row.kind:
    "garment":label=ship.computer.garment_name(sku);category="Clothing"
    "material":label=sku+" cartridge" if sku!=ship.hare.HIDE else "Reedhare hide"
    "pigment":label=str(data.get("colors",{}).get(sku,{}).get("name",label))+" cartridge"
    "blueprint":label+=" blueprint";category="Plans"
   append(sku,label,kind,category,int(row.units),Catalogue.cargo_note(kind,sku))
 # The galley can hold both local meals and account portions. Its plate
 # order is also the recipe index, so the action opens the exact dish.
 var kitchen=ship.galley
 var count:int=kitchen.BOOK.data.recipes.size()
 for i in count+kitchen.local_dishes.size():
  if i<count and not synced:continue
  if not kitchen.table.has_portion(i):continue
  var sku:String=kitchen.BOOK.data.recipes[i].id if i<count else kitchen.Life.MENU[i-count][0]
  var dish:String=kitchen.BOOK.data.recipes[i].name if i<count else kitchen.Life.MENU[i-count][1]
  var units:int=kitchen.workshop.units("food",sku) if i<count else kitchen.life.meals[sku]
  if units>0:
   append(sku,dish,"Food","Meals",units,"Open Rations while on foot to eat a portion.")
   rows.back().plate=i
 if group not in groups:group="All"
 filter(group,previous)

func filter(key:String,previous:Dictionary={}):
 group=key;shown.clear();index=0
 for row in rows:
  if group!="All" and group!=row.category:continue
  if row.id==previous.get("id") and row.group==previous.get("group"):index=shown.size()
  shown.append(row)
 var x:=83.
 var padding:=19 if groups.size()==FILTERS.size() else 27
 for j in FILTERS.size():
  var b:=tabs[j];b.visible=FILTERS[j] in groups
  if not b.visible:continue
  b.position=Vector2(x,154);b.size=Vector2(menu.book.heavy.get_string_size(b.text,0,-1,19).x+padding,47);x+=b.size.x+8
  style(b,MINT if b.text==group else Color("e3efd9"),CREAM if b.text==group else INK,24)
 rebuild()

func art(row:Dictionary,at:Rect2,parent:Control)->Control:
 var image:Texture2D=TOOLS[row.slot]
 if row.group=="Clothing":image=Parts.icon_for(row.id)
 if row.has("plate"):
  var tile:=AtlasTexture.new()
  tile.atlas=ship.galley.table.PLATES
  tile.region=Rect2((row.plate%4)*512,(row.plate/4)*320,512,320)
  image=tile
 var display:Control
 if image:
  var tile:=TextureRect.new();tile.texture=image;tile.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  tile.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;display=tile
 else:display=ship.computer.item_art(row)
 if not display:
  display=Control.new()
  var icon:String={"Clothing":"wardrobe","Ingredients":"tea","Blueprints":"work","Cartridges":"modules","Colours":"paint"}.get(row.group,"bag")
  display.draw.connect(func():Icons.draw(display,icon,display.size*.5,display.size.x*.6,MINT))
 display.mouse_filter=MOUSE_FILTER_IGNORE
 parent.add_child(display);display.position=at.position;display.size=at.size
 return display

func rebuild():
 var offset:=index-index%COUNT
 for j in COUNT:
  var b:=cells[j]
  for old in b.get_children():b.remove_child(old);old.queue_free()
  b.visible=j+offset<shown.size()
  if not b.visible:continue
  var row:=shown[j+offset];b.accessibility_name=row.name;b.tooltip_text=row.name
  art(row,Rect2(9,9,76,76),b)
  if row.units>1 or (row.slot>0 and row.slot==ship.kit.slot):
   var badge:=Label.new();badge.text=str(row.units) if row.units>1 else "✓"
   badge.add_theme_stylebox_override("normal",Deck.frame(MINT,MINT,7,0,13))
   badge.add_theme_color_override("font_color",CREAM);badge.add_theme_font_size_override("font_size",18)
   badge.position=Vector2(92-badge.get_combined_minimum_size().x,68);badge.mouse_filter=MOUSE_FILTER_IGNORE;b.add_child(badge)
 prev.visible=shown.size()>COUNT;next.visible=prev.visible
 update_item()

func choose(j:int):
 var n:=index-index%COUNT+j
 if n>=shown.size():return
 index=n;update_item()

func update_item():
 for j in COUNT:
  if cells[j].visible:style(cells[j],YELLOW if index%COUNT==j else Color("efe8cf"),INK,47,index%COUNT==j)
 if preview:preview.hide();preview.queue_free()
 var row:=shown[index]
 preview=art(row,Rect2(806,513,96,96) if portrait else Rect2(903,153,220,220),self)
 title.position=Vector2(909,516) if portrait else Vector2(820,384)
 title.size=Vector2(303,40) if portrait else Vector2(386,48)
 title.add_theme_font_size_override("font_size",25 if portrait else 29)
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if portrait else HORIZONTAL_ALIGNMENT_CENTER
 note.position=Vector2(805,416) if portrait else Vector2(828,444)
 note.size=Vector2(414,82) if portrait else Vector2(370,104)
 note.max_lines_visible=3 if portrait else 4
 action.position=Vector2(908,560) if portrait else Vector2(851,550)
 action.size=Vector2(290,47) if portrait else Vector2(323,58)
 title.text=row.name;title.tooltip_text=title.text;note.text=row.note
 var usable:bool=can_use(row)
 action.visible=usable
 if portrait:
  portrait.position=Vector2(846,89)
  portrait.size=Vector2(326,313 if not usable else 397)
  note.visible=not usable
  if not usable:
   title.position.y=540
 else:note.show()
 if usable and row.has("plate"):action.text="View rations"
 elif usable:action.text="Put away" if row.slot==ship.kit.slot else "Equip"
 elif row.slot>0:note.text+="\n"+("Available on foot." if row.slot==ship.kit.WAND else "Equip while exploring on foot.")
 queue_redraw()

func can_use(row:Dictionary)->bool:
 if not row.has("plate") and row.slot==0:return false
 if ship.harbour.active or ship.suspended_for_focus or ship.transit_locked or ship.crew.seat or ship.quick.visible or ship.eva.active or ship.fighter.active or ship.galley.visible or ship.rover.driving:return false
 if row.has("plate"):
  return ship.walker.is_on_floor() and (ship.kit.available(true) or ship._on_deck(true))
 return ship.kit.available(true) or (row.slot==ship.kit.WAND and ship._on_deck(true))

func activate():
 if index>=shown.size() or not action.visible:return
 var row:=shown[index]
 if not can_use(row):return
 ship._pause(false)
 if row.has("plate"):
  ship._open_galley(true)
  ship.galley.selected=row.plate
  ship.galley.sync_inventory()
 else:ship.kit.select_slot(0 if row.slot==ship.kit.slot else row.slot)

func turn(direction:int):
 var count:=ceili(shown.size()/float(COUNT))
 index=mini(shown.size()-1,posmod(floori(index/float(COUNT))+direction,count)*COUNT+index%COUNT)
 rebuild()

func handle(e:InputEvent)->bool:
 if e.is_action_pressed("personal_inventory"):menu.ship._pause(false)
 elif e.is_action_pressed("previous_item") or e.is_action_pressed("next_item"):
  var ordered:=FILTERS.filter(func(v):return v in groups)
  filter(ordered[posmod(ordered.find(group)+(-1 if e.is_action_pressed("previous_item") else 1),ordered.size())])
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):activate()
 elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  if shown.size()>COUNT:turn(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
 elif e.is_action_pressed("ui_up",true) or e.is_action_pressed("ui_down",true) or e.is_action_pressed("ui_right",true) or e.is_action_pressed("ui_left",true):
  var old:=index
  if e.is_action_pressed("ui_down",true):index=mini(index+COLS,shown.size()-1)
  elif e.is_action_pressed("ui_up",true):index=maxi(0,index-COLS)
  else:index=posmod(index+(-1 if e.is_action_pressed("ui_left",true) else 1),shown.size())
  if old-old%COUNT!=index-index%COUNT:rebuild()
  else:update_item()
 else:return false
 return true

func _draw():
 if not visible:return
 var panels:=[Rect2(51,126,706,505)]
 if portrait:
  panels.append(Rect2(782,495 if action.visible else 397,454,136 if action.visible else 234))
 else:panels.append(Rect2(790,126,446,505))
 for panel in panels:
  draw_style_box(Deck.frame(Color("dcc89e"),Color.TRANSPARENT,0,0,43,0),Rect2(panel.position+Vector2(0,6),panel.size))
  draw_style_box(Deck.frame(CREAM,Color.TRANSPARENT,0,0,43,0),panel)
 draw_style_box(Deck.frame(MINT,Color.TRANSPARENT,0,0,27,0),Rect2(55,47,248,61))
 Icons.draw(self,"bag",Vector2(94,78),35,YELLOW)
 draw_string(menu.book.heavy,Vector2(125,88),"Inventory",0,166,29,CREAM)
 if not portrait:draw_circle(Vector2(1013,263),110,Color("f1ead0"),true,-1,true)
 if prev.visible:draw_string(menu.book.heavy,Vector2(340,586),"%d / %d"%[index/COUNT+1,ceili(shown.size()/float(COUNT))],HORIZONTAL_ALIGNMENT_CENTER,112,20,INK)
 var prompts=ship.prompts
 var pad:bool=prompts.gamepad
 var x:=Book.keycap(self,Vector2(73,683),prompts.glyph("tab_pair"),"Filter",false)
 if action.visible:x=Book.keycap(self,Vector2(x,683),prompts.menu_key(true) if pad else "Enter",action.text,pad)
 Book.keycap(self,Vector2(x,683),prompts.menu_key(false) if pad else "Esc","Back",pad)
