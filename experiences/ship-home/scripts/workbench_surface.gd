# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## The machine owns state, prices and native input. Lay out its controls from
## the selected recipe rather than maintaining a second virtual inventory.
const Plate=preload("fabricator_plate.gd")
var m
var sample:=Plate.new()
var swatches:Array[Control]=[]
var levels:Array[float]=[]
var ready_color:Array[Color]=[]
var filled:=0
var running:=false
var tint:=S.AQUA

func setup(machine):
 m=machine
 m.place(self,sample,Rect2(101,291,244,167))
 for b in m.parts:
  var picture:=Plate.new()
  m.place(b,picture,Rect2(20,3,54,51))
  swatches.append(picture)
  b.clip_text=true
 for b in m.list:b.clip_text=true
 m.art.gridded=false
 m.note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 m.note.max_lines_visible=2
 m.note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 m.note.add_theme_font_size_override("font_size",18)

func place(node:Control,r:Rect2):
 node.position=r.position;node.size=r.size

func label(node:Label,r:Rect2,px:int,tone:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 node.horizontal_alignment=align;node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 node.add_theme_font_size_override("font_size",px)
 node.add_theme_color_override("font_color",tone)
 node.clip_text=true
 place(node,r)

func present():
 visible=m.page<2
 sample.visible=false
 running=false
 m.note.position=Vector2(45,609);m.note.size=Vector2(1187,53)
 m.note.add_theme_color_override("font_color",S.MUTED if m.print_quote.is_empty() else S.GOLD)
 place(m.print_button,Rect2(1020,615,216,46))
 place(m.shortcut_button,Rect2(531,615,263,46))
 if not visible:
  decorate_action()
  m.note.size.x=475 if m.shortcut_button.visible else (740 if m.collect_all_button.visible else 963)
  return
 if m.shortcut_button.visible:
  place(m.shortcut_button,Rect2(941,610,294,48));m.note.size.x=878
 for i in m.rows.size():
  m.rows[i].hide();m.amounts[i].hide();m.ingredients[i].hide()
 m.columns.hide();m.quantity_heading.hide()
 m.group_label.hide();m.section.hide()
 if m.empty_catalogue:
  label(m.heading,Rect2(104,308,1072,64),36,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
  label(m.part_label,Rect2(94,375,1092,58),22,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 elif m.processor:refine()
 elif m.page==1:materials()
 else:printer()
 decorate_action()
 queue_redraw()

func decorate_action():
 m.back_button.text=m.back_label()
 var collect:bool=m.print_button.text.begins_with("Collect")
 var confirm:bool=not m.print_quote.is_empty()
 var ink:=S.GOLD if confirm else S.AQUA
 var glyph:="bag" if collect else ("assigned" if confirm else "work")
 S.mark(m.print_button,glyph,ink,22,13)
 var skin:=S.frame(Color("62472d") if confirm else S.SELECTED,ink,12,4,12,2)
 skin.content_margin_left=44
 m.print_button.add_theme_stylebox_override("normal",skin)
 m.note.add_theme_color_override("font_color",S.GOLD if confirm else S.MUTED)
 if confirm and not m.shortcut_button.visible:m.note.size.x=1187
 queue_redraw()

func card(i:int,r:Rect2,side:int):
 place(m.list[i],r)
 place(m.thumbs[i],Rect2(6,(r.size.y-side)*.5,side,side))
 var narrow:=r.size.y<75.
 var x:=side+14.
 label(m.names[i],Rect2(x,r.size.y*.5-26,r.size.x-x-7,28),18 if narrow else 23,S.INK)
 label(m.subtitles[i],Rect2(x,r.size.y*.5+1,r.size.x-x-7,23),15 if narrow else 17,S.MUTED)

func printer():
 m.group_label.show();m.section.show();m.quantity_heading.show()
 label(m.group_label,Rect2(45,111,235,39),21,S.INK)
 label(m.caption,Rect2(300,120,485,32),17,S.AQUA,HORIZONTAL_ALIGNMENT_CENTER)
 label(m.heading,Rect2(294,151,494,46),32,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
 place(m.art,Rect2(426,192,230,217))
 label(m.section,Rect2(838,112,242,38),22,S.INK)
 label(m.quantity_heading,Rect2(1084,112,150,38),17,S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
 label(m.part_label,Rect2(282,537,524,57),18,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
 place(m.print_button,Rect2(839,540,396,53))
 var step:=minf(86.,floorf(434./m.available_plans.size()))
 for k in m.available_plans.size():
  card(m.available_plans[k],Rect2(43,156+k*step,226,step-6),mini(69,int(step)-10))
 levels.clear();ready_color.clear();filled=0
 for i in m.ingredients.size():
  var name_value:String=m.rows[i].text
  if name_value.is_empty():continue
  filled+=1
  var y:int=161+i*74
  var held:int=m.workshop.units("material",name_value) if is_instance_valid(m.workshop) else 0
  var cost:int=m.recipe_costs.get(name_value,0)
  var tone:=S.MUTED if not is_instance_valid(m.workshop) or m.workshop.inventory.is_empty() else (S.AQUA if held>=cost else S.GOLD)
  ready_color.append(tone);levels.append(clampf(float(held)/maxi(cost,1),0.,1.))
  m.rows[i].show();m.amounts[i].show();m.ingredients[i].show()
  place(m.ingredients[i],Rect2(848,y+3,63,56))
  var tag:bool=m.sources[i].visible
  label(m.rows[i],Rect2(921,y+(0 if tag else 8),199,31),19,S.INK)
  label(m.sources[i],Rect2(921,y+26,292,23),16,S.MUTED)
  label(m.amounts[i],Rect2(1116,y+4,102,30),19,tone,HORIZONTAL_ALIGNMENT_RIGHT)
 if m.case_recipe():return
 for k in m.available_parts.size():
  var i:int=m.available_parts[k]
  var b:Button=m.parts[i]
  var x:float=542.-m.available_parts.size()*50.+k*100.
  place(b,Rect2(x,436,94,91))
  swatches[i].present(m.blueprint,0 if i==m.SET_PART else i+1,false)
  b.add_theme_font_size_override("font_size",16)
  for state in ["normal","hover","pressed","hover_pressed"]:
   var skin:=b.get_theme_stylebox(state).duplicate()
   skin.content_margin_top=54;skin.content_margin_left=2;skin.content_margin_right=2
   b.add_theme_stylebox_override(state,skin)
 part_status()

func part_status():
 if m.page!=0 or m.processor or m.empty_catalogue or m.case_recipe():return
 for i in m.available_parts:
  var key:String=m.Garment.STYLES[m.blueprint]+"."+(m.Garment.SLOTS[i].to_lower() if i<m.SET_PART else "set")
  var job:Dictionary=m.workshop.inventory.get("prints",{}).get(key,{}) if is_instance_valid(m.workshop) else {}
  var b:Button=m.parts[i]
  b.text=["Top","Bottom","Boots","Hat","Full set"][i]
  b.tooltip_text=m.Garment.NAMES[m.Garment.STYLES[m.blueprint]][i] if i<m.SET_PART else "Full set"
  if not job.is_empty():
   b.text="Ready" if m.seconds_left(job)==0 else "Printing"
   b.tooltip_text+=" · "+b.text
  b.add_theme_color_override("font_color",S.GOLD if m.part==i else (S.AQUA if not job.is_empty() else S.INK))

func carousel(count:int):
 var pitch:=minf(412.,1200./count)
 for i in count:card(i,Rect2(43+(1200.-count*pitch)*.5+i*pitch,116,pitch-10,100),88)

func materials():
 carousel(m.MATERIALS.size())
 label(m.caption,Rect2(64,245,1150,32),19,ICE,HORIZONTAL_ALIGNMENT_CENTER)
 label(m.heading,Rect2(64,271,1150,47),32,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
 place(m.art,Rect2(524,313,230,120))
 var count:=0
 for r in m.rows:
  if not r.text.is_empty():count+=1
 if not count:return
 var pitch:=minf(232.,1195./count)
 for i in count:
  var x:=640.-pitch*count*.5+i*pitch
  var idx:int=m.Garment.STYLES.find(m.rows[i].text.to_lower())
  m.ingredients[i].present(idx,0,false);m.ingredients[i].show()
  place(m.ingredients[i],Rect2(x+(pitch-99)*.5,440,99,94))
  m.rows[i].show();m.amounts[i].show()
  label(m.rows[i],Rect2(x,530,pitch,28),19,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
  label(m.amounts[i],Rect2(x,558,pitch,26),17,S.AQUA,HORIZONTAL_ALIGNMENT_CENTER)
  m.amounts[i].text+=" part" if m.amounts[i].text=="1" else " parts"

func refine():
 var i:int=m.ore_index if m.refining() else m.pigment_index
 carousel(m.Mine.ORES.size() if m.refining() else m.Garden.PLANTS.size())
 tint=ICE if m.refining() else Color(m.Garden.SWATCHES[i]).lightened(.34)
 sample.show();sample.specimen(m.sample_sku())
 place(m.art,Rect2(938,288,235,174))
 label(m.caption,Rect2(44,560,1192,43),18,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 label(m.heading,Rect2(890,457,332,48),23,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
 label(m.part_label,Rect2(417,451,446,40),19,tint,HORIZONTAL_ALIGNMENT_CENTER)
 place(m.print_button,Rect2(469,492,342,51))
 var job:Dictionary=m.workshop.inventory.get("prints",{}).get(m.job_key(),{})
 running=not job.is_empty() and m.seconds_left(job)>0

func _draw():
 if not m or not visible or m.page>=2:return
 if m.empty_catalogue:
  draw_circle(Vector2(640,238),55,Color(ICE,.11))
  S.Icons.draw(self,"chart",Vector2(640,238),68,ICE)
 elif m.processor:draw_processor()
 elif m.page==1:
  dots(Rect2(84,263,1126,147),ICE)
  for side:int in [-1,1]:
   lead(PackedVector2Array([Vector2(640+side*414,367),Vector2(640+side*205,367),Vector2(640+side*177,389),Vector2(640+side*99,389)]),S.LINE,false)
  center(Vector2(640,444),"USED IN",180,16,S.MUTED)
 else:draw_printer()

func ring(c:Vector2,rx:float,ry:float,tone:Color,weight:float):
 var arc:=PackedVector2Array()
 for i in 81:arc.append(c+Vector2(cos(i*TAU/80.)*rx,sin(i*TAU/80.)*ry))
 draw_polyline(arc,tone,weight,true)

func draw_printer():
 var tone:=S.AQUA if m.print_quote.is_empty() else S.GOLD
 box(Rect2(286,110,511,313),WELL,S.LINE,19)
 dots(Rect2(308,188,478,219),tone,18)
 var origin:=Vector2(541,381)
 for i in 6:
  var span:=173.-i*20.
  ring(origin,span,span*.155,Color(tone,.17+i*.044),1.5)
 for side:int in [-1,1]:
  var x:=541+side*198
  draw_line(Vector2(x,215),Vector2(x,351),S.LINE,2)
  for i in 14:
   var y:=218+i*10
   draw_line(Vector2(x,y),Vector2(x-side*(14 if i%3==0 else 6),y),Color(tone,.56),1.5)
  for i in 3:
   draw_line(Vector2(541+side*(70+i*33),208),Vector2(541+side*(70+i*33),379),Color(tone,.065),15)
  draw_line(Vector2(541+side*146,205),Vector2(541+side*69,205),tone,2.3,true)
 for i in filled:
  var y:=161+i*74
  var tone_i:=ready_color[i]
  lead(PackedVector2Array([Vector2(840,y+32),Vector2(819,y+32),Vector2(797,clampf(y+32,196,404))]),tone_i,levels[i]>=1.)
  box(Rect2(838,y,397,65),FACE,Color(tone_i,.38))
  box(Rect2(921,y+53,293,4),S.LINE,S.LINE,2)
  if levels[i]>0:box(Rect2(921,y+53,maxf(4,293*levels[i]),4),tone_i,tone_i,2)

func draw_processor():
 var metal:bool=m.refining()
 var tone:=tint
 var extra:bool=running and not m.rows[3].text.is_empty()
 for side:int in [-1,1]:
  var x:=640+side*417
  box(Rect2(x-178,239,356,313),WELL,S.LINE,18)
  dots(Rect2(x-158,296,332,156),tone)
  var p:=Vector2(640,361)
  var d:=Vector2(side,0)
  draw_line(p+d*104,p+d*248,FACE,16)
  draw_line(p+d*104,p+d*248,Color(tone,.63),2)
  for i in 3:
   var ax:=p.x+side*(142+i*22)
   draw_polyline(PackedVector2Array([Vector2(ax-6,353),Vector2(ax+2,361),Vector2(ax-6,369)]),tone,2.5,true)
 center(Vector2(223,278),"INPUT",284,17,S.MUTED)
 center(Vector2(1057,278),"OUTPUT",284,17,S.MUTED)
 center(Vector2(223,489),m.sample_sku().capitalize(),298,24,S.INK)
 var supply:="1 sample  +  1 empty cartridge" if extra else "1 sample"
 if m.print_button.text.begins_with("Collect"):supply="Processed"
 center(Vector2(223,523),supply,323,18,S.GOLD if extra else S.MUTED)
 center(Vector2(1057,523),"1 cartridge   ·   "+("Metal" if metal else m.amounts[2].text),318,18,tone)
 var p:=Vector2(640,349)
 for i in 3:
  var r:=106.-i*8
  draw_circle(p,r,Color(tone,.036))
  draw_arc(p,r,.17,TAU-.17,100,Color(tone,.31),1.5,true)
 for side:int in [-1,1]:
  var start:=.24 if side==1 else PI+.24
  draw_arc(p,99.,start,start+PI-.48,64,tone,3,true)
 for i in 40:
  var d:=Vector2.UP.rotated(i*TAU/40.)
  draw_line(p+d*79,p+d*(89 if i%5==0 else 84),Color(tone,.62),1.6,true)
 S.Icons.draw(self,"ore" if metal else "paint",Vector2(640,327),48,tone)
 center(Vector2(640,386),m.amounts[1].text,149,30,S.INK)
 box(Rect2(499,228,282,36),FACE,S.LINE,18)
 center(Vector2(640,253),m.section.text,264,19,tone)
