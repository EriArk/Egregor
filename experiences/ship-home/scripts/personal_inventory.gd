# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Personal supplies, distinct from the ship hold. Use the owning systems for every mutation.
const Book=preload("seeker_book.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Icons=Book.Icons
const Deck=Book.Deck
const Catalogue=preload("field_catalogue.gd")
const Parts=preload("look_parts.gd")
const Words=preload("game_language.gd")
const SAMPLE_NOTES={
 "sunbell":"Six golden petals. Refine them to dye cloth a warm, matte saffron.",
 "tideflower":"Five petals like sea glass. Extract their dye for a satin sheen on cloth.",
 "starbloom":"Eight violet points. Refine for Aurora violet, a dye that shimmers on cloth.",
 "bauxite":"A pale seam in rust-red rock. Refine it into aluminium for the fabricator.",
 "magnetite":"A silver-blue streak in dark stone. Refine it into steel for the fabricator."}
const POWER_NOTES={
 "port-drive":"Before takeoff, fit this board at the port drive on the lower deck.",
 "starboard-drive":"Before takeoff, fit this board at the starboard drive on the lower deck.",
 "switchboard":"Fit this at the power switchboard below deck before takeoff.",
 "fuel-loop":"Fit this in the fuel loop on the lower deck before takeoff.",
 "shield-core":"Take this to the shield core on the lower deck. Fit it before takeoff.",
 "shift-core":"Fit this at the shift core on the lower deck before takeoff."}
const FISH_NOTES={
 "glassfin":"A flash of blue or green in the shallows. Back aboard, try the aquarium.",
 "loach":"Cast past the shallows for that copper glint. A fine aquarium fish.",
 "ribbon":"Pink or violet, a fighter on the line. Give it a place in the ship’s tank."}
const INGREDIENT_NOTES={
 "egg":"Three into the bowl for a rolled omelette. Save a soft egg for ramen.",
 "milk":"Pour it into the pancake batter. Keep the whisk moving.",
 "garlic":"For fried rice, toast the slices in the pan just until gold.",
 "scallion":"A few quick strokes of the knife. Green rings for the fried rice.",
 "rice":"Toss it in the pan with the toasted garlic. Hear it crackle?",
 "soy":"One splash in the fried rice and the whole galley smells of soy.",
 "cucumber":"Slice across for crisp rounds in the garden salad.",
 "lettuce":"Cut the leaves, then toss them with the cucumber and tomato.",
 "pepper":"A twist of the mill over the salad wakes up the tomatoes.",
 "tomato":"Slice one for the salad. For soup, get the onion ready too.",
 "onion":"Soften the slices in the pot. That’s the sweetness in tomato soup.",
 "stock":"Pour over the tomatoes and onion. Let the soup simmer.",
 "noodles":"Have the bowl ready by the time the ramen noodles are cooked.",
 "broth":"Ladle the hot broth over the noodles for shoyu ramen.",
 "tofu":"Cut into little cubes that fit on a spoon with the miso soup.",
 "dashi":"Pour it over the tofu. The miso goes in next.",
 "miso":"Stir the paste into the dashi until the last lump disappears.",
 "flour":"Whisk the pancake batter right down to the bottom of the bowl.",
 "salt":"A pinch for the eggs or a scattering over the steak before it hits the pan.",
 "steak":"Sear both sides. See those long fibres? Cut across them."}
const DISH_NOTES={
 "fillet":"A fillet saved from the catch, seared on both sides.",
 "greens":"A crack of pepper and a good crunch.",
 "salad":"A crack of pepper and a good crunch.",
 "milk":"Fresh milk in the batter. Flipped just in time.",
 "game":"A pinch of salt. Juicy game under a crisp crust.",
 "bread":"A tangy slice from the atoll bakery.",
 "tamagoyaki":"Three eggs rolled up and cut into five.",
 "fried_rice":"Golden garlic among the grains.",
 "ramen":"Break the soft yolk into the broth.",
 "pancakes":"Save the top one for the syrup.",
 "steak":"Browned on both sides, sliced across the grain.",
 "tomato_soup":"Two tomatoes to one onion.",
 "miso":"Little islands of tofu in the dashi."}
const Intake=preload("intake_folio/spread.gd")
const TrayArt=preload("intake_folio/tray_art.gd")
const Allotment=preload("nearshore/allotment.gd")
const CREAM=Color("fffae9")
const MINT=Color("167e6d")
const YELLOW=Color("fed771")
const INK=Color("254c43")
const TOOLS=[null,preload("res://assets/field-kit/plates/field_scanner.png"),preload("res://assets/field-kit/plates/folding_rod.png"),preload("res://assets/field-kit/plates/pulse_sidearm.png"),preload("res://assets/field-kit/plates/prism.png"),preload("res://assets/field-kit/plates/tide_wand.png")]
const NOTES=["","Hold the specimen in your sights until the scan finishes. Look it up in the Library.","Cast from a fishing pier. There’s a different catch beyond the shallows.","An energy pistol for fieldwork. Keep a shot handy for cutting through webs.","Sight along the prism. It focuses a pulse on a nearby target.","Hold to build up a spell in the wand. Release to cast it."]
const GROUPS={"garment":"Clothing","material":"Cartridges","pigment":"Colours","blueprint":"Blueprints","ore":"Samples","botanical":"Samples","ingredient":"Ingredients"}
const FILTERS=["All","Gear","Documents","Fishing","Materials","Clothing","Plans","Meals"]
const COLS=6
const COUNT=18
const POCKET:=Rect2(51,126,706,505)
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
var leave:Button
var pilot_id:=""
# A bookmark is a stock key and a cell, never an executable row or a receipt.
# Rebuild from the current pilot's live stock before resolving it.
var reader:=""
var places:={}

func remember():
 if pilot_id=="" or reader!=pilot_id or index<0 or index>=shown.size():return
 var row:=shown[index]
 places[group]={"id":row.id,"group":row.group,"cell":index}

var queued:=false
var actions:Array[Button]=[]
var choices:=[]
var confirming:={}
var accepting:=false
var message:=Label.new()
const VERBS={"rack":"View loadout","ship_wall":"Ship locker","eat":"Eat one","stow":"Move to cargo","discard":"Discard one","tank":"Add to aquarium","release":"Release one","wardrobe":"Open wardrobe","workbench":"View blueprint","refinery":"Open refinery","galley":"Open kitchen","dye":"Try colour","recipes":"View recipes"}

func _ready():
 size=Book.BASE
 for key in FILTERS:
  var tab:=button("",filter.bind(key))
  tab.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  tabs.append(tab)
 for j in COUNT:
  var tile:=button("",choose.bind(j))
  tile.position=Vector2(82+(j%COLS)*108,229+floori(j/float(COLS))*110)
  tile.size=Vector2(94,94)
  cells.append(tile)
 prev=button("‹",turn.bind(-1));prev.position=Vector2(287,556);prev.size=Vector2(52,42)
 next=button("›",turn.bind(1));next.position=Vector2(454,556);next.size=prev.size
 leave=button("Back",menu.back)
 Paper.return_button(leave,1219.,78.,Book.words("Back"))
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
 action=button("",action_press.bind(0));action.position=Vector2(851,550);action.size=Vector2(323,58)
 style(action,MINT,CREAM,26)
 actions.append(action)
 for i in [1,2]:actions.append(button("",action_press.bind(i)))
 message.position=Vector2(324,53);message.size=Vector2(733,55)
 message.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 message.add_theme_font_override("font",menu.book.heavy)
 message.add_theme_font_size_override("font_size",21)
 message.add_theme_color_override("font_color",INK)
 message.add_theme_stylebox_override("normal",Deck.frame(CREAM,MINT,8,2,19,2))
 message.hide();add_child(message)

func button(caption:String,callback:Callable)->Button:
 var b:=Button.new();add_child(b);b.text=caption;b.focus_mode=FOCUS_NONE
 b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 b.add_theme_font_override("font",menu.book.heavy);b.add_theme_font_size_override("font_size",19)
 style(b,Color("e3efd9"),INK,23)
 b.pressed.connect(callback)
 return b

func style(b:Button,fill:Color,ink:Color,radius:int,selected:=false):
 for state in ["normal","pressed","hover"]:
  var edge:=MINT if selected or state!="normal" else Color.TRANSPARENT
  b.add_theme_stylebox_override(state,Deck.frame(fill,edge,0,0,radius,4 if selected else 2))
 for key in ["font_color","font_pressed_color","font_hover_color"]:b.add_theme_color_override(key,ink)

func fit(area:Vector2):
 scale=Vector2.ONE*minf(area.x/size.x,area.y/size.y)
 position=(area-size*scale)*.5

func open():
 if not ship.avatar_client.workshop_changed.is_connected(schedule):
  ship.avatar_client.workshop_changed.connect(schedule)
  ship.avatar_client.fish_stock_changed.connect(schedule)
 if reader!=ship.profile or ship.profile=="":
  places.clear();group="All";reader=ship.profile
 pilot_id=ship.profile;index=0;confirming={};message.hide()
 Paper.return_button(leave,1219.,78.,Book.words("Back"))
 _portrait()
 show();refresh()

func _portrait():
 if portrait:portrait.hide();portrait.queue_free()
 portrait=preload("inventory_portrait.gd").new()
 add_child(portrait)
 if not portrait.load_pilot(ship.walker,pilot_id):portrait.free();portrait=null

func close():
 remember()
 if portrait:portrait.queue_free();portrait=null
 hide();confirming={};pilot_id="";rows.clear();shown.clear();choices=[]
 if preview:preview.queue_free();preview=null

func schedule():
 if visible and not queued:
  queued=true;refresh.call_deferred()

func append(sku:String,label:String,kind:String,category:String,units:int,body:String,slot:=0):
 if units<=0:return
 rows.append({"id":sku,"name":label,"group":kind,"category":category,"units":units,"note":body,"slot":slot})
 if category not in groups:groups.append(category)

# These three rows live on the pilot's receipts. No stock units to buy,
# move to the ship, discard or count against the cargo allowance.
func _issue(p,id:String,label:String,body:String,outfit:=""):
 var category:="Clothing" if id=="uniform" else "Documents"
 append(Allotment.CLAIM[id],label,category,category,1,body)
 rows.back().merge({"issue":id,"owner":p.actor,"outfit":outfit,"worn":id=="uniform" and p.card.uniform!=""})

func _personal(p):
 if p.course.completed("pass_claim"):
  var label:=Book.words("Pilot card") if p.course.graduated else Words.t("Temporary pass","pilot-card")
  _issue(p,"pass",label,p.card.name)
 var room:String=p.room()
 if p.has_key(room):
  _issue(p,"key",Words.t("Key · %s","arrival-tray")%room,Words.t("Your dorm key. It’ll still open your door when you come back.","arrival-tray"))
 if p.course.completed("uniform_claim"):
  var outfit:String=p.uniform_set()
  if outfit in Parts.SUITS:
   var status:=Words.t("Uniform · Worn" if p.card.uniform!="" else "Uniform · In wardrobe","carried-pass")
   _issue(p,"uniform",Intake.outfit_name(outfit),status,outfit)

func refresh():
 queued=false
 if not visible:return
 confirming={}
 if pilot_id!=ship.profile:
  menu.back();return
 remember()
 groups.assign(["All"]);rows.clear()
 if ship.get(&"day") and ship.day.ready():
  var p=ship.day.pilot
  # The armory folio accepts range weapons but no court scanner loan.
  if not p.gear.in_range() or p.gear.first("scanner")=="":
   append("pilot-loadout",Book.words("Loadout"),"Tools","Gear",1,Book.words("Choose your weapons, tools and attachments."))
  _personal(p)
  var glass:Dictionary=ship.study.sample()
  if not glass.is_empty():append(glass.id,glass.name,glass.group,glass.category,glass.units,glass.note)
 for slot in range(1,ship.kit.ITEMS.size()):
  var id:String=ship.kit.tool_id(slot)
  if id=="":continue
  var body:=Words.t("Training loan","carried-pass") if id.begins_with("loan-") else Words.t(NOTES[slot],"field-tools")
  append(id,Words.t(ship.kit.NAMES[slot],"field-tools"),"Tools","Gear",1,body,slot)
 var slots=ship.flight.avionics.world.devices
 for id in slots.FACTORY:
  var sku:String=slots.FACTORY[id]
  if not ship.store.personal_modules.has(sku):continue
  var description:String=slots.INSTALL.get(id,POWER_NOTES.get(id,""))
  append(sku,Words.t(slots.NAMES[id]+" module","field-tools"),"Modules","Gear",ship.store.personal_modules[sku],Words.t(description,"field-tools"))
 var locker=ship.store.locker
 locker.reconcile(ship)
 for i in 3:
  if ship.store.bloom_pack[i]<=0:continue
  var bloom=ship.region_session.garden
  append("crown-"+str(i),Words.t(bloom.NAMES[i],"goods"),"Field harvest","Materials",ship.store.bloom_pack[i],Words.t(ship.finds.RESERVE_NOTES[i],"field-tools"))
  rows.back().storage=["bloom",str(i)]
 var fish:={}
 var first:={}
 for caught in ship._owned_fish():
  if caught.place in ["bag","inventory"]:
   fish[caught.species]=fish.get(caught.species,0)+1
   if not first.has(caught.species):first[caught.species]=caught
 for key in fish:
  append(key,Words.t(ship.Catch.SPECIES[key][0],"goods"),"Fish","Fishing",fish[key],Words.t(FISH_NOTES.get(key,""),"field-tools"))
  rows.back().catch_id=first[key].id
  rows.back().account=first[key].get("account",false)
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
    "ore","botanical":label=Words.t(label,"goods")
    "ingredient":label=Words.t(label,"activities-paper")
    "garment":label=Words.t(ship.computer.garment_name(sku),"field-tools");category="Clothing"
    "material":label=ship.fabricator.cartridge_title(sku)
    "pigment":label=ship.fabricator.cartridge_title(str(data.get("colors",{}).get(sku,{}).get("name",label)),true)
    "blueprint":label=ship.fabricator.plan_title(sku);category="Plans"
   var carried:int=locker.pocket_units(ship,row)
   if carried<=0:continue
   var description:=Catalogue.cargo_note(kind,sku)
   if row.kind in ["ore","botanical"] and SAMPLE_NOTES.has(sku):description=Words.t(SAMPLE_NOTES[sku],"field-day")
   if row.kind=="ingredient" and INGREDIENT_NOTES.has(sku):description=Words.t(INGREDIENT_NOTES[sku],"field-meals")
   if row.kind=="material" and sku==ship.hare.HIDE:description=Words.t("The fabricator pairs hide with steel for guild shoes.","field-tools")
   append(sku,label,kind,category,carried,description)
   if row.kind in locker.STOCK:rows.back().storage=[row.kind,sku]
 # The galley can hold both local meals and account portions. Its plate
 # order is also the recipe index used for consuming the exact dish.
 var kitchen=ship.galley
 var count:int=kitchen.BOOK.data.recipes.size()
 for i in count+kitchen.Life.MEALS.size():
  if i<count and not synced:continue
  if not kitchen.table.has_portion(i):continue
  var sku:String=kitchen.BOOK.data.recipes[i].id if i<count else kitchen.Life.MEALS[i-count][0]
  var dish:String=kitchen.BOOK.data.recipes[i].name if i<count else kitchen.Life.meal_name(kitchen.Life.MEALS[i-count])
  dish=Words.t(dish,"goods" if i>=count or dish=="Garden salad" else "activities-paper")
  var units:int=kitchen.workshop.units("food",sku) if i<count else kitchen.life.meals[sku]
  if units>0:
   var effects:Dictionary=kitchen.Life.MEALS[i-count][3] if i>=count else kitchen.workshop.inventory.galley.portions[sku].get("effects",{})
   var perks:=[]
   for key in effects:perks.append(Words.t(str(key).capitalize(),"notebook")+" +"+str(int(effects[key])))
   append(sku,dish,"Food","Meals",units," · ".join(perks))
   rows.back().plate=i
   if i>=count:rows.back().storage=["meal",sku]
 # A category can vanish with its last item. Use the prior All bookmark
 # instead of focusing a now-invisible filter on the next visit.
 var available:=group if group in groups else "All"
 filter(available)

func filter(key:String,previous:Dictionary={}):
 if key not in groups:return
 remember()
 var mark:Dictionary=places.get(key,{}) if previous.is_empty() else previous
 confirming={};group=key;shown.clear();index=mark.get("cell",0)
 for row in rows:
  if group!="All" and group!=row.category:continue
  if row.id==mark.get("id") and row.group==mark.get("group"):index=shown.size()
  shown.append(row)
 index=clampi(index,0,maxi(0,shown.size()-1))
 layout_filters()
 rebuild()

func layout_filters():
 var visible_tabs:Array[Button]=[]
 var font:=Paper.face()
 for j in FILTERS.size():
  var b:=tabs[j]
  b.visible=FILTERS[j] in groups
  if not b.visible:continue
  b.text=Book.words(FILTERS[j])
  if FILTERS[j]=="Documents":b.text=Words.t("Documents","arrival-tray")
  if FILTERS[j]=="Clothing" and rows.any(func(row):return row.get("issue")=="uniform"):
   b.text=Words.t("Wardrobe","wardrobe")
  visible_tabs.append(b)
 # Keep short filters compact. Share the padding after measuring the actual
 # translations so longer names can use space left by shorter ones.
 var count:=visible_tabs.size()
 if count==0:return
 var room:=POCKET.size.x-2.*Paper.INSET-Paper.TAB_GAP*(count-1)
 var px:=19
 var padding:=0.
 var widths:Array[float]=[]
 while true:
  var total:=0.
  widths.clear()
  for b in visible_tabs:
   var width:=maxf(Paper.TAB_HEIGHT,ceilf(font.get_string_size(b.text,0,-1,px).x))
   widths.append(width);total+=width
  padding=minf(26.,floorf((room-total)/count))
  if padding>=2.*Paper.TAB_GAP or px<=14:break
  px-=1
 var at:=POCKET.position+Vector2(Paper.INSET,28)
 for j in count:
  var b:=visible_tabs[j]
  Paper.tab_button(b,FILTERS[tabs.find(b)]==group,"",clampi(floori(padding*.5),0,8))
  b.add_theme_font_override("font",font)
  b.add_theme_font_size_override("font_size",px)
  b.position=at;b.size=Vector2(widths[j]+padding,Paper.TAB_HEIGHT)
  at.x+=b.size.x+Paper.TAB_GAP

func art(row:Dictionary,at:Rect2,parent:Control)->Control:
 if row.id=="academy/loose-glass":return ship.study.Journal.sample_art(at,parent)
 var image:Texture2D=TOOLS[row.slot]
 if row.group=="Clothing" and not row.has("issue"):image=Parts.icon_for(row.id)
 if row.has("plate") and ship.galley.takeaway(row.plate):
  image=preload("bakehouse/bread_art.gd").plate()
 elif row.has("plate"):
  var tile:=AtlasTexture.new()
  tile.atlas=ship.galley.table.PLATES
  tile.region=Rect2((row.plate%4)*512,(row.plate/4)*320,512,320)
  image=tile
 var display:Control
 if row.has("issue"):
  display=Control.new()
  display.draw.connect(func():TrayArt.draw(display,row.issue,row.outfit,display.size*.5,display.size.x*.92))
 elif image:
  var tile:=TextureRect.new();tile.texture=image;tile.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  tile.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;display=tile
 elif row.group=="Modules":
  display=preload("compression_board.gd").new()
 elif row.group=="Field harvest":
  display=Control.new()
  var i:=int(row.storage[1])
  display.draw.connect(func():
   var shade:Color=[Color("aa5238"),Color("7a5289"),MINT][i]
   Icons.draw(display,["tea","life","shield"][i],display.size*.5,display.size.x*.56,shade))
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
  if row.units>1 or row.get("worn",false) or (row.slot>0 and row.slot==ship.kit.slot):
   var badge:=Label.new();badge.text=str(row.units) if row.units>1 else "✓"
   badge.add_theme_stylebox_override("normal",Deck.frame(MINT,MINT,7,0,13))
   badge.add_theme_color_override("font_color",CREAM);badge.add_theme_font_size_override("font_size",18)
   badge.position=Vector2(92-badge.get_combined_minimum_size().x,68);badge.mouse_filter=MOUSE_FILTER_IGNORE;b.add_child(badge)
 prev.visible=shown.size()>COUNT;next.visible=prev.visible
 update_item()

func choose(j:int):
 var n:=index-index%COUNT+j
 if n>=shown.size():return
 index=n;message.hide();update_item()

func update_item():
 confirming={}
 for j in COUNT:
  if cells[j].visible:style(cells[j],YELLOW if index%COUNT==j else Color("efe8cf"),INK,47,index%COUNT==j)
 if preview:preview.hide();preview.queue_free();preview=null
 if shown.is_empty():
  choices=[]
  for b in actions:b.hide()
  if portrait:portrait.hide()
  title.position=Vector2(820,370);title.size=Vector2(386,48)
  title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  title.text=Words.t("Empty","kit-folio");title.tooltip_text="";note.text="";note.tooltip_text=""
  queue_redraw();return
 var row:=shown[index]
 choices=options(row)
 var n:=choices.size()
 var floor_y:=553-(n-1)*55 if n else 589
 var icon:=Rect2(804,floor_y-92,91,91) if portrait or n>1 else Rect2(905,148,210,210)
 preview=art(row,icon,self)
 var compact:=portrait!=null or n>1
 title.position=Vector2(898,floor_y-87) if compact else Vector2(820,370)
 title.size=Vector2(318,42) if compact else Vector2(386,48)
 title.add_theme_font_size_override("font_size",23 if compact else 28)
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if compact else HORIZONTAL_ALIGNMENT_CENTER
 note.horizontal_alignment=title.horizontal_alignment
 note.position=Vector2(899,floor_y-45) if compact else Vector2(828,432)
 note.size=Vector2(319,42) if compact else Vector2(370,104)
 note.add_theme_font_size_override("font_size",16 if compact else 20)
 note.max_lines_visible=2 if compact else 4
 title.text=row.name;title.tooltip_text=title.text;note.text=row.note
 if portrait:
  portrait.visible=n<=1
  portrait.position=Vector2(846,91)
  portrait.size=Vector2(326,345 if n else 390)
 if n>1:
  preview.position=Vector2(919,140);preview.size=Vector2(185,185)
  title.position=Vector2(813,320);title.size=Vector2(402,46);title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  note.position=Vector2(819,370);note.size=Vector2(390,62);note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  note.add_theme_font_size_override("font_size",19)
 if row.slot>0 and n==0 and not row.id.begins_with("loan-"):note.text=Book.words("Equip while exploring on foot.")
 if row.get("issue")=="uniform" and n==0:note.text+="\n"+Words.t("Can't change right now.","carried-pass")
 if row.has("plate") and "eat" not in choices:
  var reason:="Eat on foot" if not can_use(row) else "Could not save" if not ship.store.writable else "Full"
  if not row.has("storage") and (not ship.galley.connected() or ship.avatar_client.busy):reason="Checking stock"
  note.text+="  ·  "+Book.words(reason)
 if row.has("plate") and DISH_NOTES.has(row.id):
  note.text+=("\n" if note.text!="" else "")+Words.t(DISH_NOTES[row.id],"field-meals")
 for key in choices:
  var missing:=disconnected(key)
  if missing!="":
   note.text=Words.t(ship.flight.avionics.world.devices.hint(missing),"field-day")
   break
 note.tooltip_text=note.text
 for i in actions.size():
  var b:=actions[i]
  b.visible=i<n
  if not b.visible:continue
  var key:String=choices[i]
  var label:String=VERBS.get(key,"Put away" if row.slot==ship.kit.slot else "Equip")
  var missing:=disconnected(key)
  b.disabled=missing!=""
  if b.disabled:label=Words.t(("Cargo" if key=="stow" else ship.flight.avionics.world.devices.NAMES[missing])+" offline · Fit module","field-day")
  match key:
   "show_pass":b.text=Words.t("Show pilot card" if ship.day.pilot.course.graduated else "Show pass","carried-pass")
   "wear","remove":b.text=Words.t("Wear" if key=="wear" else "Take off","wardrobe")
   _:b.text=Book.words(label)
  b.position=Vector2(823,floor_y+i*55);b.size=Vector2(373,48)
  var risk:=key in ["discard","release"]
  Paper.command_button(b,i==0 and not risk,i==0,risk)
 queue_redraw()

func disconnected(action:String)->String:
 var id:String={"stow":"cargo","workbench":"workbench","recipes":"workbench","refinery":"refinery","dye":"wardrobe"}.get(action,"")
 return id if id!="" and not ship.flight.avionics.world.devices.online(id) else ""

func on_board()->bool:
 return ship._on_deck(true) and not ship.crew.bridge.guest and not ship.suspended_for_focus and not ship.transit_locked and not ship.quick.visible and not ship.eva.active and not ship.fighter.active and not ship.galley.visible and not ship.rover.driving

func _issue_options(row:Dictionary)->Array:
 if not ship.day.ready():return []
 var p=ship.day.pilot
 if row.owner!=p.actor or not p.course.completed(row.id):return []
 if row.issue=="pass":return ["show_pass"]
 if row.issue!="uniform" or row.outfit!=p.uniform_set():return []
 var f=ship.fitting
 if f.active or f.returning or f.preview_installed or ship.avatar_client.wearing or ship.eva.active or ship.transit_locked:return []
 if ship.walker.avatar_owner!=pilot_id or not is_instance_valid(ship.walker.visual):return []
 if p.gear.in_range() or ship.day.suit.outfit.wearing(ship.walker):return []
 return ["remove" if p.card.uniform!="" else "wear"]

func options(row:Dictionary)->Array:
 if row.has("issue"):return _issue_options(row)
 if row.id=="pilot-loadout":
  if not ship.day.ready():return []
  return ["rack","ship_wall"] if on_board() and ship.day.deck.personal_storage() else ["rack"]
 var list:=[]
 if row.slot>0:return ["equip"] if can_use(row) else []
 var aboard:=on_board()
 var client=ship.avatar_client
 if row.has("plate") and can_use(row):
  var g=ship.galley
  var old:int=g.selected;g.selected=row.plate
  if g.can_eat() and (g.local or (not client.busy and client.pending_order(ship.sample_player()).is_empty())):list.append("eat")
  g.selected=old
 if row.has("storage") and ship.store.writable:
  var local:bool=row.storage[0] in ["meal","bloom"]
  if aboard and (local or not client.busy):list.append("stow")
  if local:list.append("discard")
 if row.group=="Fish" and not client.fish_busy:
  if aboard and not ship.tank_full() and (not row.account or client.fish_ready):list.append("tank")
  if not row.account and ship.store.writable:list.append("release")
 if aboard:
  match row.group:
   "Blueprints":
    if row.id=="empty" or row.id in ship.fabricator.Garment.STYLES:list.append("workbench")
   "Clothing":list.append("wardrobe")
   "Colours":
    if ship.has_pigment(row.id):list.append("dye")
   "Samples":
    if row.id in ship.fabricator.Mine.ORES or row.id in ship.fabricator.Garden.PLANTS:list.append("refinery")
   "Cartridges":
    if ship.fabricator.holds_material(row.id):list.append("recipes")
   "Ingredients":list.append("galley")
 return list

func can_use(row:Dictionary)->bool:
 if not row.has("plate") and row.slot==0:return false
 if row.slot>0 and ship.kit.tool_id(row.slot)!=row.id:return false
 if (ship.harbour.active or ship.frontier.active) or ship.suspended_for_focus or ship.transit_locked or ship.crew.seat or ship.quick.visible or ship.eva.active or ship.fighter.active or ship.galley.visible or ship.rover.driving:return false
 if row.has("plate"):
  return ship.walker.is_on_floor() and (ship.kit.available(true) or ship._on_deck(true))
 return ship.kit.available(true) or (row.slot==ship.kit.WAND and ship._on_deck(true))

func activate():
 use(0)

func feedback(text:String):
 message.text=text;message.show()

func use(i:int):
 if index>=shown.size() or i>=choices.size() or not visible or not ship.paused or pilot_id!=ship.profile:return
 var row:=shown[index]
 var key:String=choices[i]
 if key not in options(row):refresh();return
 var missing:=disconnected(key)
 if missing!="":feedback(Words.t(ship.flight.avionics.world.devices.hint(missing),"field-day"));return
 if key in ["discard","release"]:
  confirming={"row":row,"key":key};accepting=false;confirm_buttons();return
 execute(row,key)

func confirm_buttons():
 feedback(Book.words("Release one %s?" if confirming.key=="release" else "Discard one %s?")%confirming.row.name)
 actions[2].hide()
 for i in 2:
  var b:=actions[i];b.disabled=false;b.show()
  # Keep the destructive button above the old Discard/Release hit area.
  b.position=Vector2(822+i*195,485);b.size=Vector2(182,48)
  b.text=Book.words("Keep" if i==0 else ("Release" if confirming.key=="release" else "Discard"))
  Paper.command_button(b,i==1,accepting==(i==1),i==1)
 queue_redraw()

func action_press(i:int):
 if confirming.is_empty():use(i);return
 var choice:=confirming
 if i!=1:dismiss();return
 confirming={};message.hide()
 if index<shown.size() and shown[index]==choice.row and pilot_id==ship.profile and choice.key in options(choice.row):execute(choice.row,choice.key)
 else:refresh()

func execute(row:Dictionary,key:String):
 var issue:=""
 match key:
  "show_pass":
   if not ship.day.desk.open("card"):feedback(Words.t("Try again or come back later.","arrival-tray"))
   return
  "wear","remove":
   var p=ship.day.pilot
   var old:String=p.card.uniform
   var outfit:String=p.uniform_set() if key=="wear" else ""
   # As in the wardrobe, reject an unsupported rig before saving. A
   # rejected save must leave the original appearance and hook intact.
   if not ship.fitting.show_set(outfit):
    ship.fitting.show_set(old)
    feedback(Words.t("Can't change right now.","carried-pass"));return
   if not p.change_uniform(outfit):
    ship.fitting.show_set(old)
    feedback(Book.words("Could not save"));return
   ship.fitting.equipped_set=p.card.uniform
   message.hide();_portrait();refresh();return
  "rack":
   ship.day.desk.open("inventory");return
  "ship_wall":
   ship.day.desk.open("wall");return
  "equip":
   ship._pause(false);ship.kit.select_slot(0 if row.slot==ship.kit.slot else row.slot);return
  "eat":
   var g=ship.galley
   var old:int=g.selected;g.selected=row.plate
   var account:bool=not g.local
   if not g.eat_portion():issue="Could not use this portion"
   g.selected=old
   if account and issue=="":ship._pause(false);return
  "stow","discard":
   issue=ship.store.locker.move(ship,row.storage[0],row.storage[1],1 if key=="stow" else 0)
  "release":issue=ship.release_fish(row.catch_id)
  "tank":
   if row.account:
    ship.avatar_client.display_fish(row.catch_id,true);ship._pause(false);return
   issue=ship.move_fish(row.catch_id,"tank")
  _:
   ship._pause(false)
   var station:String={"recipes":"workbench","dye":"wardrobe"}.get(key,key)
   if not ship._on_deck() or not ship.approach_station(station):return
   if key=="dye":ship.fitting.enter();ship.dye.open(row.id);return
   if key=="recipes":
    ship.walker.walking=false;ship.walker.attend(null)
    ship.fabricator.open(false,row.id)
    ship.status.hide();ship.prompts.actions(ship.fabricator.action_hints())
    get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;return
   ship._interact()
   var fab=ship.fabricator
   if not fab.visible:return
   if key=="workbench":fab.select_entry(fab.Garment.STYLES.size() if row.id=="empty" else fab.Garment.STYLES.find(row.id))
   elif key=="refinery":
    var plant:int=fab.Garden.PLANTS.find(row.id)
    fab.select_page(1 if plant>=0 else 0)
    fab.select_entry(plant if plant>=0 else fab.Mine.ORES.find(row.id))
   return
 refresh()
 if issue!="":
  var domain:String={"Could not save":"notebook","Return to your ship":"devices",
   "Fish unavailable":"activities-paper","Aquarium full":"activities-paper"}.get(issue,"field-day")
  feedback(Words.t(issue,domain))
 else:
  feedback(Words.t({"eat":"Eaten","stow":"Moved to cargo","discard":"Discarded","release":"Released","tank":"In aquarium"}[key],"field-day")+"   ·   "+row.name)

func turn(direction:int):
 if shown.is_empty():return
 var count:=ceili(shown.size()/float(COUNT))
 index=mini(shown.size()-1,posmod(floori(index/float(COUNT))+direction,count)*COUNT+index%COUNT)
 rebuild()

func dismiss()->bool:
 if confirming.is_empty():return false
 message.hide();update_item();return true

func cycle(step:int):
 var ordered:=FILTERS.filter(func(v):return v in groups)
 filter(ordered[posmod(ordered.find(group)+step,ordered.size())])

func handle(e:InputEvent)->bool:
 if not confirming.is_empty():
  if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:return false
  if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
   accepting=e.is_action_pressed("ui_right");confirm_buttons()
  elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):action_press(int(accepting))
  return true
 if e.is_action_pressed("pick_item"):use(1)
 elif e.is_action_pressed("decorate"):use(2)
 elif e.is_action_pressed("personal_inventory"):menu.ship._pause(false)
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):activate()
 elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  if shown.size()>COUNT:turn(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
 elif e.is_action_pressed("ui_up",true) or e.is_action_pressed("ui_down",true) or e.is_action_pressed("ui_right",true) or e.is_action_pressed("ui_left",true):
  if shown.is_empty():return true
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
 var panels:=[POCKET]
 if portrait and portrait.visible:
  panels.append(Rect2(782,452 if action.visible else 484,454,179 if action.visible else 147))
 else:panels.append(Rect2(790,126,446,505))
 for panel in panels:
  draw_style_box(Deck.frame(Color("dcc89e"),Color.TRANSPARENT,0,0,43,0),Rect2(panel.position+Vector2(0,6),panel.size))
  draw_style_box(Deck.frame(CREAM,Color.TRANSPARENT,0,0,43,0),panel)
 draw_style_box(Deck.frame(MINT,Color.TRANSPARENT,0,0,27,0),Rect2(55,47,248,61))
 Icons.draw(self,"bag",Vector2(94,78),35,YELLOW)
 Paper.print_at(self,Vector2(125,88),Book.words("Inventory"),166,29,CREAM)
 if not portrait and choices.size()<=1:draw_circle(Vector2(1013,263),110,Color("f1ead0"),true,-1,true)
 if prev.visible:draw_string(menu.book.heavy,Vector2(340,586),"%d / %d"%[index/COUNT+1,ceili(shown.size()/float(COUNT))],HORIZONTAL_ALIGNMENT_CENTER,112,20,INK)
 var prompts=ship.prompts
 var pad:bool=prompts.gamepad
 if not confirming.is_empty():
  Paper.legend(self,Paper.decision_hints(prompts,accepting,"horizontal",preload("menu_pointer.gd").steering()))
  return
 var hints:=[]
 for i in choices.size():
  var cap:String=(prompts.menu_key(true) if pad else "Enter") if i==0 else prompts.glyph("pick_item" if i==1 else "decorate")
  hints.append([cap,actions[i].text,pad])
 hints.append([prompts.glyph("category_pair"),Book.words("Filter"),false])
 hints.append([prompts.menu_key(false) if pad else "Esc",Book.words("Back"),pad])
 Paper.legend(self,hints)
