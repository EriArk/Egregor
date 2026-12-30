# SPDX-License-Identifier: GPL-3.0-or-later
extends ColorRect
signal dismissed
const Garment = preload("res://scripts/fitting_garment.gd")
const Mine=preload("res://scripts/ore_outcrop.gd")
const Garden=preload("res://scripts/botanical_garden.gd")
const Plate = preload("res://scripts/fabricator_plate.gd")
const Words=preload("game_language.gd")
const MATERIALS = ["Cotton","Plastic","Aluminium","Steel"]
const PARTS = ["Top","Bottom","Footwear","Headwear","Full set"]
const SET_PART = 4
# Preview quantities in cartridge units. Never used to authorize a print or grant an item.
const REQUIREMENTS = {
 "traveller":[{"Cotton":6,"Aluminium":1},{"Cotton":4},{"Plastic":3,"Steel":1},{"Cotton":2,"Aluminium":1}],
 "mage":[{"Cotton":7,"Aluminium":2},{"Cotton":4},{"Plastic":3,"Aluminium":1},{"Cotton":3,"Plastic":1}],
 "captain":[{"Cotton":6,"Steel":2},{"Cotton":4},{"Plastic":3,"Steel":1},{"Cotton":2,"Aluminium":1}],
 "botanist":[{"Cotton":5,"Plastic":1},{"Cotton":3},{"Plastic":3},{"Cotton":3}],
 "polar":[{"Cotton":8,"Plastic":2},{"Cotton":5},{"Plastic":4,"Aluminium":1},{"Cotton":3}],
 "merchant":[{"Cotton":5,"Steel":1},{"Cotton":4},{"Reedhare hide":1,"Steel":1},{"Cotton":2}]
}
const CANVAS = Vector2(1280,720)
const Style=preload("res://scripts/terminal_style.gd")
const BG=Style.PAPER
const SURFACE=Style.SURFACE
const SELECTED=Style.SELECTED
const LINE=Style.LINE
const IVORY=Style.INK
const MUTED=Style.MUTED
const GOLD=Style.GOLD
var workshop
var surface:=preload("pattern_preview/surface.gd").new()
var trying_on:=false
var before_fitting:=Vector2i.ZERO
var before_parts:=false
var recipe_costs:Dictionary={}
var ship:Node
var processor:=false
var station_title:Label
var ore_index:=0
var pigment_index:=0
var shortcut_button:Button
var queue_product:=""
var material_filter:=""
var refinery_return_page:=-1
var return_recipe:=Vector2i(-1,-1)
var shell_origin:=Vector2i(-1,-1)
var missing_ore:=-1
var back_button:Button
var available_parts:Array[int]=[]
var collect_all_button:Button
var available_plans:Array[int]=[]
var uses_plans:Array[int]=[]
var empty_catalogue:=false
var queue=preload("res://scripts/workshop_queue.gd").new()
var recipe_nodes:Array[Control]=[]
var next_tick:=0
var last_ready:Dictionary={}
var has_materials:=false
var sheet:=Control.new()
var page:=0
var blueprint:=0
var part:=0
var material_index:=0
var print_quote:Dictionary={}
var on_parts:=false
var tabs:Array[Button]=[]
var list:Array[Button]=[]
var thumbs:Array[Control]=[]
var names:Array[Label]=[]
var subtitles:Array[Label]=[]
var parts:Array[Button]=[]
var rows:Array[Label]=[]
var sources:Array[Label]=[]
var amounts:Array[Label]=[]
var ingredients:Array[Control]=[]
var art=Plate.new()
var group_label:Label
var part_label:Label
var heading:Label
var section:Label
var columns:Label
var quantity_heading:Label
var caption:Label
var note:Label
var print_button:Button
var bold_font:=FontVariation.new()

func item_text(source:String)->String:
 return Words.t(source,"field-tools")

func material_title(source:String)->String:
 return Words.t(source,"shore") if source in Mine.METALS else item_text(source)

func cartridge_title(source:String,pigment:=false)->String:
 if source=="Empty":return item_text("Empty cartridge")
 if source=="Reedhare hide":return item_text(source)
 return Words.t("%s cartridge","voyage")%[Words.t(source,"activities-paper") if pigment else material_title(source)]

func plan_title(sku:String)->String:
 if sku=="empty":return item_text("Empty cartridge blueprint")
 return item_text("%s blueprint")%Words.t(sku.capitalize(),"activities-paper")

func block(rect:Rect2, tone:Color) -> void:
 var panel:=ColorRect.new();panel.color=tone
 place(sheet,panel,rect);panel.mouse_filter=Control.MOUSE_FILTER_IGNORE

func place(parent:Control,node:Control,rect:Rect2) -> void:
 parent.add_child(node);node.position=rect.position;node.size=rect.size
 node.mouse_filter=Control.MOUSE_FILTER_IGNORE

func label(parent:Control, value:String, rect:Rect2, points:int, tone:=IVORY, bold:=false) -> Label:
 var node:=Label.new()
 node.text=value;node.add_theme_font_size_override("font_size",points)
 node.add_theme_color_override("font_color",tone)
 if bold:node.add_theme_font_override("font",bold_font)
 node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 place(parent,node,rect);return node

func style(fill:Color, edge:Color) -> StyleBoxFlat:
 return Style.box(fill,edge,edge==GOLD)

func button(value:String, rect:Rect2, action:Callable) -> Button:
 var node:=Button.new();node.text=value
 place(sheet,node,rect);node.mouse_filter=Control.MOUSE_FILTER_STOP
 node.focus_mode=Control.FOCUS_NONE
 if action.is_valid():node.pressed.connect(action)
 node.add_theme_font_size_override("font_size",22)
 Style.button(node)
 return node

func highlight(node:Button,selected:bool,focus:bool) -> void:
 node.add_theme_stylebox_override("normal",style(SELECTED if selected else SURFACE,GOLD if focus else LINE))
 node.add_theme_color_override("font_color",IVORY)

