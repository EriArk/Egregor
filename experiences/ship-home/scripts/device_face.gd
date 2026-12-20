# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A small instrument over the live cabin. Layout is in the same 1280×720
## logical canvas as distribution and the repair tool, including hit targets.
const L=preload("game_language.gd")
const H=preload("instrument_hardware.gd")
const I=preload("repair_instrument.gd")
const S=preload("bridge_symbols.gd")
const X:=714.
const WIDTH:=518.
var buttons:Array[Rect2]=[]
var back:=Rect2()
var font:Font

func label(c,at:Vector2,s:String,px:int,tint:Color,width:float,align:=HORIZONTAL_ALIGNMENT_LEFT):
 while px>16 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
 c.draw_string(font,at,s,align,width,px,tint)

# The bay illustration uses the swept wings and paired pods of mission_deck.
static func craft(c,p:Vector2,buggy:bool):
 c.draw_set_transform(p)
 for i in range(-3,4):
  var y:=i*19.
  c.draw_line(Vector2(-70,y),Vector2(70,y),Color(c.LINE,.32),1)
  c.draw_line(Vector2(y,-60),Vector2(y,60),Color(c.LINE,.32),1)
 if buggy:
  H.plate(c,Rect2(-32,-50,64,100),10,c.TEXT,c.DIM)
  H.plate(c,Rect2(-27,-36,54,61),11,c.LINE,c.BG)
  for s in [-1,1]:
   for d in [-1,1]:
    H.plate(c,Rect2(42*s-10,d*34-18,20,36),6,H.STEEL,c.BG)
    for t in range(-2,3):c.draw_line(Vector2(42*s-8,d*34+6*t),Vector2(42*s+8,d*34+6*t-2),H.SHADOW,3)
   c.draw_line(Vector2(s*19,-47),Vector2(s*26,-47),c.AQUA,5,true)
   c.draw_line(Vector2(s*21,-22),Vector2(s*21,13),H.COPPER,3,true)
  c.draw_line(Vector2(-21,-15),Vector2(21,-15),c.HONEY,3,true)
  H.plate(c,Rect2(-28,30,56,16),4,H.COPPER,H.COPPER.darkened(.5))
 else:
  for s in [-1,1]:
   var wing:=PackedVector2Array([Vector2(s*10,-24),Vector2(s*58,20),Vector2(s*55,36),Vector2(s*10,24)])
   c.draw_colored_polygon(wing,c.LINE)
   c.draw_polyline(wing,c.AQUA,2,true)
   H.plate(c,Rect2(20*s-8,12,16,42),7,H.STEEL,c.BG)
   for j in 3:c.draw_line(Vector2(20*s-8,33+j*6),Vector2(20*s+8,33+j*6),H.COPPER,2,true)
   c.draw_line(Vector2(20*s-5,53),Vector2(20*s+5,53),c.AQUA,3,true)
  var hull:=PackedVector2Array([Vector2(0,-62),Vector2(16,-13),Vector2(17,40),Vector2(0,54),Vector2(-17,40),Vector2(-16,-13)])
  c.draw_colored_polygon(hull,c.TEXT)
  c.draw_line(Vector2(0,-54),Vector2(0,40),H.COPPER,2,true)
  H.plate(c,Rect2(-12,-27,24,55),12,H.STEEL,c.BG)
  c.draw_line(Vector2(-10,10),Vector2(10,10),H.COPPER,3,true)
 c.draw_set_transform(Vector2.ZERO)

static func tank(c,p:Vector2,ratio:float,tint:Color):
 H.plate(c,Rect2(p-Vector2(21,56),Vector2(42,13)),4,H.COPPER,H.SHADOW)
 H.plate(c,Rect2(p-Vector2(37,50),Vector2(74,108)),17,H.STEEL,c.LINE)
 H.plate(c,Rect2(p-Vector2(34,47),Vector2(68,102)),15,H.SHADOW,c.INSET)
 for i in 12:
  var y:=p.y+43-i*7.
  var fill:=clampf(12.*ratio-i,0.,1.)
  c.draw_rect(Rect2(p.x-25,y-5,50,5),c.LINE)
  if fill>0:c.draw_rect(Rect2(p.x-25,y-fill*5,50,5*fill),tint)
  c.draw_line(Vector2(p.x+40,y),Vector2(p.x+(52 if i%3==0 else 47),y),H.STEEL,2,true)

static func image(c,v:Dictionary,p:Vector2,tint:Color):
 var id:String=c.station
 if id in ["fighter-bay","buggy-bay"]:craft(c,p,id=="buggy-bay");return
 if id=="fuel-loop":tank(c,p,v.amount,tint);return
 if v.amount>=0.:
  c.draw_circle(p,68,H.SHADOW,true,-1,true)
  for i in 36:
   var start:=PI*.75+1.5*PI*i/36.
   c.draw_arc(p,60,start,start+.101,5,tint if i<roundi(36*v.amount) else c.LINE,7,true)
  if id.ends_with("-drive"):I.rotor(c,p,46.,tint,c.spin if id=="port-drive" else -c.spin)
  else:I.component(c,id,p,44.,tint)
 elif id=="shift-core":I.component(c,id,p,54.,tint)
 else:
  H.plate(c,Rect2(p-Vector2(51,43),Vector2(102,86)),12,H.STEEL,H.SHADOW)
  H.plate(c,Rect2(p-Vector2(49,41),Vector2(98,82)),10,c.LINE if not v.empty else c.BG,c.BG)
  for i in 6:c.draw_rect(Rect2(p.x-34+i*12,p.y+33,7,13),H.COPPER)
  S.draw(c,v.icon,p-Vector2(0,5),44,c.DIM if v.empty else tint)

