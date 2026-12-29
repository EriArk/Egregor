# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A small field notebook beside the real fox. Leave the stand and its
## gyroscope visible. Only Home draws dialogue across the bottom of the view.
const Paper=preload("res://scripts/world_paper.gd")
const I=preload("bridge_symbols.gd")
const COUNT:=6
const PITCH:=66.
const RETURN:=Rect2(1080,66,132,54)
const FIELD:=Rect2(654,146,558,62)
const KEYS:=Vector2(651,304)
const UP:=Rect2(1080,625,61,49)
const DOWN:=Rect2(1151,625,61,49)
const TITLES:={"notes":"Hints & memory","forget":"Forget shared trips","ask":"Ask","find":"Show me","preferences":"Settings","sound":"Voice & sound","name":"Name"}

func button(panel,k:int)->Rect2:
 if panel.screen=="name":return Rect2(654+284*k,222,274,61)
 if k<panel.first or k>=panel.first+COUNT:return Rect2()
 return Rect2(654,139+(k-panel.first)*PITCH,558,60)

func value_tag(r:Rect2)->Rect2:
 return Rect2(r.end.x-251,r.position.y+8,241,44)

func step_at(r:Rect2,p:Vector2)->int:
 # The left chevron belongs to the value, not the midpoint of the row.
 var tag:=value_tag(r)
 return -1 if p.x<tag.position.x+41. else 1

func keyboard(keys):
 # The shared composer refreshes its own selection after every edit.
 # Override only these buttons, leaving its alphabet and key actions intact.
 var normal:=Paper.frame(Paper.PAPER,Paper.RULE,1,1,11,1)
 var chosen:=Paper.frame(Paper.SELECTED,Paper.HONEY,1,1,11,3)
 for i in keys.get_child_count():
  var b:=keys.get_child(i) as Button
  b.mouse_filter=Control.MOUSE_FILTER_IGNORE
  b.add_theme_font_override("font",Paper.face(900))
  b.add_theme_color_override("font_color",Paper.HEAD if i==keys.cursor else Paper.DARK)
  b.add_theme_stylebox_override("normal",chosen if i==keys.cursor else normal)

func emblem(c:Control,p:Vector2):
 # Copper ears, two lit horns and a teal visor from the charging stand.
 c.draw_circle(p,29.,Paper.PEACH,true,-1,true)
 for s in [-1.,1.]:
  c.draw_line(p+Vector2(s*4,-7),p+Vector2(s*7,-18),Paper.HEAD,3.,true)
  c.draw_circle(p+Vector2(s*7,-18),3.,Paper.CREAM,true,-1,true)
  c.draw_colored_polygon(PackedVector2Array([p+Vector2(s*4,-6),p+Vector2(s*20,-15),p+Vector2(s*16,5),p+Vector2(0,18)]),Color("df793c"))
  c.draw_line(p+Vector2(s*15,6),p+Vector2(0,17),Paper.CREAM,4.,true)
 Paper.pill(c,Rect2(p-Vector2(16,6),Vector2(32,14)),Paper.HEAD)
 for s in [-1.,1.]:c.draw_circle(p+Vector2(s*7,1),3.,Paper.CREAM,true,-1,true)

func arrow(c:Control,at:Vector2,dir:Vector2,colour:Color):
 var side:=dir.orthogonal()*6.
 c.draw_polyline(PackedVector2Array([at-dir*3.+side,at+dir*3.,at-dir*3.-side]),colour,3.,true)

func rod(c:Control,panel,r:Rect2,reach:int):
 # The float is at the suggested cast on the same 4–17 m scale as the rod.
 var x:=r.position.x+65.
 var y:=r.position.y+34.
 var pitch:=26.
 I.draw(c,"fish",r.position+Vector2(31.,39.),31,Paper.HEAD)
 c.draw_line(Vector2(x,y),Vector2(x+pitch*13,y),Paper.HEAD,2.,true)
 for j in 14:
  var p:=Vector2(x+pitch*j,y)
  c.draw_line(p,p+Vector2(0,10 if j in [0,6,13] else 6),Paper.HEAD,2.,true)
 for v in [4,10,17]:
  Paper.print_at(c,Vector2(x+pitch*(v-4)-18,y+30.),str(v),36,17,Paper.DARK,HORIZONTAL_ALIGNMENT_CENTER)
 var at:=Vector2(x+pitch*(reach-4),y)
 c.draw_line(at-Vector2(0,20),at+Vector2(0,13),Paper.GOLD,3.,true)
 c.draw_circle(at-Vector2(0,5),9.,Paper.GOLD,true,-1,true)
 c.draw_circle(at-Vector2(0,5),6.,Paper.SUN,true,-1,true)
 var tag:=Rect2(r.end.x-125,y-17,108,43)
 Paper.pill(c,tag,Paper.HEAD)
 Paper.print_at(c,tag.position+Vector2(6,29),panel.t(panel.Questions.Pier.CAST)%reach,96,22,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)