func _ready() -> void:
 color=BG;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 bold_font.base_font=ThemeDB.fallback_font;bold_font.variation_embolden=0.5
 add_child(sheet);sheet.size=CANVAS;sheet.mouse_filter=Control.MOUSE_FILTER_IGNORE
 resized.connect(fit_screen);fit_screen()
 station_title=label(sheet,"Fabricator",Rect2(45,21,354,66),41,IVORY,true)
 for i in 4:
  tabs.append(button(["Craft","Cartridges","In progress","Ready"][i],Rect2(414+i*171,32,162,48),select_page.bind(i)))
  var icon:String=["work","cargo","clock","assigned"][i]
  tabs[i].set_meta("tab_symbol",icon)
  tabs[i].add_theme_font_size_override("font_size",19)
  Style.button(tabs[i],icon,Style.TONES[i],9)
 back_button=button("Close",Rect2(1110,33,126,45),back)
 Style.button(back_button,"back")
 block(Rect2(44,98,1192,1),LINE)
 place(sheet,surface,Rect2(Vector2.ZERO,CANVAS))
 var first_recipe_node:=sheet.get_child_count()
 group_label=label(sheet,"",Rect2(44,115,330,41),26,IVORY,true)
 for i in Garment.STYLES.size()+1:
  var card:=button("",Rect2(44,169+i*105,342,93),select_entry.bind(i))
  list.append(card)
  var thumb:=Plate.new();place(card,thumb,Rect2(7,5,83,82));thumbs.append(thumb)
  names.append(label(card,"",Rect2(105,9,213,46),27,IVORY,true))
  subtitles.append(label(card,"",Rect2(105,50,215,32),20,MUTED))
 caption=label(sheet,"",Rect2(437,119,732,33),20,Style.MUTED)
 heading=label(sheet,"",Rect2(435,154,750,65),44,IVORY,true)
 art.gridded=true;place(sheet,art,Rect2(437,235,401,265))
 section=label(sheet,"",Rect2(868,231,364,39),25,IVORY,true)
 columns=label(sheet,"",Rect2(868,273,175,31),18,MUTED)
 quantity_heading=label(sheet,"",Rect2(1052,273,169,31),18,MUTED)
 quantity_heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 for i in maxi(MATERIALS.size(),Garment.STYLES.size()+1):
  var icon:=Plate.new();place(sheet,icon,Rect2(866,314+i*48,50,36));ingredients.append(icon)
  rows.append(label(sheet,"",Rect2(928,313+i*48,177,40),22))
  sources.append(label(sheet,"",Rect2(0,25,295,22),17,MUTED))
  var amount:=label(sheet,"",Rect2(1106,313+i*48,115,40),22,Style.INK,true)
  amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;amounts.append(amount)
 part_label=label(sheet,"Choose a part",Rect2(436,511,790,38),22,IVORY,true)
 for i in PARTS.size():
  parts.append(button(PARTS[i],Rect2(437+i*160,560,152,48),select_part.bind(i)))
 for i in range(first_recipe_node,sheet.get_child_count()):recipe_nodes.append(sheet.get_child(i))
 queue.machine=self;place(sheet,queue,Rect2(44,114,1192,480))
 note=label(sheet,"",Rect2(44,616,900,44),20,MUTED)
 print_button=button("Print part",Rect2(1022,617,211,42),print_selected)
 collect_all_button=button("Collect all",Rect2(808,617,200,42),queue.collect_all);collect_all_button.hide()
 shortcut_button=button("Colour studio",Rect2(533,617,262,42),use_shortcut);shortcut_button.hide()
 Style.button(print_button,"work",Style.AQUA,8)
 print_button.add_theme_font_size_override("font_size",19)
 Style.button(collect_all_button,"bag",Style.GOLD,8)
 print_button.disabled=true
 print_button.add_theme_stylebox_override("disabled",style(BG,LINE))
 print_button.add_theme_color_override("font_disabled_color",MUTED)
 surface.setup(self)
 block(Rect2(44,671,1192,1),LINE)
 hide()

func fit_screen() -> void:
 var factor:=minf(size.x/CANVAS.x,size.y/CANVAS.y)
 sheet.scale=Vector2.ONE*factor;sheet.position=(size-CANVAS*factor)/2

func powered(use_processor:bool) -> bool:
 return ship.flight.avionics.world.devices.online("refinery" if use_processor else "workbench")

func open(use_processor:=false,material:String="") -> void:
 if not powered(use_processor):
  ship.notify(ship.flight.avionics.world.devices.hint("refinery" if use_processor else "workbench"))
  return
 leave_fitting()
 print_quote.clear();queue_product="";processor=use_processor
 material_filter=material;refinery_return_page=-1;return_recipe=Vector2i(-1,-1);shell_origin=Vector2i(-1,-1)
 station_title.text=Words.t("Refinery" if processor else "Fabricator","devices")
 var face:=Words.font_for(Words.current())
 station_title.add_theme_font_override("font",face)
 Style.heading(station_title,"ore" if processor else "work",Style.AQUA,36)
 tabs[0].set_meta("tab_symbol","ore" if processor else "work")
 tabs[1].set_meta("tab_symbol","life" if processor else "cargo")
 var labels:=[item_text("Ore" if processor else "Craft"),
  item_text("Plants") if processor else Words.t("Cartridges","devices"),
  Words.t("In progress","port-signs"),Words.t("Ready","city-freight")]
 for i in tabs.size():
  var button:Button=tabs[i]
  button.text=labels[i]
  button.add_theme_font_override("font",face)
  var px:=22
  while px>17 and face.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>button.size.x-51:px-=1
  button.add_theme_font_size_override("font_size",px)
 ore_index=0;page=0;blueprint=-1 if material!="" else 0;part=0;material_index=0;pigment_index=0;on_parts=false
 if is_instance_valid(workshop):workshop.notice=""
 last_ready.clear();show();refresh()
 if is_instance_valid(workshop):workshop.retry_on_open=true;workshop.refresh_workshop()

func refining() -> bool:
 return processor and page==0

