# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Collection instruments on the ship computer. The computer owns selection, transactions
## and key bindings. Only the visible slots (including art) are instantiated here.
const DeckText=preload("deck_labels.gd")
const S=preload("terminal_style.gd")
const Book=preload("field_catalogue.gd")
const COLUMNS:=6
const PORTRAITS=preload("res://assets/fabricator/field_wildlife.res")
var art_slots:Dictionary={}
const ICONS:={
 "All blueprints":"chart","Consumables":"work","All":"cargo","Samples":"scan","Field harvest":"life","Fish":"fish","Space salvage":"ship","Contracts":"ticket","Equipment":"modules","Cartridges":"work","Colours":"paint","Blueprints":"chart","Ingredients":"tea","Clothing":"wardrobe"}
const TINTS:={
 "Samples":S.AQUA,"Field harvest":Color("a6d990"),"Fish":Color("8cd5ff"),"Space salvage":Color("ffb484"),"Cartridges":Color("91bafb"),"Colours":S.LILAC,"Blueprints":Color("8cd1fd"),"Clothing":S.ROSE,"Ingredients":Color("f6c887")}
var pc
var market:=false
var plans:=preload("blueprint_board.gd").new()
var first:=0
var cells:Array[Rect2]=[]
var chips:Array[Rect2]=[]
var groups:Array[String]=[]
var group:=""
var start_group:=0
var hover:=-1
var recipe_hit:Button
var hold_start:=0
var hold_filter:=""

func setup(computer):
 pc=computer;mouse_filter=MOUSE_FILTER_IGNORE
 hide()

func color_of(row:Dictionary)->Color:
 var key:=str(row.id).trim_prefix("scan-")
 var plant:=Book.Garden.PLANTS.find(key)
 if plant>=0:return Book.Garden.SWATCHES[plant].lightened(.36)
 return TINTS.get(row.get("group",""),S.AQUA)

func symbol(row:Dictionary)->String:
 return ICONS.get(row.get("group",""),"cargo")

func change_group(key:String):
 if market:pc.category=pc.FILTERS.find(key)
 else:pc.cargo_filter=key
 pc.index=0;pc.confirmation.clear();pc.refresh()

func hit(rect:Rect2,callback:Callable,label:String,slot:=-1) -> Button:
 var b:=Button.new();add_child(b)
 b.position=rect.position;b.size=rect.size;b.focus_mode=FOCUS_NONE
 b.accessibility_name=label;b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 for state in ["normal","pressed","hover","hover_pressed","focus"]:
  b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
 b.pressed.connect(callback)
 b.gui_input.connect(wheel)
 if slot>=0:
  b.mouse_entered.connect(func():hover=slot;queue_redraw())
  b.mouse_exited.connect(func():if hover==slot:hover=-1;queue_redraw())
 return b

