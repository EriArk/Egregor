# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Physical route plotter in the atlas coordinate system (1152 × 648).
const Plan=preload("passage_plan.gd")
const L=preload("game_language.gd")
const H=preload("instrument_hardware.gd")
const I=preload("bridge_symbols.gd")
const INK:=Color("fff1d8")
const AQUA:=Color("81ead2")
const BRASS:=Color("ffc77c")
const RED:=Color("ffa58d")
const SLATE:=Color("152e36")
const BASE:=Color("09212b")
const TEXT:=Color("bed5d6")
var hits:Dictionary={}
var font:Font

static func t(key:String)->String:return Plan.t(key)

func hit(p:Vector2)->String:
 for id in hits:
  if hits[id].has_point(p):return id
 return ""

func label(c,x:float,y:float,value:String,width:float,px:int,col:Color=INK,anchor:=0.):
 while px>13 and font.get_string_size(value,0,-1,px).x>width:px-=1
 var size:=minf(width,font.get_string_size(value,0,-1,px).x)
 c.draw_string(font,Vector2(roundf(x-size*anchor),roundf(y+(font.get_ascent(px)-font.get_descent(px))*.5)),value,HORIZONTAL_ALIGNMENT_LEFT,width,px,col)

func button(c,key:String,r:Rect2,value:String,symbol:String,lit:bool,col:=AQUA,enabled:=true):
 if enabled:hits[key]=r
 var tone:Color=col if enabled else Color("649296")
 H.plate(c,r,12,tone if lit else Color("4b696e"),tone.darkened(.52) if lit else Color("11262d"))
 H.plate(c,r.grow(-2),10,tone if lit else Color("1d3d46"),tone.darkened(.18) if lit else Color("132b35"))
 var y:=r.get_center().y
 var ink:Color=BASE if lit else (INK if enabled else TEXT.darkened(.35))
 I.draw(c,symbol,Vector2(r.position.x+27,y),21,ink)
 if value!="":label(c,r.get_center().x+15,y,value,r.size.x-60.,19,ink,.5)

func rail(c,offer:Dictionary,f):
 var a=f.avionics
 var from:=Plan.here(f)
 var sites:Array=[from]+offer.stops.slice(0,3)
 var n:=sites.size()
 var span:=763./(n-1)
 var y:=258.
 for i in n:
  var x:=194.+span*i
  var node:=Vector2(x,y)
  var id:int=sites[i]
  var end:bool=i==n-1 and offer.stops.size()<4
  var tint:=AQUA if end else (INK if i==0 else BRASS)
  if i+1<n:
   var step:Dictionary=offer.legs[i]
   var colour:=BRASS if step.missing>0 else AQUA
   var mid:=x+span*.5
   c.draw_dashed_line(node+Vector2(32,0),node+Vector2(span-33,0),Color(colour,.47),2.,7.)
   var count:int=step.jumps
   for j in maxi(count-1,0):
    var p:=node+Vector2(span*(j+1.)/count,0.)
    c.draw_circle(p,5.,BASE,true,-1,true);c.draw_circle(p,3.,colour,true,-1,true)
   I.draw(c,"next",node+Vector2(span-44,0),19,colour)
   var tag:=t("Thrusters") if step.coast else t("Need %d")%step.minimum
   label(c,mid,y-24.,tag,span-68.,19,colour,.5)
   var lower:=t("No fuel") if step.coast else t("At arrival ≈ %d")%maxi(0,floori(step.after))
   label(c,mid,y+24.,lower,span-68.,16,TEXT,.5)
  c.draw_circle(node,31.,Color(tint,.08),true,-1,true)
  c.draw_circle(node,26.,BASE,true,-1,true)
  c.draw_arc(node,26.,0.,TAU,64,tint,1.7,true)
  var icon:="ship" if i==0 else ("station" if Plan.port(a,id) else "pin")
  I.draw(c,icon,node,28,tint)
  var place:String=a.CATALOG[id].name if id>=0 else a.SECTORS[a.sector]
  if i==n-1 and not end:place+="  +%d"%(offer.stops.size()-3)
  label(c,x,y+56.,place,minf(span-8.,215.),19,tint,.5)

