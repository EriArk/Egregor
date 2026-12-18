# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## Public counters use the port's paper and the computer's original action.
## This layer only selects a row. A ticket, charter or field order still
## has to be confirmed on the real button, with the server/helm checks intact.
const P=preload("station_paper.gd")
const INK:=P.DARK
const PLUM:=Color("704f86")
const OCEAN:=Color("2b6480")
const HONEY:=Color("855124")
const RUST:=Color("9a4e3a")
var message:=""

func arrange_counter(height:=396.):
 if not pc.ship.prompts.device_changed.is_connected(queue_redraw):pc.ship.prompts.device_changed.connect(queue_redraw)
 pc.detail.hide()
 pc.account.hide()
 pc.action.position=P.ACTION.position
 pc.action.size=P.ACTION.size
 var px:=22
 while px>15 and P.face().get_string_size(pc.action.text,0,-1,px).x>P.ACTION.size.x-59:px-=1
 pc.action.add_theme_font_size_override("font_size",px)
 first=pc.index-pc.index%capacity
 var count:=mini(capacity,pc.items.size()-first)
 var pitch:=(height+12.)/maxi(count,1)
 if count==1:pitch=minf(pitch,204.)
 for i in buttons.size():
  var b:=buttons[i]
  b.visible=i<count
  if not b.visible:continue
  var row:Dictionary=pc.items[first+i]
  b.accessibility_name=row.name+"  "+row.measure
  b.position=P.GRID+Vector2(0,i*pitch)
  b.size=Vector2(P.SHELF.size.x-2*P.INSET,pitch-12)
 for i in 2:
  var b:=arrows[i]
  b.visible=pc.items.size()>capacity
  b.disabled=first==0 if i==0 else first+count>=pc.items.size()
  b.size=Vector2(46,46);b.position=Vector2(515+i*125,134)
 message=pc.notice.text
 queue_redraw()

func _process(_dt:float):
 if is_visible_in_tree() and pc.notice.text!=message:
  message=pc.notice.text;queue_redraw()

func paper(heading:String,symbol:String,location:String):
 P.backdrop(self);P.panels(self)
 var w:=minf(650.,P.face().get_string_size(location,0,-1,21).x+70.)
 P.pill(self,Rect2(P.HEADER.position,Vector2(w,48)),P.HEAD,P.CREAM,2)
 S.Icons.draw(self,"pin",Vector2(95,46),23,P.CREAM)
 P.print_at(self,Vector2(117,53),location,w-65,21,P.CREAM)
 P.balance(self,pc.atlas_count.text)
 P.badge(self,Vector2(122,157),symbol)
 P.print_at(self,Vector2(157,167),heading,349 if arrows[0].visible else 525,30,P.HEAD,0,1000)
 if arrows[0].visible:
  for i in 2:
   var b:=arrows[i]
   P.pill(self,b.get_rect(),P.PAPER)
   S.Icons.draw(self,"next" if i else "back",b.get_rect().get_center(),23,P.RULE if b.disabled else P.HEAD)
  P.print_at(self,Vector2(562,164),"%d / %d"%[1+first/capacity,ceili(float(pc.items.size())/capacity)],76,18,INK,1)
 P.footer(self,pc.ship.prompts,"Confirm" if pc.action.visible and not pc.action.disabled else "",false,false,pc.services_button.visible)

func tile(i:int,title:String,sub:String,icon:String,pastel:Color,ink:Color,tag:=""):
 var r:=buttons[i].get_rect()
 var current:bool=first+i==pc.index
 box(r,P.SOFT if current else P.PAPER,P.SEA if current else P.RULE,22,3 if current else 1)
 var h:=r.size.y
 var c:=Vector2(r.position.x+clampf(h*.51,34,61),r.get_center().y)
 var radius:=clampf(h*.34,19.,41.)
 draw_circle(c,radius,pastel,true,-1,true)
 S.Icons.draw(self,icon,c,radius*1.19,ink)
 var x:=c.x+radius+16
 var width:=r.end.x-x-20
 if tag!="":
  var tw:=minf(164.,P.face().get_string_size(tag,0,-1,18).x+31)
  width-=tw+10
  P.pill(self,Rect2(r.end.x-tw-14,c.y-17,tw,34),pastel)
  P.print_at(self,Vector2(r.end.x-tw-8,c.y+6),tag,tw-12,18,ink,1)
 P.print_at(self,Vector2(x,c.y-2),title,width,25 if h>=80 else 21,INK,0,1000)
 P.print_at(self,Vector2(x,c.y+(29 if h>110 else 22)),sub,width,20 if h>=80 else 17,P.HEAD if current else P.MUTED,0,800)

func heading(label:String,symbol:String,tone:=P.PEACH,ink:=HONEY):
 draw_circle(Vector2(803,157),23,tone,true,-1,true)
 S.Icons.draw(self,symbol,Vector2(803,157),28,ink)
 P.print_at(self,Vector2(839,166),label,342,28,P.HEAD,0,1000)

func divider(y:float):
 draw_dashed_line(Vector2(780,y),Vector2(1181,y),P.RULE,2.,6.)

func note(fallback:="",ink:=P.MUTED):
 var words:String=message if message!="" else fallback
 if words.is_empty():return
 var r:=Rect2(780,474,401,54 if pc.action.visible else 110)
 P.lines(self,r,words,18,RUST if pc.action.visible and pc.action.disabled else ink)

func centered(x:float,y:float,value:String,width:float,px:int,ink:=INK):
 P.print_at(self,Vector2(x-width*.5,y),value,width,px,ink,1)