func wheel(event:InputEvent):
 if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  pc.step(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
  get_viewport().set_input_as_handled()

func illustration(row:Dictionary,at:Rect2)->Control:
 var art:Control=pc.item_art(row)
 if art:
  art.mouse_filter=MOUSE_FILTER_IGNORE;add_child(art)
  art.position=at.position;art.size=at.size
 return art

func present():
 for child in get_children():remove_child(child);child.queue_free()
 cells.clear();chips.clear();art_slots.clear();hover=-1;recipe_hit=null
 group=pc.cargo_filter
 groups.assign(pc.cargo_filters)
 market=pc.page==3
 if market:
  groups.assign(pc.FILTERS);group=groups[pc.category]
 var n:=mini(8,groups.size())
 start_group=clampi(groups.find(group)-4,0,groups.size()-n)
 var compact:=groups.size()>n
 var width:=minf(174.,(1194.-(89. if compact else 0.)+7.)/n-7.)
 if compact:
  hit(Rect2(42,162,40,45),pc.cycle_category.bind(-1),"Previous category")
  hit(Rect2(1196,162,40,45),pc.cycle_category.bind(1),"Next category")
 for i in n:
  var rect:=Rect2((88 if compact else 42)+(width+7)*i,162,width,44)
  chips.append(rect)
  var key:=groups[start_group+i]
  hit(rect,change_group.bind(key),key)
 var row:Dictionary=pc.items[pc.index]
 var total:int=pc.items.size()
 if market:
  first=0;plans.present(self,row)
 else:
  # Keep the top row under the pointer while choosing items in a scrolled hold.
  var line_start:=floori(float(pc.index)/COLUMNS)*COLUMNS
  if group!=hold_filter:hold_start=0;hold_filter=group
  hold_start=clampi(hold_start,maxi(0,line_start-COLUMNS),line_start)
  first=mini(hold_start,maxi(0,floori((total-1.)/COLUMNS)-1)*COLUMNS)
  if pc.parts_button.visible:
   pc.action.position=Vector2(879,608);pc.action.size=Vector2(357,49)
  else:
   pc.action.position=Vector2(858,522);pc.action.size=Vector2(357,52)
  if row.get("group")=="Samples" and Book.product(row.id)!="":
   var key:String=row.id
   var pigment:int=Book.Garden.PLANTS.find(key)
   illustration(row,Rect2(57,497,91,91))
   var product:={"id":Book.Garden.COLORS[pigment],"group":"Colours"} if pigment>=0 else {"id":Book.product(key)}
   illustration(product,Rect2(184,497,113,91))
   if pc.access.device!="cargo" and pc.action.visible and not pc.action.disabled:
    recipe_hit=hit(Rect2(54,494,250,98),pc.activate,"Preview "+Book.product(key)+" cartridge")
  if row.id=="empty-hold":
   for i in 3:illustration({"id":["sunbell","bauxite","glassfin"][i]},Rect2(247+i*300,243,165,155))
   queue_redraw();return
  if total>COLUMNS*2:
   hit(Rect2(1192,223,44,115),pc.step.bind(-COLUMNS),"Previous row")
   hit(Rect2(1192,350,44,115),pc.step.bind(COLUMNS),"Next row")
 var count:=mini(total-first,2*COLUMNS)
 for i in count:
  var idx:=first+i
  var item:Dictionary=pc.items[idx]
  var card:Rect2
  if market:
   card=Rect2(42+(COLUMNS-total)*100+i*200,221,191,114)
  elif total<=COLUMNS:
   var pitch:=minf(302.,1200./total)
   card=Rect2(42+(1200.-pitch*total)/2+i*pitch,222,pitch-9,246)
  else:
   var w:=191 if total>2*COLUMNS else 200
   card=Rect2(42+w*(i%COLUMNS),222+127*floori(float(i)/COLUMNS),w-8,119)
  cells.append(card)
  var art_size:=Vector2(88,69 if market else 75)
  if card.size.y>200:art_size=Vector2(159,159)
  var art:=illustration(item,Rect2(card.position+Vector2((card.size.x-art_size.x)*.5,30 if card.size.y>200 else 2),art_size))
  if art:art_slots[i]=true
  hit(card,pc.select.bind(idx),item.name,idx)
 queue_redraw()

func box(at:Rect2,fill:Color,edge:Color,r:=12,w:=1):
 draw_style_box(S.frame(fill,edge,0,0,r,w),at)

func cargo_text(value:String)->String:
 if pc.access.device!="cargo":return value
 if value.contains("   × "):
  return DeckText.t(value.get_slice("   × ",0))+"   × "+value.get_slice("   × ",1)
 return DeckText.t(value)

func label_font()->Font:
 return DeckText.L.font_for(DeckText.L.current()) if pc.access.device=="cargo" else ThemeDB.fallback_font

func line(at:Vector2,value:String,width:float,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 value=cargo_text(value)
 var font:=label_font()
 while px>14 and font.get_string_size(value,align,-1,px).x>width:px-=1
 draw_string(font,at,value,align,width,px,tint)

func paragraph(at:Vector2,value:String,width:float,px:int,tint:Color,height:float,align:=HORIZONTAL_ALIGNMENT_LEFT):
 value=cargo_text(value)
 var f:=label_font()
 while px>14 and f.get_multiline_string_size(value,align,width,px).y>height:px-=1
 draw_multiline_string(f,at+Vector2(0,f.get_ascent(px)),value,align,width,px,-1,tint)

func _draw():
 if not visible or pc.items.is_empty() or pc.index>=pc.items.size():return
 var row:Dictionary=pc.items[pc.index]
 var tone:=color_of(row)
 for i in chips.size():
  var name_key:=groups[start_group+i]
  var rect:=chips[i]
  var active:=name_key==group
  var tint:Color=TINTS.get(name_key,S.AQUA)
  if active:box(rect,tint,tint,21)
  else:box(rect,Color(S.SURFACE,.6),S.LINE,21)
  S.Icons.draw(self,ICONS.get(name_key,"list"),rect.position+Vector2(23,22),21,S.BG if active else tint)
  line(rect.position+Vector2(41,28),name_key,rect.size.x-50,18,S.BG if active else S.MUTED)
 if groups.size()>chips.size():
  S.Icons.draw(self,"back",Vector2(62,184),24,S.AQUA)
  S.Icons.draw(self,"next",Vector2(1216,184),24,S.AQUA)
 if market:plans.paint(self,row)
 else:hold(row,tone)
 for i in cells.size():
  var idx:=first+i
  var card:=cells[i]
  var item:Dictionary=pc.items[idx]
  var active:bool=pc.index==idx
  var tint:=color_of(item)
  if not market:
   hold_slot(card,item,tint,active,hover==idx,art_slots.has(i))
   continue
  var fill:=S.SELECTED if active else (Color("203e4a") if hover==idx else S.SURFACE)
  box(card,fill,S.GOLD if active else S.LINE,13,2 if active else 1)
  if active:box(Rect2(card.get_center().x-21,card.position.y-2,42,5),S.GOLD,S.GOLD,2)
  var corner:=card.position+Vector2(20,20)
  if market:
   S.Icons.draw(self,"chart",corner,20,S.TONES[1] if active else S.TONES[3])
   if pc.workshop.units("blueprint",pc.PLAN_STYLE[item.id])>0:
    S.Icons.draw(self,"assigned",card.position+Vector2(card.size.x-21,21),21,S.AQUA)
  else:S.Icons.draw(self,symbol(item),corner,18,tint)
  if not art_slots.has(i):
   var center:=Vector2(card.get_center().x,card.position.y+(109 if card.size.y>200 else 37))
   draw_circle(center,27,Color(tint,.10))
   S.Icons.draw(self,symbol(item),center,40,tint)
  if item.measure.contains("×"):
   line(card.position+Vector2(card.size.x-68,26),"×"+item.measure.get_slice("×",1).strip_edges(),56,18,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
  var label:=str(item.name).trim_suffix(" blueprint")
  if not market:label=label.trim_suffix(" cartridge")
  if market:label=label.trim_suffix(" set")
  if card.size.y>200:
   line(Vector2(card.position.x+10,435),label,card.size.x-20,21,S.GOLD if active else S.INK,HORIZONTAL_ALIGNMENT_CENTER)
   continue
  var y:=card.end.y-39. if label_font().get_string_size(cargo_text(label),HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>card.size.x-16 else card.end.y-32.
  paragraph(Vector2(card.position.x+8,y),label,card.size.x-16,17,S.GOLD if active else S.INK,37,HORIZONTAL_ALIGNMENT_CENTER)

func hold_slot(card:Rect2,item:Dictionary,tint:Color,active:bool,over:bool,illustrated:bool):
 var large:=card.size.y>200
 var area:=card.position
 var middle:=card.get_center()
 var fill:=S.BG.lerp(tint,.2 if active else (.145 if over else .068))
 var rim:=S.GOLD if active else (tint if over else S.BG.lerp(tint,.27))
 box(card,fill,rim,15,3 if active else 1)
 var icon_pos:=Vector2(middle.x,area.y+(109 if large else 39))
 var radius:=75 if large else 33
 draw_circle(icon_pos,radius,Color(tint,.07),true,-1,true)
 draw_arc(icon_pos,radius,.23,PI-.23,36,Color(tint,.27),2,true)
 if not illustrated:S.Icons.draw(self,symbol(item),icon_pos,84 if large else 44,tint)
 var stamp:=area+Vector2(23,23)
 draw_circle(stamp,15,Color(S.BG,.82))
 S.Icons.draw(self,symbol(item),stamp,20,tint)
 if item.measure.contains("×"):
  var qty:String="×"+item.measure.get_slice("×",1).strip_edges()
  var width:=clampf(20.+qty.length()*11,44,84)
  var badge:=Rect2(card.end.x-9-width,area.y+9,width,27)
  box(badge,tint if active else S.BG,Color(tint,.3),13)
  line(badge.position+Vector2(2,20),qty,width-4,17,S.BG if active else S.INK,HORIZONTAL_ALIGNMENT_CENTER)
 if item.has("pending_sample"):
  S.Icons.draw(self,"clock",area+Vector2(23,55),18,S.GOLD)
 var name_value:=str(item.name).trim_suffix(" blueprint").trim_suffix(" cartridge")
 var px:=21 if large else 17
 var wrapped:=label_font().get_string_size(cargo_text(name_value),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>card.size.x-16
 var h:=(52 if wrapped else 39) if large else (43 if wrapped else 34)
 paragraph(Vector2(area.x+8,card.end.y-h),name_value,card.size.x-16,px,S.GOLD if active else S.INK,h-2,HORIZONTAL_ALIGNMENT_CENTER)

func hold(row:Dictionary,tone:Color):
 if row.id=="empty-hold":
  for i in 3:
   draw_circle(Vector2(330+i*300,319),88,Color(S.AQUA,.05))
   line(Vector2(204+i*300,447),["Pick flowers","Cut ore","Fish from a pier"][i],252,21,S.AQUA,HORIZONTAL_ALIGNMENT_CENTER)
 if pc.items.size()>COLUMNS*2:
  for i in 2:
   var c:=Vector2(1213,281+127*i)
   var v:=1 if i else -1
   var more:bool=first+cells.size()<pc.items.size() if i else first>0
   draw_polyline(PackedVector2Array([c+Vector2(-10,-4*v),c+Vector2(0,6*v),c+Vector2(10,-4*v)]),S.AQUA if more else S.LINE,2.5,true)
 box(Rect2(42,482,1193,122),Color("112a36"),S.LINE,15)
 box(Rect2(42,502,5,82),tone,tone,2)
 if row.get("group")=="Samples" and Book.product(row.id)!="":
  for x in [55,185]:
   box(Rect2(x,495,99 if x==55 else 114,96),Color(tone,.065),Color(tone,.47),15)
  S.Icons.draw(self,"next",Vector2(169,543),26,tone)
  line(Vector2(322,517),row.measure,487,18,tone)
  var metal:bool=row.id in Book.Mine.ORES
  var result:=preload("shore_text.gd").product(pc.ship,Book.product(row.id))
  var cartridge:=DeckText.L.t("%s cartridge","voyage")%result
  line(Vector2(322,551),DeckText.L.t(row.name,"goods")+"   →   "+cartridge,512,23,S.INK)
  var use:=DeckText.L.t("Use in fabricator blueprints" if metal else "Open colour in the fitting station","field-tools")
  if row.has("pending_sample"):use=preload("shore_income/sample_use.gd").hold_note(pc.ship)
  line(Vector2(322,580),use,510,18,S.MUTED)
  return
 S.Icons.draw(self,symbol(row),Vector2(82,518),31,tone)
 var span:=741 if pc.action.visible and not pc.parts_button.visible else 1107
 line(Vector2(113,525),row.name,span-310,26,S.INK)
 line(Vector2(64+span-279,524),row.measure,279,19,tone,HORIZONTAL_ALIGNMENT_RIGHT)
 paragraph(Vector2(68,541),row.body,span,20,S.MUTED,56)