func sample_sku() -> String:
 if refining():return Mine.ORES[ore_index]
 return Garden.PLANTS[pigment_index]

func job_key() -> String:
 if refining():return "material."+Mine.METALS[ore_index]
 return "pigment."+Garden.COLORS[pigment_index]

func case_recipe() -> bool:
 return not processor and page==0 and blueprint==Garment.STYLES.size()

func print_selected() -> void:
 if trying_on:return
 if page>=2:
  queue.collect();return
 if case_recipe():
  if print_button.disabled:return
  var job:Dictionary=workshop.inventory.get("prints",{}).get("material.Empty",{})
  if not job.is_empty() and seconds_left(job)==0:workshop.commit("collect",{"job":job.id},"collect_material")
  else:request_print({"casing":"empty","hours":int(workshop.inventory.case_hours)},"print_case","1 Plastic")
  return
 if processor:
  if print_button.disabled:return
  var sku:=sample_sku()
  var job:Dictionary=workshop.inventory.get("prints",{}).get(job_key(),{})
  if not job.is_empty() and seconds_left(job)==0:
   workshop.commit("collect",{"job":job.id},"collect_material" if refining() else "collect_pigment")
  elif workshop.units("ore" if refining() else "botanical",sku)>0:
   var args:Dictionary={}
   if refining():args={"ore":sku,"hours":int(workshop.inventory.refining_hours)}
   else:args={"plant":sku,"hours":int(workshop.inventory.extraction_hours)}
   if not job.is_empty():args.extra_case=true
   request_print(args,"refine" if refining() else "extract","1 "+sku.capitalize()+(" + 1 empty cartridge" if args.has("extra_case") else ""))
  return
 if page==0 and not print_button.disabled and is_instance_valid(workshop):
  var style_id:String=Garment.STYLES[blueprint]
  if part==SET_PART:
   var recipe:Dictionary=workshop.inventory.sets[style_id]
   request_print({"style":style_id,"part":"set","costs":recipe.costs,"hours":int(recipe.hours),"player_id":workshop.inventory.player_id},"print_set",cost_text(recipe.costs))
   return
  var slot:String=Garment.SLOTS[part].to_lower()
  var job:Dictionary=workshop.inventory.get("prints",{}).get(style_id+"."+slot,{})
  if not job.is_empty() and seconds_left(job)==0:
   workshop.commit("collect",{"job":job.id})
  else:
   var costs:Dictionary=workshop.inventory.recipes[style_id][slot]
   request_print({"style":style_id,"part":slot,"hours":int(workshop.inventory.print_hours[style_id][slot])},"print",cost_text(costs))

func cost_text(costs:Dictionary) -> String:
 var amounts_:Array[String]=[]
 for material:String in costs:amounts_.append("%d %s"%[costs[material],material])
 return ", ".join(amounts_)

func has_set_recipe() -> bool:
 return blueprint>=0 and blueprint<Garment.STYLES.size() and is_instance_valid(workshop) and workshop.inventory.get("sets",{}).has(Garment.STYLES[blueprint])

func request_print(args:Dictionary,feedback:String,cost:String) -> void:
 var quote={"args":args,"cost":cost,"profile":ship.profile,"player":workshop.inventory.get("player_id"),"revision":workshop.inventory.get("revision")}
 if print_quote!=quote:
  print_quote=quote;show_quote();surface.decorate_action();return
 print_quote={};workshop.commit("print",args,feedback)

func show_quote() -> void:
 if print_quote.is_empty():return
 if print_button.disabled or workshop.busy or workshop.inventory.get("revision")!=print_quote.revision or workshop.inventory.get("player_id")!=print_quote.player or ship.profile!=print_quote.profile or print_button.text.begins_with("Collect"):
  print_quote.clear();return
 shortcut_button.hide();surface.try_button.hide()
 print_button.text="Confirm";note.text="Use %s   ·   %s h   ·   %s"%[print_quote.cost,print_quote.args.hours,heading.text]

func seconds_left(job:Dictionary) -> int:
 var elapsed:=int((Time.get_ticks_msec()-int(workshop.stock_received_ms))/1000.0)
 return maxi(0,int(job.remaining_seconds)-elapsed)

func time_text(seconds:int) -> String:
 return "%02d:%02d:%02d"%[int(seconds/3600.0),int(seconds/60.0)%60,seconds%60]

func update_print_status() -> void:
 if not is_instance_valid(workshop) or not workshop.timed_prints or not workshop.inventory.has("print_hours"):
  part_label.text="Choose a part";print_button.text="Print part";print_button.disabled=true
  return
 var style_id:String=Garment.STYLES[blueprint]
 var jobs:Dictionary=workshop.inventory.get("prints",{})
 if part==SET_PART:
  part_label.text="4 parts   ·   Individual timers   ·   Full set ready in %d h"%int(workshop.inventory.sets[style_id].hours)
  print_button.text="Print full set";print_button.disabled=workshop.busy or not has_materials
  return
 var slot:String=Garment.SLOTS[part].to_lower()
 var duration=workshop.inventory.print_hours.get(style_id,{}).get(slot)
 var hours:int=int(duration) if duration!=null else 0
 var job:Dictionary=jobs.get(style_id+"."+slot,{})
 var ready:=not job.is_empty() and seconds_left(job)==0
 part_label.text="Print time · %d h"%hours if hours>0 else "Print time unavailable"
 if not job.is_empty():
  part_label.text+=("     Ready to collect" if ready else "     Remaining · "+time_text(seconds_left(job)))
  if int(job.quantity)>1:part_label.text+="     ×%d"%int(job.quantity)
 print_button.text="Collect part" if ready else ("Print another" if not job.is_empty() else "Print part")
 print_button.disabled=workshop.busy or (not ready and (not has_materials or hours<=0))

