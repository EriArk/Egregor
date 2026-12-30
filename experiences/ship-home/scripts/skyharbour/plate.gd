# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The in-world switches and the list are one command surface. Directions,
## pips and text all carry the same signal, even without colour or sound.
const Book=preload("ledger.gd")
const P=Book.Lights
const Paper=preload("res://scripts/world_paper.gd")
const Sheet=preload("../fares/choice_sheet.gd")
const Branch=preload("terminal_paper.gd")
const HUES:=[Color("ff9981"),Color("ffda83"),Color("69edd4")]
const RADIUS:=66.

static func button(v,h,at:Vector2)->int:
 if v.contact!="sky_signal" or v.confirm or v.menu.size()<3 or h.flight.phase!=P.WAIT:return -1
 if at.x>746. or h.nearby(v)!=v.contact:return -1
 var best:=-1
 var within:=RADIUS*RADIUS
 for i in 3:
  var item:Array=v.menu[i]
  if item[0]!="sky_light" or item.size()!=5 or item[4]!=i:continue
  var gap:=at.distance_squared_to(h.room.lamp(v,i))
  if gap<within:best=i;within=gap
 return best

static func arrow(p,at:Vector2,lane:int,ink:Color,weight:=2.8)->void:
 var d:Vector2=[Vector2.LEFT,Vector2.UP,Vector2.RIGHT][lane]
 var cross:=d.orthogonal()
 p.draw_line(at-d*9.,at+d*9.,ink,weight,true)
 p.draw_polyline(PackedVector2Array([at+cross*8.,at+d*10.,at-cross*8.]),ink,weight,true)

static func stage(craft:P)->String:
 if craft.held:return Book.t("Holding position")
 match craft.phase:
  P.READY:return Book.t("Awaiting a call")
  P.WAIT:return Book.t(P.LAMP_NAMES[craft.wanted()])
  P.FLIGHT:return Book.t("Closing on the berth")
  P.CLAMP:return Book.t("Securing the hull")
  P.HATCH:return Book.t("Opening the hatch")
  P.BERTH:return Book.t("Hatch open")
 return Book.t("Regular ferry")

static func switches(v,h,p)->void:
 if h.flight.phase!=P.WAIT or v.confirm or v.menu[0][0]!="sky_light":return
 for i in 3:
  var at:Vector2=h.room.lamp(v,i)
  if at.x<45. or at.x>688. or at.y<88. or at.y>616.:continue
  var lit:bool=h.flight.wanted()==i
  var wrong:bool=h.mark_lane==i
  if not lit and not wrong and v.cursor!=i:continue
  var energy:=.5+.5*sin(h.flight.clock*4.1)
  var size:=51.+energy*3. if lit else 50.
  var ink:Color=Color("ff6a5f") if wrong else HUES[i] if lit else p.IVORY
  for j in 4:
   var a:=TAU*j*.25
   p.draw_arc(at,size,a-.34,a+.34,8,p.NIGHT,6.,true)
   p.draw_arc(at,size,a-.34,a+.34,8,ink,2.5,true)
  if lit:
   var centre:=at+Vector2(0.,-69.-energy*3.)
   p.draw_circle(centre,19.,p.NIGHT)
   arrow(p,centre,i,ink)

