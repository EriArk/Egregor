# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## Only the visible page of offers gets hit areas. Selecting a ticket never
## accepts it. The computer still owns the live action, payment and map.
const COLUMNS:=3
const PER_PAGE:=6
const OFFICE:=[S.AQUA,Color("ffad90"),Color("c7b3ff"),Color("85cffe")]
var pc
var filters:Array[Button]=[]
var cards:Array[Button]=[]
var prev:Button
var next:Button
var first:=0
var bold:=FontVariation.new()
var mapped:=false

func setup(computer):
 pc=computer
 bold.base_font=ThemeDB.fallback_font;bold.variation_embolden=.5
 var desk=pc.desk
 for i in desk.DESKS.size():
  var filter_button:=hit(Rect2(42+301*i,86,290,68),desk.DESKS[i],desk.filter.bind(i))
  filters.append(filter_button)
 for i in PER_PAGE:
  var b:=hit(Rect2(),"",choose.bind(i))
  b.gui_input.connect(wheel)
  cards.append(b)
 prev=hit(Rect2(1184,166,52,82),"Previous offers",turn.bind(-1))
 next=hit(Rect2(1184,295,52,82),"Next offers",turn.bind(1))

func choose(slot:int):
 if first+slot<pc.items.size():pc.select(first+slot)

func turn(delta:int):
 var target:=first+PER_PAGE*delta
 if target>=0 and target<pc.items.size():pc.select(target)