func _process(_delta:float) -> void:
 if trying_on:
  if visible and surface.stand.source_changed(ship):refresh()
  return
 if visible and page>=2:
  if Time.get_ticks_msec()>=next_tick:
   next_tick=Time.get_ticks_msec()+1000
   queue.update_jobs(page==3,processor)
  return
 if visible and processor and Time.get_ticks_msec()>=next_tick:
  next_tick=Time.get_ticks_msec()+1000
  if is_instance_valid(workshop):
   var key:=job_key()
   var job:Dictionary=workshop.inventory.get("prints",{}).get(key,{})
   if not job.is_empty():
    var seconds:=seconds_left(job)
    if seconds>0:
     surface.queue_redraw()
     part_label.text=("Refining   " if refining() else "Extracting   ")+time_text(seconds)
    elif print_button.text!="Collect cartridge":refresh()
 elif visible and not processor and page==0 and Time.get_ticks_msec()>=next_tick:
  next_tick=Time.get_ticks_msec()+1000
  if available_plans.is_empty():return
  if case_recipe():
   if is_instance_valid(workshop) and workshop.inventory.get("prints",{}).has("material.Empty"):refresh()
   return
  var ready:Dictionary={}
  if is_instance_valid(workshop):
   var jobs:Dictionary=workshop.inventory.get("prints",{})
   for sku in jobs:
    if seconds_left(jobs[sku])==0:ready[sku]=true
  if ready!=last_ready:
   last_ready=ready;refresh()
  else:update_print_status();surface.part_status();show_quote();surface.decorate_action()

func close() -> void:
 leave_fitting()
 if visible:print_quote.clear();hide();dismissed.emit()

func back() -> void:
 if trying_on:leave_fitting();refresh();return
 if not print_quote.is_empty():print_quote.clear();refresh();return
 if return_recipe.x>=0:
  var target:=return_recipe
  open()
  blueprint=target.x;part=target.y;on_parts=true;refresh()
  return
 if refinery_return_page<0:close();return
 var previous_page:=refinery_return_page
 var previous_ore:=ore_index
 var previous_plant:=pigment_index
 var product:=queue_product
 var recipe:=shell_origin
 open(true)
 ore_index=previous_ore;pigment_index=previous_plant;queue_product=product
 return_recipe=recipe;select_page(previous_page)

func select_page(index:int) -> void:
 leave_fitting()
 print_quote.clear();material_filter="";page=index;on_parts=false;refresh()

func select_entry(index:int) -> void:
 if page>=2 or (trying_on and index not in available_plans):return
 print_quote.clear();on_parts=false
 if processor:
  if refining():ore_index=index
  else:pigment_index=index
 elif page==0:
  if blueprint!=index and not trying_on:part=0
  blueprint=index
 else:material_index=index
 refresh()

func select_part(index:int) -> void:
 if trying_on and index not in available_parts:return
 print_quote.clear();on_parts=true;part=index;refresh()

func can_try_on() -> bool:
 return is_visible_in_tree() and not trying_on and not processor and page==0 and material_filter=="" and print_quote.is_empty()

# Only the already open workbench can enter a fitting. A story hint may
# point to a specific garment without opening a shop or reissuing an order.
func preview_pattern(style_id:String="",slot:String="") -> bool:
 if not can_try_on():return false
 var plan:=Garment.STYLES.find(style_id) if style_id!="" else blueprint
 if style_id=="" and (plan<0 or plan>=Garment.STYLES.size()):plan=0
 var piece:=part if slot=="" else (SET_PART if slot=="set" else Garment.SLOTS.find(slot.capitalize()))
 if plan<0 or plan>=Garment.STYLES.size() or piece<0 or piece>SET_PART:return false
 before_fitting=Vector2i(blueprint,part);before_parts=on_parts
 trying_on=true;blueprint=plan;part=piece;on_parts=slot!="" or before_parts
 surface.begin_fitting()
 refresh()
 return true

func leave_fitting() -> void:
 if not trying_on:return
 trying_on=false
 surface.end_fitting()
 blueprint=before_fitting.x;part=before_fitting.y;on_parts=before_parts

func can_preview(plan:int) -> bool:
 if processor or page!=1 or plan not in uses_plans or not shortcut_button.visible or shortcut_button.disabled:return false
 var style_id:String="empty" if plan==Garment.STYLES.size() else Garment.STYLES[plan]
 return workshop.units("blueprint",style_id)>0 and not matching_parts(style_id,MATERIALS[material_index]).is_empty()

func preview_plan(plan:int) -> void:
 if not can_preview(plan) or workshop.busy or ship.sample_player()=="":return
 material_filter=MATERIALS[material_index]
 blueprint=plan;part=0;page=0;on_parts=false;print_quote.clear();refresh()

func matching_parts(style_id:String,material:String=material_filter) -> Array[int]:
 var matches:Array[int]=[]
 if style_id=="empty":
  if material=="Plastic":matches.append(0)
  return matches
 var recipes:Dictionary=workshop.inventory.get("recipes",{}).get(style_id,{})
 for i in Garment.SLOTS.size():
  if int(recipes.get(Garment.SLOTS[i].to_lower(),{}).get(material,0))>0:matches.append(i)
 var set_costs:Dictionary=workshop.inventory.get("sets",{}).get(style_id,{}).get("costs",{})
 if int(set_costs.get(material,0))>0:matches.append(SET_PART)
 return matches

func select_affordable_part() -> void:
 for plan in available_plans:
  if plan==Garment.STYLES.size():
   if workshop.units("material","Plastic")>=1:blueprint=plan;part=0;return
   continue
  var style:String=Garment.STYLES[plan]
  for slot in matching_parts(style):
   var costs:Dictionary
   if slot==SET_PART:costs=workshop.inventory.sets[style].costs
   else:costs=workshop.inventory.recipes[style][Garment.SLOTS[slot].to_lower()]
   if costs.keys().all(func(key):return workshop.units("material",key)>=int(costs[key])):
    blueprint=plan;part=slot;return

func refresh() -> void:
 if not is_node_ready() or not visible:return
 build_recipe()
 surface.present()