static func paint(v,h,p)->void:
 if v.conversation.active() or v.contact=="":return
 if Branch.Desk.visible(v):
  Branch.paint(v,h,p);return
 var craft:P=h.flight
 var offers:bool=v.menu[0][0]=="sky_call"
 if v.contact=="sky_signal" and not offers:switches(v,h,p)
 # Lamp contacts extend 66 units below their centres. Keep the legend
 # below the switches, even while the projected rings are pulsing.
 Paper.card(p,Rect2(24.,600.,700.,96.))
 if offers or v.contact=="sky_map" or v.contact=="sky_officer":
  var summary:String=h.Desk.line(v,h)
  var detail:=Book.t("One regular ferry route per station") if offers else Book.t("Island relief map")
  if offers and v.menu[v.cursor][0]=="sky_call":
   var id:int=v.menu[v.cursor][3]
   var title:=Book.t("New village") if v.ship.store.frontier.sites.get(id,0)==8 else Book.t("Trade post")
   summary=Book.t("Ferry from %s")%v.Log.address(id)+"   ·   "+title
  Paper.pill(p,Rect2(44.,621.,54.,54.),Paper.BLUE)
  Paper.Icons.draw(p,"ticket" if offers else "chart",Vector2(71.,648.),29.,Paper.DARK)
  Sheet.words(p,Rect2(114.,607.,586.,42.),summary,23,Paper.DARK)
  Sheet.words(p,Rect2(114.,649.,586.,37.),detail,20,Paper.HEAD,800)
  return
 var descriptor:=stage(craft) if h.error=="" else str(h.error)
 var status:=Rect2(40.,605.,376.,54.)
 if h.error!="":Paper.pill(p,status,Paper.PEACH)
 Sheet.words(p,status.grow_individual(-13.,0.,-13.,0.),descriptor,22,Paper.DARK)
 p.draw_dashed_line(Vector2(428.,618.),Vector2(428.,678.),Paper.RULE,1.5,5.)
 if craft.destination>=0:
  # The bundled Latin subset has no arrow. Draw the direction between
  # the two intact addresses with the same stroke as the reference lights.
  var origin:String=v.Log.address(craft.destination)
  var port:String=v.Log.address(v.id)
  Sheet.words(p,Rect2(53.,659.,151.,30.),origin,20,Paper.HEAD)
  arrow(p,Vector2(226.,674.),2,Paper.HEAD)
  Sheet.words(p,Rect2(248.,659.,155.,30.),port,20,Paper.HEAD)
 else:Sheet.words(p,Rect2(53.,659.,350.,30.),Book.t("Choose a village"),20,Paper.HEAD)
 if craft.moving() or craft.phase in [P.BERTH,P.LINE]:
  var s:=craft.snapshot()
  var fill:float=s.run
  var detail:=str(ceili(craft.z()))+" m"
  if craft.phase==P.HATCH or craft.phase==P.CLAMP:
   fill=s.door if craft.phase==P.HATCH else s.lock
   detail=str(floori(fill*100.))+" %"
  if craft.phase==P.BERTH:detail="100 %"
  if craft.phase==P.LINE:detail=h.book(v).frequency(craft.destination)
  Sheet.words(p,Rect2(443.,608.,263.,46.),detail,20,Paper.HEAD,900,HORIZONTAL_ALIGNMENT_CENTER)
  var start:=Vector2(456.,668.)
  var tip:=start+Vector2(237.*fill,0.)
  Paper.pill(p,Rect2(451.,663.,247.,10.),Paper.RULE)
  p.draw_line(start,tip,Paper.SEA,8.,true)
  p.draw_circle(tip,10.,Paper.HEAD,true,-1.,true)
  p.draw_circle(tip,6.,Paper.SUN,true,-1.,true)
 elif craft.phase==P.WAIT:
  for i in 3:
   var lane:int=P.CALLS[craft.sequence][i]
   var centre:=Vector2(492.+82.*i,648.)
   var upcoming:bool=i>craft.step
   p.draw_circle(centre,23.,Paper.PAPER if upcoming else HUES[lane],true,-1.,true)
   p.draw_circle(centre,23.,Paper.RULE if upcoming else Paper.HEAD,false,2.,true)
   arrow(p,centre,lane,Paper.MUTED if upcoming else Paper.DARK)
   if i==craft.step:p.draw_circle(centre,30.,Paper.HONEY,false,4.,true)
 else:
  var badge:=Rect2(448.,622.,252.,52.)
  Paper.pill(p,badge,Paper.SOFT)
  Sheet.words(p,badge.grow_individual(-10.,0.,-10.,0.),Book.t("Signal desk"),21,Paper.HEAD,900,HORIZONTAL_ALIGNMENT_CENTER)
