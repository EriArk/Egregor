# SPDX-License-Identifier: GPL-3.0-or-later
# Board, burner, steam, flip and guides adapted from Mise, copyright 2026 juw12.
# MIT notice and revision in assets/mise. All coordinates local to the counter.
extends RefCounted
const D=preload("terminal_style.gd")
const FLIP=.45
var g
var flip:=0.
var previous:=0.

func oval(p:Vector2,extent:Vector2,shade:Color):
 var poly:=PackedVector2Array()
 for i in 40:poly.append(p+Vector2.from_angle(TAU*i/40.)*extent)
 g.draw_colored_polygon(poly,shade)

func cuts():
 # Show ideal spacing, but keep the player's cut positions and score.
 for i in int(g.action.cuts):
  var n:float=(i+1.)/(g.action.cuts+1.)
  if g.marks.any(func(v):return absf(v-n)<.035):continue
  var x:=313.+(n-.5)*260
  g.draw_dashed_line(Vector2(x,214),Vector2(x,317),Color("fff2bcbe"),2,6,true)
  g.draw_colored_polygon(PackedVector2Array([Vector2(x,321),Vector2(x-6,331),Vector2(x+6,331)]),D.GOLD)

func steam(p:Vector2,amount:float,width:float):
 if amount<.02:return
 for i in 5:
  var ph:=fmod(g.stage_time*.35+i/5.,1.)
  var x:float=sin(ph*6+i*2)*width*.3+(i-2)*width*.18
  oval(p+Vector2(x,-ph*118),Vector2(13+ph*21,8+ph*14),Color(1.,.98,.88,.23*amount*(1-ph)))

func pan():
 var done:float=previous if flip>FLIP*.5 else g.level
 for i in 13:
  var t:=fmod(g.stage_time*1.54+i*.381,1.)
  var at:=Vector2(292+cos(i*2.4)*(86+16*t),269+sin(i*2.4)*43-100.*t*(1.-t))
  g.draw_circle(at,1.+fmod(i,2),Color(1.,.88,.6,.86*(1.-t)))
 steam(Vector2(289,247),minf(1.,done),168)
 g.box(Rect2(72,370,134,31),D.SURFACE,D.LINE,10)
 g.text(Vector2(84,392),"Side %d / %d"%[g.parts.size()+1,int(g.action.sides)],111,18,D.INK)
 for i in 3:
  var r:=heat_rect(i)
  var hot:bool=g.heat==i
  g.box(r,D.SELECTED if hot else D.SURFACE,D.GOLD if hot else D.LINE,10)
  g.center(r.get_center()+Vector2(0,5),["Low","Medium","High"][i],91,15,D.GOLD if hot else D.MUTED)
 g.meter(g.level,.62,.88)

func heat_rect(i:int)->Rect2:
 return Rect2(216+109*i,370,103,31)

func boil():
 if g.opened:
  for bubble in 9:
   var phase:=fmod(g.stage_time*.9+bubble*.31,1.)
   g.draw_arc(g.CENTER+Vector2(cos(bubble*2.4)*53,8-phase*27),2+phase*4,0,TAU,16,Color(1,.98,.85,1-phase),1.5,true)
 steam(Vector2(313,224),.94,176)
 g.meter(g.level/1.4,.78/1.4,1./1.4)