func build_recipe():
 recipe_costs={};missing_ore=-1
 for node in recipe_nodes:node.visible=page<2
 for i in sources.size():
  sources[i].hide();rows[i].vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 for i in tabs.size():Style.tab(tabs[i],i,i==page)
 shortcut_button.hide();collect_all_button.hide();note.size.x=900
 empty_catalogue=false;queue.visible=page>=2
 if trying_on:
  surface.preview_recipe();return
 if page>=2:
  print_button.visible=false
  queue.update_jobs(page==3,processor)
  note.text="Updating inventory…" if workshop.busy else workshop.notice
  update_shortcut_button();return
 if processor:
  refresh_refinery();show_quote();update_shortcut_button();return
 var connected:bool=is_instance_valid(workshop) and not workshop.inventory.is_empty()
 var browsing_sets:=page==0
 var filtered:=browsing_sets and material_filter!=""
 available_plans.clear()
 for idx in Garment.STYLES.size()+1:
  var id:String=Garment.STYLES[idx] if idx<Garment.STYLES.size() else "empty"
  if filtered:
   if ship.sample_player()!="" and workshop.units("blueprint",id)>0 and not matching_parts(id).is_empty():available_plans.append(idx)
   continue
  var planned_job:=false
  if connected:
   for key:String in workshop.inventory.get("prints",{}):
    if (id=="empty" and key=="material.Empty") or key.begins_with(id+"."):planned_job=true;break
  if not connected or workshop.units("blueprint",id)>0 or planned_job:available_plans.append(idx)
 if filtered:
  shortcut_button.text="All blueprints";shortcut_button.show();shortcut_button.disabled=false;note.size.x=478
 if browsing_sets and available_plans.is_empty():
  empty_catalogue=true
  for node in recipe_nodes:node.hide()
  heading.show();heading.text="No blueprints yet"
  part_label.show();part_label.text="Visit Market on the ship computer to choose a blueprint."
  if filtered:
   blueprint=-1;print_quote.clear()
   heading.text=material_filter+" recipes"
   part_label.text="No owned blueprint uses this cartridge." if connected and ship.sample_player()!="" else "Connect to see your blueprints."
  print_button.hide();print_button.disabled=true;note.text=workshop.notice
  return
 if browsing_sets and blueprint not in available_plans:
  blueprint=available_plans.front();part=0;print_quote.clear()
  if filtered:select_affordable_part()
 if part==SET_PART and not has_set_recipe():part=0
 var index:int=blueprint if browsing_sets else material_index
 var style_id:String=Garment.STYLES[blueprint] if blueprint<Garment.STYLES.size() else ""
 available_parts.clear()
 if browsing_sets:
  if filtered:available_parts=matching_parts("empty" if case_recipe() else style_id)
  else:
   available_parts.assign(range(SET_PART))
   if has_set_recipe():available_parts.append(SET_PART)
  if part not in available_parts:part=available_parts.front();print_quote.clear()
 group_label.text=material_filter+" recipes" if filtered else ("Blueprints" if browsing_sets else "Cartridge types")
 for i in list.size():
  list[i].visible=(i in available_plans) if browsing_sets else i<MATERIALS.size()
  if not list[i].visible:continue
  if browsing_sets and i==Garment.STYLES.size():
   names[i].text=item_text("Empty cartridge");list[i].tooltip_text=item_text("Reusable cartridge shell blueprint")
   subtitles[i].text=("Owned" if workshop.units("blueprint","empty")>0 else "Blueprint needed") if connected else "1 recipe"
   thumbs[i].pigment(Color("#b6b9aa"));highlight(list[i],i==index,i==index);continue
  var title:String=Words.t(Garment.STYLES[i].capitalize(),"activities-paper") if browsing_sets else material_title(MATERIALS[i])
  names[i].text=title
  if browsing_sets:
   subtitles[i].text=("Owned" if workshop.units("blueprint",Garment.STYLES[i])>0 else "Blueprint needed") if connected else "4 parts"
   if connected:
    for slot in Garment.SLOTS:
     var job:Dictionary=workshop.inventory.get("prints",{}).get(Garment.STYLES[i]+"."+slot.to_lower(),{})
     if not job.is_empty():
      subtitles[i].text="Ready to collect" if seconds_left(job)==0 else "Printing"
      if seconds_left(job)==0:break
  else:subtitles[i].text=("Held   %d"%workshop.units("material",MATERIALS[i])) if connected else "Held   —"
  list[i].tooltip_text=title
  thumbs[i].present(i,0,not browsing_sets)
  highlight(list[i],i==index,i==index and not on_parts)
 for i in parts.size():
  parts[i].visible=i in available_parts
  highlight(parts[i],i==part,i==part and on_parts)
 part_label.visible=browsing_sets;print_button.visible=browsing_sets
 for i in rows.size():
  rows[i].text="";amounts[i].text="";ingredients[i].hide()
 if case_recipe():
  for b in parts:b.hide()
  caption.text=item_text("Reusable cartridge shell blueprint");heading.text=item_text("Empty cartridge")
  art.pigment(Color("#b6b9aa"));section.text="Required cartridges";columns.text="Material";quantity_heading.text="Held / Needed"
  recipe_costs={"Plastic":1}
  ingredients[0].present(1,0,true);ingredients[0].show();rows[0].text=material_title("Plastic")
  amounts[0].text=("%d / 1"%workshop.units("material","Plastic")) if connected else "— / 1"
  var job:Dictionary=workshop.inventory.get("prints",{}).get("material.Empty",{}) if connected else {}
  var ready:=not job.is_empty() and seconds_left(job)==0
  part_label.text="Print time · %d h"%int(workshop.inventory.get("case_hours",1)) if job.is_empty() else ("Ready to collect" if ready else "Printing   "+time_text(seconds_left(job)))
  print_button.text="Collect cartridge" if ready else "Print cartridge"
  print_button.disabled=not connected or not workshop.inventory.has("case_hours") or workshop.busy or not (ready or (workshop.units("blueprint","empty")>0 and workshop.units("material","Plastic")>=1))
  note.text=item_text("An empty shell for an additional refinery batch.")
  if not connected:note.text="Connect to see your blueprints and cartridges."
  elif not ready and workshop.units("blueprint","empty")==0:note.text="Empty cartridge blueprint required."
  elif not ready and workshop.units("material","Plastic")<1:note.text="Missing 1 Plastic cartridge."
 elif browsing_sets:
  var style_title:=Words.t(style_id.capitalize(),"activities-paper")
  caption.text=item_text("%s   /   Reusable set blueprint")%style_title
  heading.text=item_text("%s set")%style_title if part==SET_PART else item_text(Garment.NAMES[style_id][part])
  art.present(blueprint,0 if part==SET_PART else part+1,false)
  section.text="Required materials";columns.text="Material";quantity_heading.text="Held / Needed"
  var costs:Dictionary={} if part==SET_PART else REQUIREMENTS[style_id][part]
  var live_costs:Dictionary={}
  if part==SET_PART:live_costs=workshop.inventory.sets[style_id].costs
  elif connected:live_costs=workshop.inventory.get("recipes",{}).get(style_id,{}).get(Garment.SLOTS[part].to_lower(),{})
  if not live_costs.is_empty():costs=live_costs
  recipe_costs=costs
  var missing:Array[String]=[]
  var printable:bool=connected and not live_costs.is_empty() and not workshop.busy and workshop.units("blueprint",style_id)>0
  var i:=0
  for material_name in costs:
   if material_name==ship.hare.HIDE:ingredients[i].hide_skin()
   else:ingredients[i].present(MATERIALS.find(material_name),0,true)
   ingredients[i].show()
   rows[i].text=material_title(material_name)
   var held:int=workshop.units("material",material_name) if connected else 0
   amounts[i].text=("%d / %d"%[held,costs[material_name]]) if connected else "— / %d"%costs[material_name]
   var deficit:=int(costs[material_name])-held
   if deficit>0:
    if missing_ore<0 and material_filter=="" and refinery_return_page<0 and connected and workshop.inventory.has("refining_hours") and ship.sample_player()!="":
     missing_ore=Mine.METALS.find(material_name)
    missing.append("%d %s"%[deficit,material_title(material_name)])
    sources[i].text=ship.hare.region_name() if material_name==ship.hare.HIDE else Mine.source_hint(material_name,ship.flight.avionics.sector)
    if not sources[i].text.is_empty():
     rows[i].vertical_alignment=VERTICAL_ALIGNMENT_TOP;sources[i].show()
   printable=printable and deficit<=0;i+=1
  has_materials=printable
  update_print_status()
  if missing_ore>=0 and not print_button.text.begins_with("Collect"):
   shortcut_button.text="Refinery · "+Mine.ORES[missing_ore].capitalize()
   shortcut_button.disabled=workshop.busy or not powered(true);shortcut_button.show()
   if not powered(true):shortcut_button.text="Refinery offline"
  note.text=""
  if not connected:note.text="Connect to your inventory to print."
  elif not workshop.timed_prints or not workshop.inventory.has("print_hours"):note.text="Update the workshop to start timed prints."
  elif print_button.disabled and not workshop.busy:
   if workshop.units("blueprint",style_id)==0:note.text="Reusable blueprint required."
   elif live_costs.is_empty():note.text="Recipe unavailable."
   elif not missing.is_empty():note.text="Missing materials · "+", ".join(missing)
 else:
  var selected:String=MATERIALS[material_index]
  caption.text=item_text("Printer cartridge");heading.text=material_title(selected);art.present(material_index,0,true)
  section.text="Used in";columns.text="Set";quantity_heading.text="Parts"
  uses_plans.clear()
  for plan in Garment.STYLES.size():
   var outfit:String=Garment.STYLES[plan]
   var uses:=0
   for j in Garment.SLOTS.size():
    var costs:Dictionary=REQUIREMENTS[outfit][j]
    if connected:costs=workshop.inventory.get("recipes",{}).get(outfit,{}).get(Garment.SLOTS[j].to_lower(),costs)
    if costs.has(selected):uses+=1
   if uses:
    var i:=uses_plans.size();uses_plans.append(plan)
    rows[i].text=Words.t(outfit.capitalize(),"activities-paper");amounts[i].text=str(uses)+(" part" if uses==1 else " parts")
  if selected=="Plastic":
   var i:=uses_plans.size();uses_plans.append(Garment.STYLES.size())
   rows[i].text=item_text("Empty cartridge");amounts[i].text="1 shell"
  if connected and ship.sample_player()!="":
   shortcut_button.text=selected+" recipes"
   shortcut_button.disabled=workshop.busy;shortcut_button.show()
  note.text=("Held   %d"%workshop.units("material",selected)) if connected else "Cartridge balance unavailable."

 if is_instance_valid(workshop):
  if workshop.busy:note.text="Updating inventory…"
  elif not workshop.notice.is_empty():note.text=workshop.notice

 show_quote()