func wheel(e:InputEvent):
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  pc.step(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
  get_viewport().set_input_as_handled()

func present():
 first=pc.index-pc.index%PER_PAGE
 for i in filters.size():filters[i].disabled=pc.desk.counts[i]==0
 var count:int=mini(PER_PAGE,pc.items.size()-first)
 var pages:bool=pc.items.size()>PER_PAGE
 var pitch:float=(1142. if pages else 1205.)/clampi(count,1,COLUMNS)
 for i in cards.size():
  var b:=cards[i]
  b.visible=i<count
  if not b.visible:continue
  var row:Dictionary=pc.items[first+i]
  b.accessibility_name=row.name+"  "+row.measure
  b.position=Vector2(42+(i%COLUMNS)*pitch,166+111*floori(float(i)/COLUMNS))
  b.size=Vector2(pitch-11,211 if count<=3 else 100)
 prev.visible=pages;next.visible=pages
 prev.disabled=first==0;next.disabled=first+count>=pc.items.size()
 # Preserve the existing wreck plans, routes and transport diagrams.
 mapped=pc.previews.visible and pc.previews.get_child_count()>0
 pc.detail.visible=mapped
 pc.title.hide();pc.figures.hide();pc.description.hide()
 pc.reference_slide.hide();pc.slide_caption.hide()
 if mapped:
  var height:float=pc.previews.get_child(0).custom_minimum_size.y
  pc.detail.position=Vector2(604,493-height*.5);pc.detail.size=Vector2(616,height)
 queue_redraw()

func strong(p:Vector2,caption:String,width:float,px:int,colour:Color):
 while px>14 and bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
 draw_string(bold,p,caption,HORIZONTAL_ALIGNMENT_LEFT,width,px,colour)

func _draw():
 if not visible or pc.page!=pc.BOARD or pc.items.is_empty():return
 var desk=pc.desk
 var right:=836. if pc.services_button.visible else 1078.
 text(Vector2(404,43),pc.latest_label.text,right-404,20,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 text(Vector2(404,69),pc.atlas_count.text,right-404,17,S.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in filters.size():
  var r:=filters[i].get_rect()
  var selected:bool=desk.selected==i
  var tint:Color=OFFICE[i]
  var ink:=S.BG if selected else (S.MUTED if filters[i].disabled else S.INK)
  box(r,tint if selected else S.BG.lerp(tint,.085),tint if selected else S.LINE,15)
  if i==0:S.Icons.draw(self,"list",r.position+Vector2(36,34),34,ink)
  else:
   draw_circle(r.position+Vector2(38,34),28,Color(S.BG,.52))
   draw_texture_rect(desk.CAST[i],Rect2(r.position+Vector2(9,5),Vector2(58,58)),false)
  strong(r.position+Vector2(77,42),desk.DESKS[i]+" jobs" if i==0 else desk.DESKS[i],156,22,ink)
  draw_circle(r.position+Vector2(258,34),19,Color(S.BG,.68))
  center(r.position+Vector2(258,41),str(desk.counts[i]),36,18,tint)
 for i in cards.size():
  if cards[i].visible:ticket(cards[i].get_rect(),pc.items[first+i],first+i==pc.index)
 if prev.visible:
  center(Vector2(1210,278),"%d / %d"%[1+floori(float(first)/PER_PAGE),ceili(float(pc.items.size())/PER_PAGE)],56,16,S.MUTED)
  for b in [prev,next]:
   var r:Rect2=b.get_rect()
   box(r,FACE,S.LINE)
   S.Icons.draw(self,"back" if b==prev else "next",r.get_center(),26,S.LINE if b.disabled else S.AQUA)
 details(pc.items[pc.index])

func ticket(r:Rect2,row:Dictionary,selected:bool):
 var office:int=row.get("office",0)
 var tone:Color=OFFICE[office]
 var status:String=pc.desk.DESKS[office].to_upper()
 var pay:=""
 var line:String=row.measure
 if row.has("shipment"):
  var lot:Dictionary=row.shipment
  pay="%d cr"%lot.fee
  status=["FREIGHT","RESERVED","ON BOARD","PAID"][lot.stage]
  line="%d × %s"%[lot.units,lot.cargo]
  if lot.stage==2:line+="   →   "+str(pc.ship.flight.avionics.CATALOG[lot.dest].name)
 elif row.has("plan"):
  pay="%d cr"%row.plan.fee
  line=row.measure.rsplit("·",true,1)[0].trim_suffix("   ")
  if row.active:status="ACTIVE"
 elif str(row.id).begins_with("sounding-"):
  pay="%d cr"%pc.ship.flight.avionics.world.CHART_FEE
 if row.get("suggested",false):status="SUGGESTED"
 if row.id=="orbit-release" or row.get("operation")=="release":
  tone=S.ROSE;status="CANCEL"
 var edge:=S.GOLD if selected else S.BG.lerp(tone,.31)
 box(r,S.BG.lerp(tone,.22 if selected else .085),edge,14,3 if selected else 1)
 var p:=r.position
 var tall:=r.size.y>150
 var mid:=p+Vector2(39,r.size.y*.5)
 var cx:=p.x+79
 var y:=p.y+26
 if tall:
  mid=Vector2(p.x+51,p.y+58)
  cx=p.x+22;y+=91
 draw_circle(mid,36 if tall else 27,tone)
 S.Icons.draw(self,row.get("symbol","ticket"),mid,43 if tall else 31,S.BG)
 var span:=r.end.x-cx-17
 strong(Vector2(cx,y),status,span-95,15,S.GOLD if row.get("suggested",false) else tone)
 if pay!="":
  var origin:=Vector2(r.end.x-107,p.y+(28 if tall else 8))
  box(Rect2(origin,Vector2(94,28)),Color("0a1c2a"),Color(S.GOLD,.3),14)
  center(origin+Vector2(47,20),pay,88,17,S.GOLD)
 strong(Vector2(cx,y+(34 if tall else 30)),row.name,span,24 if tall else 21,S.INK)
 text(Vector2(cx,y+(67 if tall else 56)),line,span,18,S.MUTED)
 if tall:draw_dashed_line(p+Vector2(103,70),Vector2(r.end.x-18,p.y+70),Color(tone,.37),1.5,5)

func details(row:Dictionary):
 var tint:Color=OFFICE[row.get("office",0)]
 box(Rect2(42,389,1194,208),WELL,S.LINE,17)
 box(Rect2(42,416,6,153),tint,tint,3)
 var max_width:=513. if mapped else 1138.
 strong(Vector2(68,431),pc.title.text,max_width,29,S.INK)
 var summary:String=pc.figures.text
 if row.has("plan"):
  # Progress and fee are on the ticket above. Use the detail slot for requirements.
  summary="EVA suit and repair tool" if row.plan.family=="power" else "EVA suit"
  if row.active and pc.ship.flight.avionics.world.orbital.ready():summary="Ready for handover"
 text(Vector2(68,462),summary,max_width,20,tint)
 var body:String=pc.description.text
 var font:=ThemeDB.fallback_font
 var px:=20
 while px>14 and font.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,max_width,px).y>112:px-=1
 draw_multiline_string(font,Vector2(68,472+font.get_ascent(px)),body,HORIZONTAL_ALIGNMENT_LEFT,max_width,px,-1,S.INK)
