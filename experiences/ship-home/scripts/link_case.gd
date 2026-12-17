# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Field link shell. The case is a separate cached canvas so typing, voice
## activity and contact updates do not redraw all the metal and rubber trim.
const D=preload("res://addons/avatar/deck_ui.gd")
const BOUNDS=Vector2(1066,572)
const BRASS=Color("d69957")
signal scrolled(channel:int,step:int)
var held:=-1
var repeat_at:=0
var lit:=false

func _ready():
 mouse_filter=MOUSE_FILTER_IGNORE
 for channel in 2:
  for i in 2:
   var key:=Button.new()
   key.size=Vector2(46,63)
   key.position=Vector2(-31 if channel==0 else 967,210+66*i)
   key.focus_mode=FOCUS_NONE;key.flat=true
   key.mouse_default_cursor_shape=CURSOR_POINTING_HAND
   key.tooltip_text=("Contacts" if channel==0 else "Screen")+("  ↑" if i==0 else "  ↓")
   for part in ["normal","hover","pressed","hover_pressed","focus"]:
    key.add_theme_stylebox_override(part,StyleBoxEmpty.new())
   add_child(key)
   var n:=channel*2+i
   key.draw.connect(rocker.bind(key,n))
   key.button_down.connect(press.bind(n))
   key.button_up.connect(release)
   key.mouse_entered.connect(key.queue_redraw)
   key.mouse_exited.connect(key.queue_redraw)
 visibility_changed.connect(release)
 set_process(false)

func power(value:bool):
 if value==lit:return
 lit=value;queue_redraw()

func press(n:int):
 held=n;repeat_at=Time.get_ticks_msec()+350;set_process(true)
 scrolled.emit(n/2,1 if n%2 else -1)

func release():
 held=-1;set_process(false)

func _process(_dt):
 if held>=0 and Time.get_ticks_msec()>=repeat_at:
  repeat_at=Time.get_ticks_msec()+94
  scrolled.emit(held/2,1 if held%2 else -1)

func rocker(b:Button,n:int):
 var down:=b.button_pressed
 var accent:Color=BRASS if n>1 else D.AQUA
 var r:=Rect2(4,3 if down else 0,38,61)
 b.draw_style_box(D.frame(Color("111f26"),Color("060e13"),0,0,10,2),r)
 var tone:=Color("274149") if n<2 else Color("996242")
 if b.is_hovered():tone=tone.lightened(.15)
 b.draw_style_box(D.frame(tone,accent.darkened(.25),0,0,8,1),r.grow(-3))
 var dir:=1 if n%2 else -1
 var highlight:=Color("ffecbc") if n>1 else Color("9ddedc")
 if not down:
  b.draw_line(Vector2(11,5),Vector2(35,5),Color(highlight,.55),1.6,true)
  b.draw_line(Vector2(10,55),Vector2(36,55),Color("09162092"),2.5,true)
 var c:=r.get_center()+Vector2(0,dir*9)
 for j in 4:
  var p:=r.get_center()+Vector2(-11,(13-j*3)*-dir)
  b.draw_line(p,p+Vector2(22,0),Color("040f1685"),2)
  b.draw_line(p+Vector2.DOWN,p+Vector2(22,1),Color("fff9cf56"),1)
 b.draw_polyline(PackedVector2Array([c+Vector2(-8,-dir*3),c+Vector2(0,dir*4),c+Vector2(8,-dir*3)]),Color.WHITE if down else Color("ffefca") if n>=2 else D.AQUA,2.6,true)

# Vertical light falloff across a radiused panel. No offscreen render target.
func plate(r:Rect2,radius:float,top:Color,bottom:Color):
 var points:=PackedVector2Array()
 var colors:=PackedColorArray()
 for corner in 4:
  var center:=Vector2(r.end.x-radius if corner in [0,1] else r.position.x+radius,r.position.y+radius if corner in [0,3] else r.end.y-radius)
  for j in 9:
   var p:=center+Vector2.from_angle((corner-1+j/8.)*PI*.5)*radius
   points.append(p);colors.append(top.lerp(bottom,(p.y-r.position.y)/r.size.y))
 draw_polygon(points,colors)

func screw(p:Vector2,angle:float):
 draw_set_transform(p,angle)
 for layer in [[6.8,"102129"],[5.1,"818987"],[4.1,"b6afa0"],[2.7,"343f40"]]:
  draw_circle(Vector2.ZERO,layer[0],Color(layer[1]),true,-1,true)
 draw_line(Vector2(-3.8,0),Vector2(3.8,0),Color("1e292b"),1.5,true)
 draw_set_transform(Vector2.ZERO)

