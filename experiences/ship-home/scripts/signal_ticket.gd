# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## One decoded call. The dial and the channel strip stay off this page.
const Paper=preload("station_paper.gd")
const Metal=preload("instrument_hardware.gd")
const ACCENT={"rescue":Color("ffa38c"),"power":Color("ffdb83"),"recorder":Color("c6baff"),"assay":Color("78edd3")}
const ACCEPT=Rect2(805,530,360,64)
const LATER=Rect2(462,530,316,64)
var pc
var packet:Dictionary={}
var later_button:Button
var turners:Array[Button]=[]

func setup(computer,later:Callable):
 pc=computer
 hide()
 for i in 2:
  var b:=hit(Rect2(398+i*70,19,57,54),"Next call" if i else "Previous call",turn.bind(1 if i else -1))
  turners.append(b)
 later_button=pc.button("Later",later)
 add_child(later_button)
 pc.desk.style_button(later_button,LATER,"clock")
 for state in ["normal","hover","pressed","hover_pressed"]:
  var fill:=Color("f5e8d1") if state=="normal" else Color("ffd7be")
  var shape:=S.frame(fill,Color("d9b997"),10,0,30,2)
  shape.content_margin_left=39
  later_button.add_theme_stylebox_override(state,shape)

func turn(step:int):
 pc.select(posmod(pc.index+step,pc.items.size()-1))

func present(row:Dictionary):
 packet=row
 for b in turners:b.visible=pc.items.size()>2
 pc.desk.style_button(pc.action,ACCEPT,"assigned",true)
 pc.action.add_theme_font_size_override("font_size",26)
 pc.notice.position=Vector2(80,630);pc.notice.size=Vector2(1100,39)
 if not pc.action.disabled:pc.notice.text=""
 show();queue_redraw()

func reset():
 if not visible:return
 hide();packet={}
 pc.action.remove_theme_font_override("font")
 pc.action.add_theme_font_size_override("font_size",20)
 pc.action.clip_text=false
 S.button(pc.action,"next",S.AQUA)
 pc.action.position=Vector2(879,608);pc.action.size=Vector2(357,49)
 pc.notice.position=Vector2(44,615);pc.notice.size=Vector2(800,61)