func refresh_refinery() -> void:
 if not is_instance_valid(ship):return
 var metal:=refining()
 var capability:="refining_hours" if metal else "extraction_hours"
 var connected:bool=is_instance_valid(workshop) and ship.profile!="" and workshop.inventory.has(capability)
 var catalogue:Array=Mine.ORES if metal else Garden.PLANTS
 var selected:=ore_index if metal else pigment_index
 var shores:Array=Mine.SHORES if metal else Garden.SHORES
 group_label.text="Ore samples" if metal else "Field samples"
 for i in list.size():
  list[i].visible=i<catalogue.size()
  if not list[i].visible:continue
  var sku:String=catalogue[i]
  var count:int=ship.store.field_cargo(sku).get(sku,{}).get("days",[]).size()
  names[i].text=Words.t(sku.capitalize(),"goods")
  subtitles[i].text="Ship %d   ·   Inventory %d"%[count,workshop.units("ore" if metal else "botanical",sku)] if connected else "On ship   %d"%count
  thumbs[i].specimen(sku)
  list[i].tooltip_text=item_text(shores[i])
  highlight(list[i],i==selected,i==selected)
 caption.text=Words.t(catalogue[selected].capitalize(),"goods")+"   →   "+item_text("Metal cartridge" if metal else "Colour cartridge")+"    ·    "+item_text(shores[selected])
 if metal:
  heading.text=cartridge_title(Mine.METALS[selected])
  art.present(MATERIALS.find(Mine.METALS[selected]),0,true)
 else:
  var color_name:String=["Saffron","Sea glass","Aurora violet"][selected]
  heading.text=cartridge_title(color_name,true)
  art.pigment(Garden.SWATCHES[selected])
 section.text=item_text("Metal refining" if metal else "Pigment extraction")
 columns.text="";quantity_heading.text="";part_label.show()
 for b in parts:b.hide()
 for i in rows.size():
  ingredients[i].hide();rows[i].position.x=868;rows[i].text="";amounts[i].text=""
 rows[0].text="Samples needed";amounts[0].text="1"
 rows[1].text="Processing time";amounts[1].text="%d h"%int(workshop.inventory[capability] if connected else (2 if metal else 1))
 rows[2].text="Yield" if metal else "Finish"
 amounts[2].text="1 unit" if metal else ["Matte","Satin","Iridescent"][selected]
 if not metal and connected:
  var palette:Dictionary=workshop.inventory.get("colors",{}).get(Garden.COLORS[selected],{})
  art.pigment(Color.from_string(str(palette.get("hex","")),Garden.SWATCHES[selected]))
  heading.text=cartridge_title(palette.name,true) if palette.has("name") else heading.text
  amounts[2].text=palette.get("finish",amounts[2].text).capitalize()
 if not metal:amounts[2].text=Words.t(amounts[2].text,"activities-paper")
 refresh_processing(connected,item_text("Use in fabricator blueprints" if metal else "Open colour in the fitting station"))