func entry(c:Control,panel,k:int):
 var item:Dictionary=panel.entries[k]
 var r:=button(panel,k)
 var chosen:bool=k==panel.row and not panel.hover_back and not panel.keys.visible and not panel.input.has_focus()
 var danger:bool=item.id=="clear"
 var down:bool=panel.contact==item.id and not panel.scrolled
 var ink:=Paper.HEAD if chosen else Paper.DARK
 Paper.row(c,r,chosen,panel.keys.visible,danger,20)
 var icon:=r.position+Vector2(32,30)
 var tint:Color=Paper.PEACH if danger else Paper.LIGHTS[k%Paper.LIGHTS.size()]
 c.draw_circle(icon,21.,Paper.HEAD if down else tint,true,-1,true)
 I.draw(c,item.icon,icon,24,Paper.CREAM if down else Paper.ROSE if danger else Paper.HEAD)
 var start:=r.position+Vector2(64,37)
 var width:=r.size.x-81.
 if item.value!="":
  width=235.
  var tag:=value_tag(r)
  var adjustable:bool=item.id in panel.ADJUST
  Paper.pill(c,tag,Paper.CREAM if chosen else Paper.SOFT)
  if adjustable:
   arrow(c,tag.position+Vector2(17,22),Vector2.LEFT,Paper.HEAD)
   arrow(c,tag.end-Vector2(17,22),Vector2.RIGHT,Paper.HEAD)
  var side:=31 if adjustable else 9
  Paper.print_at(c,tag.position+Vector2(side,29),item.value,tag.size.x-2*side,20,Paper.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
 elif panel.screen!="name":
  width-=30.
  arrow(c,r.end-Vector2(25,30),Vector2.RIGHT,Paper.HEAD)
 Paper.print_at(c,start,item.title,width,22,ink,HORIZONTAL_ALIGNMENT_LEFT,950 if chosen else 850)

func paint(panel):
 var c:Control=panel.paper
 var mem=panel.link.memory
 var nameplate:String=mem.name_for()
 var title:String=panel.t(TITLES.get(panel.screen,""))
 var sub:=nameplate
 if title=="":
  title=nameplate
  sub=panel.t(mem.NATURES[mem.option_for("character")])+"  ·  "+panel.t("Quiet until docking" if mem.option_for("hush") else mem.MODES[mem.option_for("presence")])
 var line:String=panel.t(panel.notice)
 if panel.screen=="find" and panel.row<panel.entries.size() and panel.notice=="Which station shall I show you?":
  line=panel.t(panel.link.facts.instruction(panel.entries[panel.row].id.get_slice("/",1)))
 var count:int=mini(panel.entries.size(),COUNT)
 var scroll:bool=panel.entries.size()>COUNT
 var lower:=139.+PITCH*count
 if panel.screen=="name":lower=499. if panel.keys.visible else 292.
 var tip:=Rect2(654,lower+3.,558,78)
 var footer:=649. if scroll else lower+(114. if line!="" else 34.)
 var card:=Rect2(631,49,604,footer+37.-49.)
 Paper.card(c,card,Paper.CREAM,34)
 emblem(c,Vector2(684,93))
 Paper.print_at(c,Vector2(726,90),title,343,27,Paper.HEAD,HORIZONTAL_ALIGNMENT_LEFT,950)
 Paper.print_at(c,Vector2(727,116),sub,341,18,Paper.MUTED)
 Paper.row(c,RETURN,panel.hover_back,false,false,24)
 I.draw(c,"back",RETURN.position+Vector2(24,27),22,Paper.HEAD)
 Paper.print_at(c,RETURN.position+Vector2(42,34),panel.t("Back"),78,19,Paper.DARK)
 c.draw_line(Vector2(654,129),Vector2(1212,129),Paper.RULE,1.5,true)
 for k in range(panel.first,panel.first+count):entry(c,panel,k)
 if line!="":
  Paper.card(c,tip,Paper.PEACH if panel.screen=="forget" or panel.notice=="Could not save. Try again." else Paper.FERN,19,false)
  if panel.screen=="ask" and panel.asked=="pier" and panel.answers.has("pier") and panel.answers.pier.reach>0 and panel.notice==panel.Questions.answer(panel.link.facts,panel.answers.pier):
   rod(c,panel,tip,panel.answers.pier.reach)
  else:
   Paper.lines(c,tip.grow_individual(-15,-7,-15,-6),line,20,Paper.DARK,800)
 var prompts=panel.link.ship.prompts
 var hints:=Rect2(654,footer-24,402 if scroll else 558,48)
 Paper.pill(c,hints,Paper.HEAD)
 var center:=hints.get_center()
 Paper.hint(c,Vector2(hints.position.x+18,center.y),prompts.glyph("ui_accept"),panel.t("Choose"),prompts.gamepad)
 Paper.hint(c,Vector2(center.x+8,center.y),prompts.glyph("ui_cancel"),panel.t("Back"),prompts.gamepad)
 if not scroll:return
 var rail:=Rect2(1219,142,7,PITCH*COUNT-12.)
 Paper.pill(c,rail,Paper.RULE)
 var unit:float=rail.size.y/panel.entries.size()
 Paper.pill(c,Rect2(rail.position+Vector2(0,panel.first*unit),Vector2(7,COUNT*unit)),Paper.SEA)
 for down in [false,true]:
  var r:=DOWN if down else UP
  var edge:bool=panel.first+COUNT>=panel.entries.size() if down else panel.first==0
  Paper.row(c,r,panel.contact==("down" if down else "up"),edge)
  arrow(c,r.get_center(),Vector2.DOWN if down else Vector2.UP,Paper.MUTED if edge else Paper.HEAD)
