# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## The machine owns state, prices and native input. Lay out its controls from
## the selected recipe rather than maintaining a second virtual inventory.
const Hardware=preload("instrument_hardware.gd")
const Plate=preload("fabricator_plate.gd")
var m
var sample:=Plate.new()
var swatches:Array[Control]=[]
var levels:Array[float]=[]
var ready_color:Array[Color]=[]
var slots:Array[Rect2]=[]
var ore_buttons:Array[Button]=[]
var plan_buttons:Array[Button]=[]
var casing:=Plate.new()
var input_units:=-1
var running:=false
var actuator:=Control.new()
var shell_key:Button
var turns:Array[Button]=[]
var active_job:=""
var phase:=0.
var elapsed:=0.
var tint:=S.AQUA

func setup(machine):
 m=machine
 m.place(self,actuator,Rect2(0,0,1280,720))
 actuator.draw.connect(motion)
 shell_key=hit(Rect2(237,300,148,232),"Open empty cartridge blueprint",m.use_shortcut)
 for side:int in [-1,1]:
  turns.append(hit(Rect2(),"",m.navigate.bind(Vector2i(side,0))))
 m.place(self,sample,Rect2(101,291,244,167))
 m.place(self,casing,Rect2(249,331,124,115))
 casing.pigment(Color("b6b9aa"))
 for i in m.Mine.ORES.size():
  var b:=hit(Rect2(),"Refine "+m.Mine.ORES[i].capitalize(),m.open_ore.bind(i))
  b.tooltip_text=b.accessibility_name
  ore_buttons.append(b)
 for i in m.Garment.STYLES.size()+1:
  plan_buttons.append(hit(Rect2(),"",m.preview_plan.bind(i)))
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
 sample.hide();casing.hide()
 for b in ore_buttons:b.hide()
 for b in plan_buttons:b.hide()
 running=false;active_job=""
 actuator.hide();set_process(false);shell_key.hide()
 for b in turns:b.hide()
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
 S.mark(m.print_button,glyph,WELL,22,13)
 for state in ["normal","hover","pressed","hover_pressed"]:
  var fill:=ink if state=="normal" else (ink.lightened(.19) if state=="hover" else ink.darkened(.15))
  var skin:=S.frame(fill,ink,12,4,12,2)
  skin.content_margin_left=44
  if visible:
   var down:bool=state in ["pressed","hover_pressed"]
   skin.border_width_bottom=2 if down else 5
   skin.border_color=ink.darkened(.35)
   skin.shadow_size=2 if down else 4
   skin.shadow_color=Color("030d16")
   skin.shadow_offset=Vector2(0,1 if down else 3)
   skin.content_margin_top=7 if down else 3
  m.print_button.add_theme_stylebox_override(state,skin)
  m.print_button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",WELL)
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
 levels.clear();ready_color.clear();slots.clear()
 var count:int=m.recipe_costs.size()
 var height:=360./maxi(1,ceili(count/2.))
 for i in count:
  var key:String=m.recipe_costs.keys()[i]
  var known:bool=is_instance_valid(m.workshop) and not m.workshop.inventory.is_empty()
  var held:int=m.workshop.units("material",key) if known else 0
  var cost:int=m.recipe_costs[key]
  var tone:=S.MUTED if not known else (S.AQUA if held>=cost else S.GOLD)
  ready_color.append(tone);levels.append(clampf(float(held)/maxi(cost,1),0.,1.))
  var r:=Rect2(838+(i%2)*204,158+floori(i/2.)*height,397 if count==1 else 193,height-12)
  slots.append(r)
  m.rows[i].show();m.amounts[i].show();m.ingredients[i].show()
  var x:=r.position.x;var y:=r.position.y
  var compact:=count>2
  var side:=minf(90.,r.size.y-38.) if compact else 180.
  var dy:=y+(r.size.y-side)*.5-14.
  if compact:
   place(m.ingredients[i],Rect2(x+3,dy,side,side))
   label(m.rows[i],Rect2(x+side+3,dy+side*.5-30,185-side,26),17,S.INK)
   label(m.amounts[i],Rect2(x+side+3,dy+side*.5-3,185-side,32),21,tone)
  else:
   place(m.ingredients[i],Rect2(r.get_center().x-side*.5,dy-26,side,side))
   label(m.rows[i],Rect2(x,y+26,r.size.x,36),24,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
   label(m.amounts[i],Rect2(x,r.end.y-117,r.size.x,48),30,tone,HORIZONTAL_ALIGNMENT_CENTER)
  var ore:int=m.Mine.METALS.find(key)
  if ore>=0 and m.missing_ore>=0 and held<cost and m.shortcut_button.visible and not m.shortcut_button.disabled:
   place(ore_buttons[ore],r);ore_buttons[ore].show()
  var region:Label=m.sources[i]
  region.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
  var px:=16 if compact else 17
  while region.visible and px>12 and region.get_theme_font("font").get_string_size(region.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-8:px-=1
  label(region,Rect2(x+3,r.end.y-(44 if compact else 63),r.size.x-6,24),px,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 if m.case_recipe():
  watch("material.Empty")
  return
 if m.part!=m.SET_PART:
  watch(m.Garment.STYLES[m.blueprint]+"."+m.Garment.SLOTS[m.part].to_lower())
 if m.available_parts.size()>1:selectors(541,292,202,"part")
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
  b.tooltip_text=m.item_text(m.Garment.NAMES[m.Garment.STYLES[m.blueprint]][i]) if i<m.SET_PART else "Full set"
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
 var count:int=m.uses_plans.size()
 if not count:return
 var pitch:=minf(232.,1195./count)
 for i in count:
  var x:=640.-pitch*count*.5+i*pitch
  var plan:int=m.uses_plans[i]
  var b:=plan_buttons[plan]
  place(b,Rect2(x+5,454,pitch-10,143))
  b.accessibility_name="Show "+m.rows[i].text+" recipes"
  b.visible=m.can_preview(plan)
  if plan==m.Garment.STYLES.size():m.ingredients[i].pigment(Color("b6b9aa"))
  else:m.ingredients[i].present(plan,0,false)
  m.ingredients[i].show();place(m.ingredients[i],Rect2(x+(pitch-86)*.5,456,86,80))
  m.rows[i].show();m.amounts[i].show()
  label(m.rows[i],Rect2(x,536,pitch,28),17,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
  label(m.amounts[i],Rect2(x,563,pitch,25),16,S.AQUA if b.visible else S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)

func refine():
 carousel(m.Mine.ORES.size() if m.refining() else m.Garden.PLANTS.size())
 tint=ICE if m.refining() else m.art.ink.lightened(.32)
 var capability:="refining_hours" if m.refining() else "extraction_hours"
 input_units=m.workshop.units("ore" if m.refining() else "botanical",m.sample_sku()) if m.workshop.inventory.has(capability) else -1
 sample.show();sample.specimen(m.sample_sku())
 place(m.art,Rect2(938,288,235,174))
 label(m.caption,Rect2(44,560,1192,43),18,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 label(m.heading,Rect2(890,457,332,48),23,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
 label(m.part_label,Rect2(417,451,446,40),19,tint,HORIZONTAL_ALIGNMENT_CENTER)
 place(m.print_button,Rect2(469,492,342,51))
 watch(m.job_key())
 selectors(640,421,161,"sample")
 shell_key.visible=m.can_make_shell() and m.shortcut_button.visible and not m.shortcut_button.disabled
 casing.visible=running and not m.rows[3].text.is_empty()
 place(sample,Rect2(66,323,138,126) if casing.visible else Rect2(101,291,244,167))

func selectors(x:int,y:int,offset:int,kind:String):
 for i in 2:
  var b:=turns[i]
  b.show();place(b,Rect2(x+(2*i-1)*offset-24,y-26,48,52))
  b.accessibility_name=("Next " if i else "Previous ")+kind

func draw_keys():
 for i in 2:
  var b:=turns[i]
  if not b.visible:continue
  var r:=b.get_rect()
  Hardware.plate(self,r,11,Color("08121a"),Hardware.STEEL)
  Hardware.plate(self,r.grow(-3),8,Color("48616a"),Color("203844"))
  var d:=Vector2.RIGHT*(2*i-1)
  var c:=r.get_center()
  draw_polyline(PackedVector2Array([c-d*4+Vector2.UP*8,c+d*5,c-d*4+Vector2.DOWN*8]),S.INK,3,true)

func watch(key:String):
 if not is_instance_valid(m.workshop):return
 var job:Dictionary=m.workshop.inventory.get("prints",{}).get(key,{})
 if job.is_empty():return
 var seconds:int=m.seconds_left(job)
 active_job=key;running=seconds>0
 actuator.visible=running
 set_process(running)
 actuator.queue_redraw()

func completion()->float:
 if active_job.is_empty() or not is_instance_valid(m.workshop):return -1.
 var job:Dictionary=m.workshop.inventory.get("prints",{}).get(active_job,{})
 var duration:float=m.queue.duration(active_job)
 if job.is_empty() or duration<=0.:return -1.
 return clampf(1.-m.seconds_left(job)/duration,0.,1.)

# The machine already refreshes its timer once per second. Only animate
# the moving part, leaving the catalogue, pictures and metalwork cached.
func _process(delta:float):
 if not is_visible_in_tree():return
 elapsed+=delta
 if elapsed<.066:return
 phase=fposmod(phase+elapsed*.54,1.);elapsed=0.
 actuator.queue_redraw()

func motion():
 if not running:return
 if m.processor:
  for x in [400.,739.]:
   for i in 3:
    var pos:=Vector2(x+10.+fposmod(phase+i/3.,1.)*116.,358.)
    actuator.draw_circle(pos,7.,Color(tint,.2),true,-1,true)
    actuator.draw_circle(pos,3.,tint,true,-1,true)
 else:
  var y:=290.-cos(phase*TAU)*74.
  for side:int in [-1,1]:
   var x:=541+side*156
   Hardware.plate(actuator,Rect2(x-12,y-10,24,20),4,Color("ffdda9"),Color("81482a"))
   actuator.draw_line(Vector2(x,y),Vector2(x-side*80,y),Color(S.AQUA,.18),9,true)
   actuator.draw_line(Vector2(x,y),Vector2(x-side*80,y),S.AQUA,2,true)
   Hardware.lamp(actuator,Vector2(x-side*9,y),S.AQUA)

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
  for plan in m.uses_plans:
   var b:=plan_buttons[plan]
   var r:=b.get_rect()
   box(r,FACE if b.visible else WELL,S.BG.lerp(S.AQUA,.53) if b.visible else S.LINE,13)
   if b.visible:S.Icons.draw(self,"next",r.end-Vector2(21,121),20,S.AQUA)
 else:draw_printer()
 draw_keys()

func ring(c:Vector2,rx:float,ry:float,tone:Color,weight:float):
 var arc:=PackedVector2Array()
 for i in 81:arc.append(c+Vector2(cos(i*TAU/80.)*rx,sin(i*TAU/80.)*ry))
 draw_polyline(arc,tone,weight,true)

func draw_printer():
 var tone:=S.AQUA if m.print_quote.is_empty() else S.GOLD
 Hardware.bezel(self,Rect2(286,110,511,313),21,Hardware.COPPER)
 dots(Rect2(390,211,313,155),tone,17)
 var origin:=Vector2(541,381)
 for i in range(14,-1,-1):
  ring(origin+Vector2(0,i),150.,17.,Color("3a5a65") if i==0 else Color("172932"),2.)
 ring(origin+Vector2(0,7),150.,17.,Color(tone,.57),2.)
 for i in 5:ring(origin,140.-i*25.,15.-i*2.6,Color(tone,.32),1.3)
 for side:int in [-1,1]:
  var x:=541+side*156
  Hardware.screw(self,Vector2(541+side*231,134),side*.72)
  Hardware.screw(self,Vector2(541+side*231,399),side*1.97)
  Hardware.vents(self,Vector2(541+side*201-16,165),5)
  Hardware.plate(self,Rect2(x-9,201,18,186),7,Color("7b9697"),Color("304455"))
  draw_line(Vector2(x,209),Vector2(x,383),Hardware.SHADOW,9)
  for i in 20:
   var y:=213+i*8
   draw_line(Vector2(x-5,y+1),Vector2(x+5,y-1),Hardware.STEEL,2,true)
   if i%2==0:draw_line(Vector2(x-side*16,y),Vector2(x-side*(28 if i%6==0 else 21),y),Color(tone,.57),1.5)
  for y in [198,369]:
   Hardware.plate(self,Rect2(x-16,y,32,17),4,Color("d9a571"),Color("6a3c2c"))
   draw_line(Vector2(x-12,y+7),Vector2(x+12,y+7),Hardware.SHADOW,2)
  var cx:=541+side*201
  Hardware.lamp(self,Vector2(cx,226),tone,not m.print_button.disabled or running)
  Hardware.vents(self,Vector2(cx-16,357),5)
  draw_line(Vector2(x-side*18,204),Vector2(x-side*81,204),tone,2,true)
 var cycle:=completion()
 if cycle>=0.:Hardware.meter(self,Rect2(411,403,260,6),cycle,32,S.AQUA)
 for i in slots.size():
  var r:=slots[i]
  var pigment:=ready_color[i]
  var ready:=levels[i]>=1.
  if i%2==0:
   var y:=r.get_center().y
   lead(PackedVector2Array([Vector2(838,y),Vector2(818,y),Vector2(797,clampf(y,196,404))]),pigment,ready)
  Hardware.plate(self,r,15,Hardware.STEEL if ready else pigment,Hardware.SHADOW)
  Hardware.plate(self,r.grow(-2),13,Color("213842"),Hardware.SHADOW)
  Hardware.plate(self,r.grow(-6),10,WELL,WELL.lerp(pigment,.1))
  for x in [r.position.x+22,r.end.x-52]:
   Hardware.plate(self,Rect2(x,r.position.y+2,30,8),2,Color("bcbbb0"),Color("445258"))
  if r.size.y>120:
   Hardware.lamp(self,Vector2(r.get_center().x,r.position.y+16),pigment,pigment!=S.MUTED)
  var plate:Control=m.ingredients[i]
  var pivot:=plate.get_rect().get_center()
  var radius:=plate.size.y*.44
  for level in 3:
   draw_circle(pivot,radius-level*5,Color(pigment,.045))
  if not m.sources[i].visible:
   var material:String=m.recipe_costs.keys()[i]
   var status:="In stock" if ready else ("Short by %d"%(int(m.recipe_costs[material])-m.workshop.units("material",material)) if pigment==S.GOLD else "Offline")
   center(Vector2(r.get_center().x,r.end.y-(26 if slots.size()>2 else 46)),status,r.size.x-12,16,pigment)
  var n:int=mini(20,m.recipe_costs.values()[i])
  Hardware.meter(self,Rect2(r.position.x+15,r.end.y-16,r.size.x-28,6),levels[i],maxi(n,1),pigment)

func draw_processor():
 var metal:bool=m.refining()
 var tone:=tint
 var extra:=casing.visible
 var collecting:bool=m.print_button.text.begins_with("Collect")
 for side:int in [-1,1]:
  var x:=640+side*417
  Hardware.bezel(self,Rect2(x-178,239,356,313),20)
  dots(Rect2(x-150,303,303,133),tone)
  for k in [-1,1]:
   Hardware.screw(self,Vector2(x+k*154,264),side*.7)
   Hardware.plate(self,Rect2(x+k*152-8,305,16,132),6,Color("557078"),Color("1b343e"))
   draw_line(Vector2(x+k*152,320),Vector2(x+k*152,421),Color(tone,.44),3.)
  draw_line(Vector2(x-127,289),Vector2(x+127,289),S.LINE,1.5)
  if not extra or side>0:
   for k in 3:ring(Vector2(x,439+k*4),124.,12.,Color(tone,.3-k*.08),2.)
  var left:=393. if side<0 else 733.
  Hardware.plate(self,Rect2(left,341,154,34),7,Hardware.STEEL,Hardware.SHADOW)
  Hardware.plate(self,Rect2(left,346,154,24),6,Hardware.SHADOW,Color(tone,.22))
  draw_line(Vector2(left+10,350),Vector2(left+144,350),Color(tone,.42),2.)
  for dx in [6,133]:
   Hardware.plate(self,Rect2(left+dx,335,15,46),3,Color("edc18d"),Color("79492d"))
   draw_line(Vector2(left+dx+5,336),Vector2(left+dx+5,379),Color("734822"),2)
  if not running:
   for i in 3:
    var ax:=left+57+i*20
    draw_polyline(PackedVector2Array([Vector2(ax-5,352),Vector2(ax+1,358),Vector2(ax-5,364)]),tone,2.5,true)
  var live:=input_units>0 if side<0 else collecting
  Hardware.lamp(self,Vector2(x-87,271),S.AQUA if live else S.GOLD,live or (side<0 and input_units==0 and not collecting))
 center(Vector2(223,278),"INPUT",284,17,S.MUTED)
 center(Vector2(1057,278),"OUTPUT",284,17,S.MUTED)
 if extra:
  var shells:int=m.workshop.units("material","Empty")
  for i in 2:
   var x:=135+i*176
   var count:=input_units if i==0 else shells
   var c:=S.AQUA if count>0 else S.GOLD
   box(Rect2(x-72,300,144,230),FACE,Color(c,.65))
   if i==1 and shell_key.visible:
    S.Icons.draw(self,"next",Vector2(x+48,320),22,S.GOLD)
   center(Vector2(x,474),m.sample_sku().capitalize() if i==0 else "Empty shell",135,20,S.INK)
   center(Vector2(x,508),"%d / 1"%count,132,21,c)
  center(Vector2(223,402),"+",34,27,S.INK)
 else:
  center(Vector2(223,489),m.sample_sku().capitalize(),298,24,S.INK)
  var supply:="1 sample" if input_units<0 else "Need 1   ·   In stock  %d"%input_units
  center(Vector2(223,523),"Processed" if collecting else supply,323,18,S.GOLD if input_units==0 and not collecting else S.MUTED)
 center(Vector2(1057,523),"1 cartridge   ·   "+("Metal" if metal else m.amounts[2].text),318,18,tone)
 var p:=Vector2(640,351)
 var cycle:=completion()
 for layer in [[107,Hardware.SHADOW],[103,Color("91a3a1")],[101,Color("324955")],[92,Color("b18862")],[89,Hardware.SHADOW],[84,FACE]]:
  draw_circle(p,layer[0],layer[1],true,-1,true)
 for i in 54:
  var d:=Vector2.UP.rotated(i*TAU/54.)
  draw_line(p+d*94,p+d*100,Color("071721"),2.3,true)
 var start:=-PI*1.23
 var span:=PI*1.46
 for i in 41:
  var d:=Vector2.from_angle(start+span*i/40.)
  draw_line(p+d*(65 if i%5==0 else 73),p+d*80,tone if i<=cycle*40 else Hardware.STEEL,2.4,true)
 if cycle>=0.:
  var d:=Vector2.from_angle(start+span*cycle)
  draw_colored_polygon(PackedVector2Array([p+d*83,p+d*58+d.orthogonal()*7,p+d*58-d.orthogonal()*7]),S.GOLD)
  center(Vector2(640,373),"%d%%"%floori(cycle*100),123,33,S.INK)
  center(Vector2(640,404),m.amounts[1].text+" cycle",118,16,S.MUTED)
 else:center(Vector2(640,385),m.amounts[1].text,149,30,S.INK)
 S.Icons.draw(self,"ore" if metal else "paint",Vector2(640,321),37,tone)
 Hardware.plate(self,Rect2(507,228,266,36),11,Color("476372"),Color("162b36"))
 center(Vector2(640,253),m.section.text,255,19,S.INK)