func refresh_processing(connected:bool, purpose:String) -> void:
 var sku:=sample_sku()
 var job:Dictionary=workshop.inventory.get("prints",{}).get(job_key(),{}) if connected else {}
 var ready:=not job.is_empty() and seconds_left(job)==0
 var samples:Array=ship.store.field_cargo(sku).get(sku,{}).get("days",[])
 var available:bool=samples.any(func(d):return int(d)<=Garden.today())
 var held:int=workshop.units("ore" if refining() else "botanical",sku) if connected else 0
 var progress:="Refining   " if refining() else "Extracting   "
 part_label.text=purpose if job.is_empty() else ("Ready to collect" if ready else progress+time_text(seconds_left(job)))
 print_button.show();print_button.text="Start refining" if refining() else "Start extraction"
 if ready:print_button.text="Collect cartridge"
 print_button.disabled=not connected or workshop.busy or not (ready or held>0)
 note.text="Inventory   × %d"%held if connected else "Connect to process samples."
 if not samples.is_empty():note.text+="   ·   Awaiting inventory sync   × %d"%samples.size()
 elif connected and held==0 and job.is_empty():
  note.text=item_text("Gather at %s.")%item_text(Mine.SHORES[ore_index] if refining() else Garden.SHORES[pigment_index])
 if not job.is_empty() and not ready:
  var shells:int=workshop.units("material","Empty")
  rows[3].text="Extra batch shell";amounts[3].text="%d / 1"%shells
  note.text="Additional batch needs 1 empty cartridge   ·   Held %d"%shells
  print_button.text="Start extra batch"
  print_button.disabled=workshop.busy or held==0 or shells==0
  if shells==0 and not can_make_shell():note.text+="   ·   Get the blueprint at Market."
  if held==0:note.text="Need 1 "+sku.capitalize()+" sample   ·   Empty cartridges held  "+str(shells)
 if not samples.is_empty() and not available:note.text="Sample dated in the future. Check the system clock."
 if connected:
  if workshop.busy:note.text="Updating inventory…"
  elif workshop.notice!="":note.text=workshop.notice

func refinery_product() -> String:
 if not processor:return ""
 if page==1:return "pigment."+Garden.COLORS[pigment_index]
 if page==0:return "material."+Mine.METALS[ore_index]
 return queue_product if page==3 else ""

func holds_material(key:String) -> bool:
 return key in MATERIALS and ship.sample_player()!="" and workshop.units("material",key)>0

func holds_metal(key:String) -> bool:
 return key in Mine.METALS and holds_material(key)

# A second batch can need an empty shell even when we came here from a
# missing metal on a garment. Keep that return path across the casing detour.
func needs_shell() -> bool:
 if not processor or page>=2 or not is_instance_valid(workshop) or ship.sample_player()=="":return false
 var jobs:Dictionary=workshop.inventory.get("prints",{})
 return jobs.has(job_key()) and seconds_left(jobs[job_key()])>0 and workshop.units("material","Empty")==0

func can_make_shell() -> bool:
 return needs_shell() and workshop.inventory.has("case_hours") and (workshop.units("blueprint","empty")>0 or workshop.inventory.prints.has("material.Empty"))

func update_shortcut_button() -> void:
 if not print_quote.is_empty():return
 if can_make_shell():
  shortcut_button.text="Empty shell blueprint"
  shortcut_button.show();shortcut_button.disabled=workshop.busy or not powered(false)
  if not powered(false):shortcut_button.text="Fabricator offline"
  return
 if return_recipe.x>=0:return
 var product:=refinery_product()
 var key:=product.get_slice(".",1)
 if product.begins_with("pigment.") and ship.has_pigment(key):
  shortcut_button.text="Try "+str(workshop.inventory.colors[key].name)
 elif product.begins_with("material.") and holds_metal(key):shortcut_button.text=key+" recipes"
 else:return
 var pigment:=product.begins_with("pigment.")
 var offline:bool=not ship.dye_online() if pigment else not powered(false)
 shortcut_button.show();shortcut_button.disabled=workshop.busy or offline
 if offline:shortcut_button.text="Dyes offline" if pigment else "Fabricator offline"
 note.size.x=478
 note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func open_ore(ore:int) -> void:
 # No nested trips and no carrying a quote over to the other machine.
 if not powered(true) or processor or page!=0 or missing_ore<0 or material_filter!="" or refinery_return_page>=0:return
 if not print_quote.is_empty() or not shortcut_button.visible or shortcut_button.disabled or workshop.busy:return
 if ore<0 or ore>=Mine.METALS.size():return
 var metal:String=Mine.METALS[ore]
 if workshop.units("material",metal)>=recipe_costs.get(metal,0):return
 var from:=Vector2i(blueprint,part)
 open(true)
 return_recipe=from
 select_entry(ore)

