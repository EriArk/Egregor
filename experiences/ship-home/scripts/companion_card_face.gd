# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The curved cream enamel and the little brass strip follow the new
## physical dock. Leave the left half free for the real cabin camera.
const L=preload("game_language.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const I=preload("bridge_symbols.gd")
const H=preload("instrument_hardware.gd")
const RETURN:=Rect2(1084,74,116,49)
const PAPER:=Color("ffefcf")
const GOLD:=Color("e8b76d")
const BEAD:=Color("d18d51")
const SLATE:=Color("163a42")
const DARK:=Color("0d242b")
const INK:=Color("153e42")
const MINT:=Color("83edcf")
const OFF:=Color("a7c9bf")
var font:Font
var semibold:=FontVariation.new()
var card:=Rect2(653,54,577,628)

func choose_font():
 font=L.font_for(L.current())
 semibold.base_font=font
 semibold.variation_embolden=.604

func box(c:Control,r:Rect2,colour:Color,edge:Color,rad:int,w:=1):
 c.draw_style_box(Deck.frame(colour,edge,0,0,rad,w),r)

func text(c:Control,s:String,r:Rect2,px:int,colour:Color,big:=false,align:=HORIZONTAL_ALIGNMENT_LEFT):
 var f:Font=semibold if big else font
 while px>13 and f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x:px-=1
 var top:=r.position+Vector2(0,(r.size.y-f.get_height(px))*.5+f.get_ascent(px))
 c.draw_string(f,top,s,align,r.size.x,px,colour)

func paragraph(c:Control,line:String,area:Rect2):
 var px:=23
 var size:=font.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,area.size.x,px)
 while size.y>area.size.y and px>16:
  px-=1
  size=font.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,area.size.x,px)
 c.draw_multiline_string(font,area.position+Vector2(0,font.get_ascent(px)+(area.size.y-size.y)*.5),line,HORIZONTAL_ALIGNMENT_LEFT,area.size.x,px,-1,INK)

func button(panel,k:int)->Rect2:
 if panel.screen=="name":
  return Rect2(707+244*k,257,228,52)
 var h:=minf(66.,442./maxi(1,panel.entries.size())-7.)
 var top:float=159.+(442.-panel.entries.size()*(h+7.))*.39
 return Rect2(686,top+k*(h+7.),510,h)

func emblem(c:Control,p:Vector2):
 # A tiny copper-and-glass version of the silhouette on the nameplate.
 c.draw_circle(p,26,Color("0a1d24"))
 c.draw_arc(p,25,0.,TAU,64,BEAD,2.,true)
 for s in [-1.,1.]:
  c.draw_colored_polygon(PackedVector2Array([p+Vector2(s*4,-6),p+Vector2(s*16,-15),p+Vector2(s*14,4),p+Vector2(0,14)]),Color("f48a44"))
  c.draw_line(p+Vector2(s*4,-8),p+Vector2(s*6,-15),MINT,2.6,true)
  c.draw_line(p+Vector2(s*14,4),p+Vector2(s,12),PAPER,3.,true)
 box(c,Rect2(p-Vector2(14,6),Vector2(28,12)),INK,INK,6)
 for s in [-1.,1.]:c.draw_circle(p+Vector2(s*6,.0),2.8,MINT)

func rod(c:Control,panel,reach:int):
 # Match the 4–17 m windup range. A short brass rule, a float at the
 # suggested distance and the number remain visible without colour.
 var r:=Rect2(250,520,327,69)
 box(c,r.grow(2),Color("6f402c"),BEAD,20)
 box(c,r,SLATE,Color("67938d"),18)
 var x:=r.position.x+48.
 var y:=r.position.y+31.
 var end:=x+13*13.
 var at:=x+13*(reach-4)
 I.draw(c,"fish",r.position+Vector2(24.,34.),25,MINT)
 c.draw_line(Vector2(x,y),Vector2(end,y),OFF,2.,true)
 for j in 14:
  var p:=Vector2(x+13*j,y)
  c.draw_line(p,p+Vector2(0,11 if j in [0,6,13] else 6),OFF,1.75,true)
 for v in [4,10,17]:
  text(c,str(v),Rect2(x+13*(v-4)-16,y+10.,32,23),14,PAPER,false,HORIZONTAL_ALIGNMENT_CENTER)
 c.draw_line(Vector2(at,y-20),Vector2(at,y+13),GOLD,3.,true)
 c.draw_circle(Vector2(at,y-5),8.,INK)
 c.draw_circle(Vector2(at,y-5),6.,GOLD)
 c.draw_arc(Vector2(at,y-5),3.5,0.,PI,10,PAPER,4.,true)
 text(c,panel.t(panel.Questions.Pier.CAST)%reach,Rect2(end+17.,r.position.y+1.,78.,66.),24,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)