func _draw():
 var case_rect:=Rect2(-31,2,1044,548)
 var shadow:=D.frame(Color("10191e"),Color("06121b"),0,0,58,4)
 shadow.shadow_size=24;shadow.shadow_color=Color("000000a6");shadow.shadow_offset=Vector2(0,13)
 draw_style_box(shadow,case_rect)
 plate(case_rect,57,Color("9dada4"),Color("08151d"))
 plate(case_rect.grow(-3),54,Color("284653"),Color("13242d"))
 # Recessed hand grips with exposed metal end caps.
 for side in 2:
  var x:float=947 if side else -35
  plate(Rect2(x,36,70,479),30,Color("13242e"),Color("070f14"))
  plate(Rect2(x+3,40,64,470),27,Color("475454"),Color("1c3038"))
  var cx:float=990 if side else -8
  for end in [57,390]:
   plate(Rect2(cx-21,end,42,110),15,Color("152c33"),Color("101d26"))
   for j in 11:
    var a:=Vector2(cx-12,end+14+j*8)
    draw_line(a,a+Vector2(24,0),Color("081218"),4,true)
    draw_line(a+Vector2.DOWN*2,a+Vector2(24,2),Color("74847c8a"),1,true)
  for j in 4:
   var strip:=cx+(16-j*2)*(-1 if side else 1)
   draw_line(Vector2(strip,52),Vector2(strip,496),Color("040e17",.14-j*.03),2,true)
  for y in [184,367]:screw(Vector2(cx,y),side*1.34+.42)
  plate(Rect2(cx-23,203,46,145),15,Color("030d13"),Color("526269"))
 # A narrow copper gasket separates the outer frame from the floating glass.
 var rim:=Rect2(9,0,964,552)
 plate(rim,51,Color("ffe5a3"),Color("795044"))
 plate(rim.grow(-3),48,Color("624644"),Color("edb66f"))
 plate(rim.grow(-6),45,Color("60787b"),Color("1b303a"))
 plate(rim.grow(-9),42,Color("375962"),Color("213c48"))
 for side in 2:
  var x:=9 if not side else 967
  # Metal catches the cabin light in bands around the long bevel.
  for i in 83:
   var p:=Vector2(x,65+i*5)
   var k:=pow(maxf(0.,cos(i*.114+.8*side-1.4)),5.)
   draw_rect(Rect2(p,Vector2(6,5)),Color("ffe4aa",k*.57))
   draw_rect(Rect2(p+Vector2(6,0),Vector2(2,5)),Color("fff9cb",k*.26))
 plate(rim.grow(-17),34,Color("081016"),Color("648080"))
 plate(rim.grow(-20),31,Color("030d16"),Color("102530"))
 plate(Rect2(37,29,908,494),23,Color("132f3b"),Color("081b27"))
 # Fine reflection on top glass and a row of inset speaker vents.
 draw_line(Vector2(73,30),Vector2(910,30),Color("c8ffec6b"),1.4,true)
 for side in 2:
  for i in 13:
   var p:=Vector2((144 if not side else 717)+i*10,537)
   draw_line(p+Vector2(-1,4),p+Vector2(2,-2),Color("7a9792"),4,true)
   draw_line(p+Vector2(-1,3),p+Vector2(2,-3),Color("081a21"),4,true)
 for x in [43,939]:
  for y in [24,528]:screw(Vector2(x,y),x*.01+y*.002)
 for i in 3:
  var p:=Vector2(76+i*16,16)
  var light:Color=(D.AQUA if lit else BRASS) if i==0 else Color("52676c")
  draw_circle(p,5.5,Color("0d2128"),true,-1,true)
  if not i:
   for j in 4:draw_circle(p,10-j*1.6,Color(light,.07))
  draw_circle(p,3.4,light,true,-1,true)
 for i in 4:
  var p:=Vector2(860+i*13,20)
  draw_line(p,p+Vector2(6,-9),BRASS,6,true)
 # Recessed maker's plate.
 plate(Rect2(341,526,300,20),8,Color("0c1b20"),Color("547177"))
 plate(Rect2(343,528,296,16),6,Color("24404b"),Color("142931"))
 draw_string(ThemeDB.fallback_font,Vector2(346,540),"O C T O F O X     /     F I E L D    L I N K",HORIZONTAL_ALIGNMENT_CENTER,290,11,Color("e1d4af"))
