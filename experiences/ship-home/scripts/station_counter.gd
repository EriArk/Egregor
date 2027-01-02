# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## Public counters use the port's paper and the computer's original action.
## This layer only selects a row. A ticket, charter or field order still
## has to be confirmed on the real button, with the server/helm checks intact.
const P=preload("res://scripts/world_paper.gd")
const PaperSpread=preload("paper_spread.gd")
const Services=preload("res://scripts/services_paper.gd")
const INK:=P.DARK
const PLUM:=Color("704f86")
const OCEAN:=Color("2b6480")
const HONEY:=Color("855124")
const RUST:=Color("9a4e3a")
var message:=""
var counter_spread:PaperSpread

func arrange_counter(height:=396.,spread:PaperSpread=null):
 if not pc.ship.prompts.device_changed.is_connected(queue_redraw):pc.ship.prompts.device_changed.connect(queue_redraw)
 pc.detail.hide()
 pc.account.hide()
 counter_spread=spread
 var action_rect:=spread.action if spread else P.ACTION
 var shelf:=spread.shelf if spread else P.SHELF
 pc.action.position=action_rect.position
 pc.action.size=action_rect.size
 first=pc.index-pc.index%capacity
 var count:=mini(capacity,pc.items.size()-first)
 var pitch:=(height+12.)/maxi(count,1)
 if count==1 and not spread:pitch=minf(pitch,204.)
 for i in buttons.size():
  var b:=buttons[i]
  b.visible=i<count
  if not b.visible:continue
  var row:Dictionary=pc.items[first+i]
  b.accessibility_name=row.name+"  "+row.measure
  b.position=P.GRID+Vector2(0,i*pitch)
  b.size=Vector2(shelf.size.x-2*P.INSET,pitch-12)
 for i in 2:
  var b:=arrows[i]
  b.visible=pc.items.size()>capacity
  b.disabled=first==0 if i==0 else first+count>=pc.items.size()
  var start:=shelf.end.x-P.INSET-171. if spread else 515.
  b.size=Vector2(46,46);b.position=Vector2(start+i*125,134)
 message=pc.notice.text
 queue_redraw()

func _process(_dt:float):
 if is_visible_in_tree() and pc.notice.text!=message:
  message=pc.notice.text;queue_redraw()

func port_sign(words:String)->String:
 return preload("res://scripts/game_language.gd").t(Services.t(words),"port-signs")

func title_width(reserved:=Rect2())->float:
 var width:=349. if arrows[0].visible else 525.
 if reserved.has_area():width=minf(width,reserved.position.x-P.LIST_GAP-157.)
 return width

func paper(heading:String,symbol:String,location:String,extra:Array=[],reserved:=Rect2()):
 var port:bool=pc.page in [pc.PORT_MAP,pc.WORKS]
 P.backdrop(self,not pc.ship.outside and pc.page!=pc.PORT_MAP)
 if counter_spread:
  P.draw_sheet(self,counter_spread.shelf)
  P.draw_sheet(self,counter_spread.details,true)
 else:P.panels(self,port)
 var w:=minf(452. if pc.instrument==pc.exchange and pc.exchange.sales.visible else 650.,P.face().get_string_size(location,0,-1,21).x+70.)
 P.pill(self,Rect2(P.HEADER.position,Vector2(w,48)),P.HEAD,P.CREAM,2)
 S.Icons.draw(self,"pin",Vector2(95,46),23,P.CREAM)
 P.print_at(self,Vector2(117,53),location,w-65,21,P.CREAM)
 P.balance(self,pc.atlas_count.text)
 P.badge(self,Vector2(122,157),symbol)
 if counter_spread:
  var width:=counter_spread.shelf.end.x-P.INSET-157.-(181. if arrows[0].visible else 0.)
  PaperSpread.label(self,Rect2(157,121,width,72),Services.t(heading),30,P.HEAD,1000,HORIZONTAL_ALIGNMENT_LEFT)
 else:P.print_at(self,Vector2(157,167),Services.t(heading),title_width(reserved),30,P.HEAD,0,1000)
 if arrows[0].visible:
  for i in 2:
   var b:=arrows[i]
   P.pill(self,b.get_rect(),P.PAPER)
   S.Icons.draw(self,"next" if i else "back",b.get_rect().get_center(),23,P.RULE if b.disabled else P.HEAD)
  P.print_at(self,Vector2(arrows[0].position.x+47.,164),"%d / %d"%[1+first/capacity,ceili(float(pc.items.size())/capacity)],76,18,INK,1)
 Services.footer(self,extra)