func draw(c,v:Dictionary,options:Array,selected:int,armed:bool,press_time:float):
 font=L.font_for(L.current())
 var ink:Color=c.ROSE if v.alert else c.AQUA
 var body:=164 if v.stats.size()>1 or v.amount>=0 else 139
 var bins:int=v.bins.size()*38
 var in_body:bool=v.stats.is_empty() and v.bins.is_empty()
 var detail:=32 if v.detail!="" else 0
 var msg_px:=21
 var note_h:=0
 if v.note!="" and not in_body:
  while msg_px>17 and font.get_multiline_string_size(v.note,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-90,msg_px).y>64:msg_px-=1
  note_h=ceili(font.get_multiline_string_size(v.note,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-90,msg_px).y)+14
 var height:=111+body+detail+note_h+bins+options.size()*65
 var top:=floorf(335.-height*.5)
 var rect:=Rect2(X,top,WIDTH,height)
 H.plate(c,rect.grow(9),27,Color("05131d35"),Color("010a1270"))
 H.plate(c,rect,22,H.COPPER.lightened(.20),H.COPPER.darkened(.56))
 H.plate(c,rect.grow(-3),20,Color("29434b"),Color("0f242f"))
 H.plate(c,rect.grow(-8),16,Color("34555d"),Color("1c3640"))
 for xx in [rect.position.x+19,rect.end.x-19]:
  for yy in [rect.position.y+19,rect.end.y-19]:H.screw(c,Vector2(xx,yy),xx*.03+yy*.05)
 H.lamp(c,Vector2(X+40,top+46),ink,not v.empty)
 label(c,Vector2(X+59,top+55),v.name,29,c.TEXT,WIDTH-232)
 back=Rect2(rect.end.x-161,top+21,131,49)
 H.plate(c,back,11,c.LINE,c.INSET)
 S.draw(c,"back",back.position+Vector2(24,25),21,c.AQUA)
 label(c,back.position+Vector2(42,32),L.t("Cancel" if armed else "Back","devices"),19,c.TEXT,82)
 var field:=Rect2(X+22,top+81,WIDTH-44,body+detail+note_h+bins)
 H.bezel(c,field,16)
 var middle:=field.position.y+body*.5+2
 image(c,v,Vector2(X+104,middle),ink)
 var y:float=middle-28.*(v.stats.size()-1)
 if in_body:
  var txt_h:=font.get_multiline_string_size(v.note,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-234,20).y
  c.draw_multiline_string(font,Vector2(X+194,y-txt_h*.5+16),v.note,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-234,20,-1,c.HONEY if v.alert else c.DIM)
 for row in v.stats:
  var color:Color=c.HONEY if row[3] else c.AQUA
  var right:=minf(font.get_string_size(row[1],HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+4,128.)
  label(c,Vector2(X+193,y+3),row[0],20,c.TEXT,WIDTH-247-right)
  label(c,Vector2(X+WIDTH-41-right,y+3),row[1],23,color,right,HORIZONTAL_ALIGNMENT_RIGHT)
  if row[2]>=0.:H.meter(c,Rect2(X+194,y+16,WIDTH-235,8),row[2],20,color)
  y+=56.
 y=field.position.y+body-4
 if detail>0:
  label(c,Vector2(X+47,y+17),v.detail,21,c.HONEY,WIDTH-94)
  y+=detail
 for bin in v.bins:
  var tint:Color=bin[2] if bin.size()>2 else c.DIM
  c.draw_line(Vector2(X+47,y-5),Vector2(X+WIDTH-47,y-5),Color(c.LINE,.6),1)
  S.draw(c,"ore" if bin.size()>2 else "user",Vector2(X+59,y+12),23,tint)
  label(c,Vector2(X+86,y+20),L.t(bin[0],"devices"),20,c.TEXT,WIDTH-205)
  label(c,Vector2(X+WIDTH-119,y+20),str(bin[1]),22,tint,78,HORIZONTAL_ALIGNMENT_RIGHT)
  y+=38.
 if note_h:
  c.draw_multiline_string(font,Vector2(X+45,y+17),v.note,HORIZONTAL_ALIGNMENT_LEFT,WIDTH-90,msg_px,-1,c.HONEY if v.alert else c.DIM)
 buttons.clear()
 for i in options.size():
  var focus:=i==selected
  var tint:Color=(c.HONEY if armed else c.AQUA) if focus else H.STEEL
  var b:=Rect2(X+32,field.end.y+11+i*65,WIDTH-64,55)
  buttons.append(b)
  H.plate(c,b,13,H.SHADOW,H.STEEL)
  var move:=3 if press_time>0 and focus else 0
  var pad:=Rect2(b.position+Vector2(3,2+move),b.size-Vector2(6,7+move))
  H.plate(c,pad,10,tint.lightened(.22),tint.darkened(.26))
  H.plate(c,pad.grow(-2),8,tint if focus else c.LINE,tint.darkened(.12) if focus else c.INSET)
  S.draw(c,options[i][1],pad.position+Vector2(34,24),27,c.BG if focus else tint)
  label(c,pad.position+Vector2(60,32),L.t(options[i][2],"devices"),23,c.BG if focus else c.TEXT,pad.size.x-82)
