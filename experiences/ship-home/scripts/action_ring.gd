# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Both rings use the same dead zone, sector order, and return-to-centre gesture.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const NIGHT=Color("071b26f5")
const TEAL=Color("83f4db")
const GOLD=Color("ffda91")
const PAPER=Color("f4f2dc")
const MUTED=Color("91b7bd")

# Holding a face button leaves the left thumb free. Ignore sticks already
# deflected by steering or running until they pass through neutral.
var left_ready:=false
var right_ready:=false
var source:=-1

func begin(left:Vector2,right:Vector2):
 source=-1;left_ready=left.length()<.32;right_ready=right.length()<.32

func aim(left:Vector2,right:Vector2)->Vector2:
 if left.length()<.32:left_ready=true
 if right.length()<.32:right_ready=true
 if source<0:
  if right_ready and right.length()>=.48:source=1
  elif left_ready and left.length()>=.48:source=0
 if source<0:return Vector2.ZERO
 var axis:=right if source==1 else left
 if axis.length()<.32:source=-1
 return axis

static func sector(axis:Vector2,count:int,previous:int=-1)->int:
 if count<=0 or axis.length()<(.32 if previous>=0 else .48):return -1
 var angle:=axis.angle()+PI*.5
 if previous>=0 and absf(angle_difference(previous*TAU/count,angle))<PI/count+.045:return previous
 return posmod(roundi(angle*count/TAU),count)

static func label(c:Control,p:Vector2,s:String,width:float,px:int,color:Color):
 var font=ThemeDB.fallback_font
 while px>13 and font.get_string_size(s,0,-1,px).x>width:px-=1
 c.draw_string(font,p-Vector2(width*.5,0),s,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)

static func paint(c:Control,rows:Array,selected:int,title:String,detail:String,hint:="Move stick   ·   Centre to cancel"):
 if rows.is_empty():return
 var centre:=c.size*.5
 var zoom:=clampf(minf(c.size.x/900.,c.size.y/720.),.55,1.46)
 c.draw_set_transform(centre,0,Vector2.ONE*zoom)
 var zero:=Vector2.ZERO
 c.draw_circle(zero,214,Color("08111e69"),true,-1,true)
 c.draw_circle(zero,208,NIGHT,true,-1,true)
 c.draw_arc(zero,203,0,TAU,128,Color("518488"),1.6,true)
 var arc:=TAU/rows.size()
 for i in rows.size():
  var row:Dictionary=rows[i]
  var angle:float=arc*i-PI*.5
  var hot:=selected==i
  var blocked:bool=row.get("reason","")!=""
  var tint:Color=(GOLD if blocked else TEAL) if hot else (MUTED if blocked else PAPER)
  var from_angle:=angle-arc*.5+.017
  var to_angle:=angle+arc*.5-.017
  c.draw_arc(zero,151,from_angle,to_angle,56,Color("235b60") if hot else Color("102f3b"),94,true)
  c.draw_arc(zero,201,from_angle,to_angle,56,tint if hot else Color("32525b"),5 if hot else 1,true)
  var pos:=Vector2.from_angle(angle)*150
  if row.has("texture"):
   c.draw_texture_rect(row.texture,Rect2(pos-Vector2(17,29),Vector2(34,34)),false,tint)
  else:Deck.Icons.draw(c,row.icon,pos-Vector2(0,11),31,tint)
  label(c,pos+Vector2(0,28),row.label,101,17,tint)
  if hot:c.draw_circle(Vector2.from_angle(angle)*96,4,tint,true,-1,true)
 c.draw_arc(zero,99,0,TAU,80,Color("679193"),1.7,true)
 var row:Dictionary={} if selected<0 else rows[selected]
 label(c,Vector2(0,-28),title,164,17,TEAL)
 label(c,Vector2(0,8),row.get("label","Choose"),176,23,PAPER)
 label(c,Vector2(0,38),detail,165,16,MUTED)
 var why:String=row.get("reason","")
 var text:=why if why!="" else ("Release to select" if selected>=0 else hint)
 var w:=maxf(190.,ThemeDB.fallback_font.get_string_size(text,0,-1,17).x+40)
 c.draw_style_box(Deck.frame(NIGHT,Color("426768"),4,4,16),Rect2(-w*.5,223,w,36))
 label(c,Vector2(0,247),text,w-12,17,GOLD if why else PAPER)
 c.draw_set_transform(zero)