func paint(panel):
 var c:Control=panel.paper
 if font==null:choose_font()
 var nameplate:String=panel.link.memory.name_for()
 var title:String=panel.t({"notes":"Hints & memory","forget":"Forget shared trips","ask":"Ask","find":"Show me","preferences":"Settings","sound":"Voice & sound","name":"Name"}.get(panel.screen,""))
 var index:int=panel.row
 var show_tip:bool=panel.screen=="find" and index<panel.entries.size()
 var line:String=panel.t(panel.notice)
 if show_tip:
  line=panel.t(panel.link.facts.instruction(panel.entries[index].id.get_slice("/",1)))
 var dark:=Color("06131b")
 c.draw_rect(Rect2(-500,-500,2280,1720),Color(dark,.12))
 box(c,Rect2(card.position+Vector2(.0,9.),card.size),Color(dark,.55),Color(dark,.0),46)
 H.plate(c,card,41,Color("fee2ae"),Color("965e40"))
 box(c,card.grow(-3),Color("164147"),Color("583827"),39,2)
 H.plate(c,card.grow(-8),35,Color("25575a"),Color("102e36"))
 emblem(c,Vector2(711,100))
 text(c,nameplate if title=="" else title,Rect2(750,69,324,60),29,PAPER,true)
 box(c,RETURN,Color("14383e"),Color("5a8580"),22)
 I.draw(c,"back",RETURN.position+Vector2(22,24),19,MINT)
 text(c,panel.t("Back"),Rect2(1119,76,73,45),18,PAPER)
 c.draw_line(Vector2(687,142),Vector2(1194,142),Color(GOLD,.47),1.25)
 for k in panel.entries.size():
  var item:Dictionary=panel.entries[k]
  var r:=button(panel,k)
  var picked:bool=k==index and not panel.keys.visible and not panel.input.has_focus()
  var colour:=INK if picked else PAPER
  var accent:=Color("0d7066") if picked else MINT
  if picked:
   H.plate(c,r,19,Color("fff8df"),Color("efcd95"))
   box(c,r.grow(2),Color.TRANSPARENT,BEAD,20,2)
  else:box(c,r,Color("143239"),Color("426363"),17)
  var cy:=r.get_center().y
  c.draw_circle(Vector2(r.position.x+33,cy),18,Color("c4e6ce") if picked else Color("214a4e"))
  I.draw(c,item.icon,Vector2(r.position.x+33,cy),23,accent)
  var extra:String=item.value
  var width:=r.size.x-(112 if r.size.x>300 else 81) if extra=="" else 209.
  text(c,item.title,Rect2(r.position.x+66,r.position.y,width,r.size.y),21,colour,picked)
  if extra!="":
   text(c,extra,Rect2(r.position.x+278,r.position.y,188,r.size.y),19,accent,false,HORIZONTAL_ALIGNMENT_RIGHT)
  if r.size.x>300:I.draw(c,"next",Vector2(r.end.x-24,cy),19,accent)
 if panel.screen=="name" and not panel.keys.visible:
  I.draw(c,"controller",Vector2(933,433),86,Color(OFF,.44))
 if panel.screen=="sound" and panel.entries.size()<3:I.draw(c,"listen",Vector2(942,473),92,Color(OFF,.43))
 for i in 2:
  text(c,panel.t("Back" if i else "Choose"),Rect2(751+i*264,618,158,50),18,PAPER)
 for side in [-1,1]:
  var pin:=Vector2(942+259*side,613)
  c.draw_circle(pin,4,GOLD);c.draw_line(pin-Vector2(2,1),pin+Vector2(2,1),INK,1.)
 if line!="":
  var distance:bool=panel.screen=="ask" and panel.asked=="pier" and panel.answers.has("pier") and panel.answers.pier.reach>0
  var balloon:=Rect2(53,509,540,174) if distance else Rect2(53,531,540,133)
  box(c,balloon.grow(4),Color("593923"),Color(BEAD,.76),34,2)
  box(c,balloon,PAPER,Color("ffe9b6"),31,2)
  var y:=balloon.position.y+5.
  c.draw_colored_polygon(PackedVector2Array([Vector2(185,y),Vector2(221,y-28.),Vector2(225,y)]),PAPER)
  if distance:rod(c,panel,panel.answers.pier.reach)
  text(c,nameplate,Rect2(78,538,163,34) if distance else Rect2(80,541,460,34),18,Color("9b4b28"),true)
  paragraph(c,line,Rect2(80,592 if distance else 571,482,83))