func draw(c,card):
 hits.clear();font=L.font_for(L.current())
 var offer:Dictionary=card.selected()
 if offer.is_empty():return
 var f=c.helm.f
 var a=f.avionics
 var wallet=f.get_parent().computer.wallet
 var first:Dictionary=offer.legs[0]
 c.draw_rect(Rect2(-600,-400,2400,1480),Color("06101dcd"))
 H.bezel(c,Rect2(58,40,1036,565),25,Color("80989a"))
 H.lamp(c,Vector2(95,92),AQUA)
 button(c,"back",Rect2(906,70,153,44),t("Back"),"back",false)
 if card.editor.active:
  card.editor.view.draw(c,self,card.editor)
  return
 label(c,118,92,t("Flight plan"),325,29,INK)
 I.draw(c,"fuel",Vector2(483,92),24,AQUA)
 label(c,505,92,"%.1f / %d"%[a.fuel,a.TANK],143,21)
 for center in [Vector2(677,88),Vector2(684,94)]:
  c.draw_circle(center,9.,BASE,true,-1.,true)
  c.draw_arc(center,9.,0.,TAU,32,BRASS,1.6,true)
 c.draw_line(Vector2(681,94),Vector2(687,94),BRASS,2.,true)
 label(c,704,92,t("%d cr")%wallet.total(),155,21,BRASS)
 var n:int=card.choices.size()
 var visible_count:=mini(n,3)
 var offset:=clampi(card.choice-1,0,n-visible_count)
 var width:=866./visible_count
 if n>1:
  button(c,"left",Rect2(94,133,53,44),"","back",false)
  button(c,"right",Rect2(1006,133,53,44),"","next",false)
  for k in visible_count:
   var index:=offset+k
   var alt:Dictionary=card.choices[index]
   var caption:=t("Direct") if alt.legs.size()==1 else t("Via %s")%a.CATALOG[alt.stops[0]].name
   if alt.stops.size()>2:caption=t("Stops")+" · "+str(alt.stops.size())
   button(c,"tab/"+str(index),Rect2(151+k*width,133,width-16,44),caption,"course" if index==0 else "fuel",index==card.choice)
  for k in n:
   c.draw_circle(Vector2(576+(k-(n-1.)*.5)*13,190),3.,AQUA if k==card.choice else Color("385860"),true,-1,true)
 else:
  H.plate(c,Rect2(94,133,965,44),12,Color("193840"),SLATE)
  I.draw(c,"course",Vector2(121,155),21,AQUA)
  label(c,149,155,t("Direct") if offer.stops.size()==1 else t("Stops")+" · "+str(offer.stops.size()),700,20,AQUA)
 rail(c,offer,f)
 c.draw_line(Vector2(97,344),Vector2(1056,344),Color("3c535c"),1.)
 var data:=[[t("Jumps"),"%d  ×  %d  =  %d"%[offer.jumps,int(a.JUMP_COST),offer.shift],"jump"],
  [t("Cruise"),"≈ %.1f"%offer.cruise,"auto"],
  [t("Reserve"),"+%d"%f.autopilot.RESERVE,"shield"]]
 var order:Dictionary={}
 for l in offer.legs:
  if l.price>0:order=l;break
 for i in data.size():
  var x:=122.+i*183.
  I.draw(c,data[i][2],Vector2(x,376),21,AQUA)
  label(c,x+21.,376,data[i][0],144.,17,TEXT)
  label(c,x+21.,405,data[i][1],150.,20,INK)
 H.plate(c,Rect2(652,358,405,71),12,Color("1c3940"),Color("183039"))
 I.draw(c,"fuel",Vector2(680,393),25,BRASS)
 if first.own>0.:
  label(c,707,378,t("Before departure"),330,18,TEXT)
  label(c,707,406,t("Need %d")%first.minimum,334,20,BRASS)
 elif not order.is_empty():
  var port:String=t("Before departure") if order.from<0 else a.CATALOG[order.from].name
  label(c,707,378,port,330,18,TEXT)
  var prefix:="≈ " if order.from>=0 else ""
  label(c,707,406,prefix+t("+%.1f fuel · %d cr")%[order.added,order.price],334,20,BRASS)
 else:
  label(c,707,394,t("No top-up needed"),330,20,AQUA)
 var concern:bool=first.missing>0. or offer.total>wallet.total() or not card.armed.is_empty()
 var note:String=card.advice(c)
 H.lamp(c,Vector2(108,466),BRASS if concern else AQUA)
 label(c,130,466,note,910,20,BRASS if concern else AQUA)
 var buy:Dictionary=card.bill(c)
 var prompt:bool=not card.armed.is_empty()
 if not buy.is_empty():
  var word:String=t("Pay %d cr")%buy.cost if prompt else t("Top up · %d cr")%buy.cost
  button(c,"fuel",Rect2(428,507,299,57),word,"fuel",card.action=="fuel",BRASS)
 button(c,"plot",Rect2(740,507,317,57),t("Cancel") if prompt else t("Set course"),"back" if prompt else "course",card.action=="plot",AQUA,not wallet.pending())
 var hint:String=c.helm.shortcut("land")
 label(c,101,521,hint+"  "+t("Select"),119,16,TEXT)
 label(c,102,550,"← →   ↑ ↓" if n>1 else "↑ ↓",128,18,AQUA)
 if not prompt:button(c,"stops",Rect2(233,507,181,57),t("Stops"),"list",card.action=="stops")