func label(at:Vector2,s:String,width:int,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 Paper.print_at(self,at,s,width,px,tint,align,900)

func _draw():
 if not visible or packet.is_empty():return
 for i in 2:
  var b:=turners[i]
  if b.visible:
   box(b.get_rect(),FACE,S.LINE,13)
   S.Icons.draw(self,"next" if i else "back",b.get_rect().get_center(),25,S.AQUA)
 var job:Dictionary=packet.plan
 var a=pc.ship.flight.avionics
 var tone:Color=ACCENT[job.family]
 var badge:String={"rescue":"sos","power":"chat","recorder":"radio","assay":"scan"}[job.family]
 var r:=Paper.FRAME
 box(r,Paper.CREAM,Paper.RULE,35,2)
 Metal.plate(self,Rect2(79,122,339,492),27,Color("21404a").lerp(tone,.15),Color("102631"))
 illustration(job,tone)
 S.Icons.draw(self,badge,Vector2(133,174),32,tone)
 label(Vector2(162,183),packet.name,240,25,tone)
 label(Vector2(103,524),"Reward",289,21,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 label(Vector2(103,574),"%d credits"%job.fee,289,41,Paper.SUN,HORIZONTAL_ALIGNMENT_CENTER)
 var caller:String=job.sender+"   /   "+a.CATALOG[packet.source].name
 if job.sender=="Unknown":caller="Origin unknown"
 label(Vector2(462,166),caller,423,22,Paper.HEAD)
 Paper.pill(self,Rect2(916,135,249,44),Paper.SOFT)
 label(Vector2(920,164),"Saved in Journal",241,20,Paper.DARK,HORIZONTAL_ALIGNMENT_CENTER)
 label(Vector2(459,226),job.title,706,44,Paper.DARK)
 var message:String=job.message if job.sender=="Unknown" else "“"+job.message+"”"
 Paper.lines(self,Rect2(462,245,701,92),message,24,Paper.TEXT,700)
 draw_dashed_line(Vector2(462,350),Vector2(1165,350),Paper.RULE,2.,8.)
 var kit:="EVA suit"
 if job.family=="power":kit+=" + repair tool"
 if job.seats:kit+=" + %d free seat%s"%[job.seats,"s" if job.seats>1 else ""]
 var task:String={"power":"Repair at","rescue":"Rescue at","recorder":"Investigate","assay":"Collect at"}[job.family]
 for i in 2:
  var x:=462+i*372
  var c:=Vector2(x+25,409)
  draw_circle(c,25,Paper.SOFT if i==0 else Paper.BLUE,true,-1,true)
  S.Icons.draw(self,"pin" if i==0 else "station",c,30,Paper.HEAD)
  label(Vector2(x+65,400),task if i==0 else "Return to",263,19,Paper.MUTED)
  label(Vector2(x+65,430),a.CATALOG[job.port if i else job.target].name,265,25,Paper.DARK)
 S.Icons.draw(self,"next",Vector2(801,409),25,Paper.MUTED)
 S.Icons.draw(self,"bag",Vector2(477,482),23,Paper.HEAD)
 label(Vector2(503,490),"Requires  "+kit,650,21,Paper.HEAD)

# Stamped receiver art, specific to each signal. No stock portraits or photos.
func illustration(job:Dictionary,tone:Color):
 var p:=Vector2(249,348)
 for i in 44:
  var u:=Vector2.from_angle(i*2.399)*sqrt(i/44.)*151.
  draw_circle(p+u,1.+(i%4)*.38,Color(tone,.32),true,-1,true)
 for i in range(7,0,-1):draw_circle(p,70+i*9,Color(tone,.038),true,-1,true)
 for radius in [115.,132.]:
  draw_arc(p,radius,-1.72,3.98,96,Color(tone,.28),1.6,true)
  draw_circle(p+Vector2.from_angle(3.98)*radius,3,tone,true,-1,true)
 draw_set_transform(p,-.24 if job.family=="rescue" else 0.)
 match job.family:
  "rescue":
   Metal.plate(self,Rect2(-53,-91,106,182),45,Color("ffefcf"),Color("dc8674"))
   box(Rect2(-47,-81,94,150),Color("183444"),Color("f9c59c"),39,4)
   box(Rect2(-34,-65,68,67),Color("518594"),Color("92d4d1"),30,3)
   draw_circle(Vector2(0,-36),14,Paper.CREAM,true,-1,true)
   draw_arc(Vector2(0,-4),15,PI,TAU,18,Paper.CREAM,11,true)
   S.Icons.draw(self,"plus",Vector2(0,33),44,tone)
   for side in [-1,1]:box(Rect2(58*side-6,-34,12,87),tone,Color("873c42"),6)
  "power":
   for i in 4:
    draw_arc(Vector2(0,-32),29+i*17,-.74,.74,36,tone,5.,true)
    draw_arc(Vector2(0,-32),29+i*17,PI-.74,PI+.74,36,tone,5.,true)
   draw_polyline(PackedVector2Array([Vector2(-38,68),Vector2(0,-30),Vector2(38,68)]),Paper.CREAM,9,true)
   for y in [9,32,56]:draw_line(Vector2(-6-y*.38,y),Vector2(6+y*.38,y),Paper.CREAM,5,true)
   Metal.plate(self,Rect2(-58,62,116,19),9,Paper.CREAM,tone)
   draw_circle(Vector2(0,-32),18,tone,true,-1,true)
   draw_circle(Vector2(0,-32),10,Paper.CREAM,true,-1,true)
  "recorder":
   for i in 3:
    var pts:=PackedVector2Array()
    for j in 141:
     var theta:=TAU*j/140.
     pts.append(Vector2.from_angle(theta)*(69.+16.*sin(theta*5.+i*1.7)))
    draw_polyline(pts,[tone,Color("88eee0"),Color("ffd695")][i],3.,true)
   label(Vector2(-45,25),"?",90,76,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
  "assay":
   for i in 3:
    draw_set_transform(p+Vector2((i-1)*45,abs(i-1)*19),(i-1)*.41)
    var ink:Color=[Color("bbabff"),Color("7dcfff"),tone][i]
    draw_colored_polygon(PackedVector2Array([Vector2(-28,-23),Vector2(0,-91),Vector2(30,-20),Vector2(19,40),Vector2(0,74),Vector2(-24,40)]),ink)
    draw_colored_polygon(PackedVector2Array([Vector2(-28,-23),Vector2(0,-91),Vector2(2,-8)]),Paper.CREAM)
    draw_colored_polygon(PackedVector2Array([Vector2(2,-8),Vector2(30,-20),Vector2(19,40),Vector2(0,74)]),ink.darkened(.35))
 draw_set_transform(Vector2.ZERO)