func tile(i:int,title:String,sub:String,icon:String,pastel:Color,ink:Color,tag:="") -> Rect2:
 var r:=buttons[i].get_rect()
 var current:bool=first+i==pc.index
 P.row(self,r,current,false,false,22)
 var h:=r.size.y
 var c:=Vector2(r.position.x+clampf(h*.51,34,61),r.get_center().y)
 var radius:=clampf(h*.34,19.,41.)
 draw_circle(c,radius,pastel,true,-1,true)
 if icon!="":S.Icons.draw(self,icon,c,radius*1.19,ink)
 var x:=c.x+radius+16
 var width:=r.end.x-x-20
 if tag!="":
  var tw:=minf(164.,P.face().get_string_size(tag,0,-1,18).x+31)
  width-=tw+10
  P.pill(self,Rect2(r.end.x-tw-14,c.y-17,tw,34),pastel)
  P.print_at(self,Vector2(r.end.x-tw-8,c.y+6),tag,tw-12,18,ink,1)
 P.print_at(self,Vector2(x,c.y-2),title,width,25 if h>=80 else 21,INK,0,1000)
 P.print_at(self,Vector2(x,c.y+(29 if h>110 else 22)),sub,width,20 if h>=80 else 17,P.HEAD if current else P.MUTED,0,800)
 return Rect2(c-Vector2.ONE*radius,Vector2.ONE*radius*2.)

func heading(label:String,symbol:String,tone:=P.PEACH,ink:=HONEY):
 draw_circle(Vector2(803,157),23,tone,true,-1,true)
 S.Icons.draw(self,symbol,Vector2(803,157),28,ink)
 P.print_at(self,Vector2(839,166),label,342,28,P.HEAD,0,1000)

func divider(y:float):
 draw_dashed_line(Vector2(780,y),Vector2(1181,y),P.RULE,2.,6.)

func note(fallback:="",ink:=P.MUTED):
 draw_note(message if message!="" else fallback,ink)

func draw_note(words:String,ink:=P.MUTED):
 if words.is_empty():return
 var r:=Rect2(780,474,401,54 if pc.action.visible else 110)
 P.lines(self,r,words,18,RUST if pc.action.visible and pc.action.disabled else ink)

func centered(x:float,y:float,value:String,width:float,px:int,ink:=INK):
 P.print_at(self,Vector2(x-width*.5,y),value,width,px,ink,1)

# The three personal collections use a horizontal index. Keep the button
# geometry, maps and live estimates owned by the corresponding desk.
func prepare_archive():
 if not pc.ship.prompts.device_changed.is_connected(queue_redraw):pc.ship.prompts.device_changed.connect(queue_redraw)
 pc.account.hide()
 pc.detail.hide()
 pc.action.position=Vector2(827,598)
 pc.action.size=Vector2(386,52)
 message=pc.notice.text
 queue_redraw()

func archive(title:String,symbol:String,subtitle:String):
 P.backdrop(self,not pc.ship.outside)
 P.pill(self,Rect2(67,22,438,48),P.HEAD,P.CREAM,2)
 P.Icons.draw(self,symbol,Vector2(99,46),27,P.CREAM)
 P.print_at(self,Vector2(130,55),title,352,25,P.CREAM)
 P.print_at(self,Vector2(519,54),subtitle,393,20,P.CREAM,HORIZONTAL_ALIGNMENT_RIGHT)
 if pc.page!=pc.TROPHIES:P.balance(self,pc.atlas_count.text)
 var hints:Array=[]
 if arrows[0].visible:
  hints.append(["tab_pair","Shelves" if pc.page==pc.TROPHIES else "Pages"])
  for i in 2:
   var b:=arrows[i]
   P.pill(self,b.get_rect(),P.PAPER)
   P.Icons.draw(self,"back" if i==0 else "next",b.get_rect().get_center(),26,P.RULE if b.disabled else P.HEAD)
 if pc.items.size()>1:hints.push_front(["horizontal","Select"])
 Services.footer(self,hints)
 if message!="":
  var w:=734 if pc.action.visible else 1146
  P.pill(self,Rect2(67,598,w,52),P.CREAM)
  P.lines(self,Rect2(90,600,w-46,48),Services.t(message),18,P.HEAD)

func archive_row(i:int,icon:String,title:String,subtitle:String,tint:Color):
 var r:=buttons[i].get_rect()
 P.row(self,r,first+i==pc.index,false,false,19)
 archive_stamp(r.position+Vector2(39,47),icon,tint,24)
 P.print_at(self,r.position+Vector2(76,42),title,r.size.x-89,21,P.DARK)
 P.print_at(self,r.position+Vector2(76,70),subtitle,r.size.x-89,18,tint)

func archive_stamp(at:Vector2,key:String,tint:Color,radius:float):
 draw_circle(at,radius,tint.lerp(P.CREAM,.81),true,-1,true)
 P.Icons.draw(self,key,at,radius*1.22,tint)

func journey(r:Rect2,origin:String,dest:String,tint:Color):
 var mid:=r.get_center()-Vector2(0,16)
 var gap:=r.size.x*.25
 draw_dashed_line(mid-Vector2(gap,0),mid+Vector2(gap,0),Color(tint,.55),3.,7.)
 archive_stamp(mid,"next",tint,23)
 for i in 2:
  var stop:=mid+Vector2(gap*(2*i-1),0)
  draw_circle(stop,15,P.CREAM)
  draw_circle(stop,12,tint,false,3.,true)
  draw_circle(stop,5,tint)
  centered(stop.x,stop.y+40,dest if i else origin,gap*1.9,21,P.DARK)