func use_shortcut() -> void:
 if not shortcut_button.visible or shortcut_button.disabled:return
 if can_make_shell():
  var index:=page
  var ore:=ore_index
  var plant:=pigment_index
  var recipe:=return_recipe
  open()
  refinery_return_page=index;ore_index=ore;pigment_index=plant;shell_origin=recipe
  select_entry(Garment.STYLES.size())
  return
 if material_filter!="":select_page(0);return
 if missing_ore>=0:
  open_ore(missing_ore)
  return
 if not processor and page==1:
  material_filter=MATERIALS[material_index]
  blueprint=-1;page=0;on_parts=false;refresh()
  return
 var product:=refinery_product()
 var key:=product.get_slice(".",1)
 if product.begins_with("pigment."):ship.try_pigment(key)
 elif holds_metal(key):
  var previous_page:=page
  var previous_ore:=ore_index
  open(false,key)
  refinery_return_page=previous_page;ore_index=previous_ore;queue_product=product

func back_label()->String:
 if trying_on:return Words.t("Back","stalls-paper")
 return "Back" if not print_quote.is_empty() or refinery_return_page>=0 or return_recipe.x>=0 else "Close"

func action_hints() -> Array:
 if trying_on:
  var fitting:Array=[["vertical",Words.t("Blueprints","stalls-paper")],["horizontal",Words.t("Parts","stalls-paper")],["tab_pair",Words.t("Tabs","stalls-paper")]]
  if surface.try_button.visible:fitting.append(["pick_item",surface.try_button.text])
  if surface.turn_button.visible:fitting.append(["interact",surface.turn_button.text])
  fitting.append(["cancel_ship",back_label()]);return fitting
 if page>=2:
  var hints:Array=[["tab_pair","Tabs"]]
  if queue.keys.size()>1:hints.append(["grid","Select"])
  if print_button.visible and not print_button.disabled:hints.append(["interact","Collect item"])
  if collect_all_button.visible and not collect_all_button.disabled:hints.append(["pick_item","Collect all"])
  if shortcut_button.visible and not shortcut_button.disabled:hints.append(["decorate",shortcut_button.text])
  hints.append(["cancel_ship",back_label()]);return hints
 var labels:Array=["Ore","Plant"] if processor else ["Blueprint","Cartridge"]
 var actions:Array=[["horizontal" if processor or page==1 else "vertical",labels[page]],["tab_pair","Tabs"]]
 if empty_catalogue and surface.try_button.visible:actions.pop_front()
 if case_recipe():
  if not print_button.disabled:actions.append(["interact",print_button.text])
 elif not processor and page==0 and not available_plans.is_empty():
  actions.append(["horizontal","Part"])
  if not print_button.disabled:actions.append(["interact",print_button.text])
 if processor and not print_button.disabled:actions.append(["interact",print_button.text])
 if surface.try_button.visible:actions.append(["pick_item",surface.try_button.text])
 if shortcut_button.visible and not shortcut_button.disabled:actions.append(["decorate",shortcut_button.text])
 actions.append(["cancel_ship",back_label()])
 return actions

func navigate(direction:Vector2i) -> void:
 if page>=2:
  queue.navigate(direction)
  return
 if processor or page==1:direction.y=direction.x if direction.x else direction.y
 if direction.y!=0:
  if processor:
   if refining():select_entry(posmod(ore_index+direction.y,Mine.ORES.size()))
   else:select_entry(posmod(pigment_index+direction.y,Garden.PLANTS.size()))
  elif page==0:
   if not available_plans.is_empty():select_entry(available_plans[posmod(available_plans.find(blueprint)+direction.y,available_plans.size())])
  else:select_entry(posmod(material_index+direction.y,MATERIALS.size()))
 elif not processor and not available_plans.is_empty() and not case_recipe() and page==0 and direction.x!=0:
  select_part(available_parts[posmod(available_parts.find(part)+direction.x,available_parts.size())])

func _input(event:InputEvent) -> void:
 if not is_visible_in_tree():return
 if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  var axis:=Vector2i.DOWN
  if page==0 and not processor and not case_recipe() and sheet.get_local_mouse_position().x>=282:axis=Vector2i.RIGHT
  navigate(axis*(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1))
  get_viewport().set_input_as_handled();return
 if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:return
 if event.is_action_pressed("pause_ship"):return
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):
  back()
 elif event.is_action_pressed("previous_item"):select_page(posmod(page-1,tabs.size()))
 elif event.is_action_pressed("next_item"):select_page((page+1)%tabs.size())
 elif event.is_action_pressed("ui_up",true):navigate(Vector2i.UP)
 elif event.is_action_pressed("ui_down",true):navigate(Vector2i.DOWN)
 elif event.is_action_pressed("ui_left",true):navigate(Vector2i.LEFT)
 elif event.is_action_pressed("ui_right",true):navigate(Vector2i.RIGHT)
 elif event.is_action_pressed("pick_item") and surface.try_button.visible:surface.choose_view()
 elif trying_on:
  if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):surface.stand.turn()
 elif event.is_action_pressed("decorate") and shortcut_button.visible:use_shortcut()
 elif event.is_action_pressed("pick_item") and collect_all_button.visible:queue.collect_all()
 elif (page>=2 or processor or case_recipe()) and (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")):print_selected()
 elif page==0 and (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")):
  if not print_button.disabled:print_selected()
 get_viewport().set_input_as_handled()
