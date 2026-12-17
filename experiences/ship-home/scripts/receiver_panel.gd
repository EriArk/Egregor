# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## Receiver and port call badge. Only the carrier trace is decorative.
const H=preload("instrument_hardware.gd")
const PORTRAIT={"Kimono_Female":1,"Casual_Female":2,"OldClassy_Male":3}
var phase:=0.
var interval:=0.

func present():
 display(490,99,Vector2(586,373))
 if pc.items.size()==1:
  buttons[0].hide()
 queue_redraw()

func _process(dt:float):
 if not is_visible_in_tree() or pc.page!=pc.SIGNALS:return
 interval+=dt
 if interval<.1:return
 phase=fposmod(phase+interval*1.5,TAU);interval=0.
 queue_redraw()

func card(row:Dictionary)->Array:
 return [row.get("symbol","radio"),colour(row),row.name,row.measure]

func colour(row:Dictionary)->Color:
 if row.id=="quiet":return S.MUTED
 if row.id=="lark" or row.get("plan",{}).get("family")=="rescue" or row.get("symbol")=="sos":return S.ROSE
 return S.AQUA

func _draw():
 if not visible or pc.items.is_empty() or pc.page not in [pc.SIGNALS,pc.CONTACTS]:return
 var row:Dictionary=pc.items[pc.index]
 if pc.page==pc.CONTACTS:
  chrome()
  contact(row)
  return
 var a=pc.ship.flight.avionics
 var tone:=colour(row)
 var connected:bool=a.enabled[2]
 var live:bool=row.id!="quiet"
 var single:bool=pc.items.size()==1
 ribbon()
 var bottom:=588 if single else 472
 H.bezel(self,Rect2(42,92,1194,bottom-92),21)
 for x in [66,1212]:
  for y in [116,bottom-24]:H.screw(self,Vector2(x,y),x*.09+y)
 H.lamp(self,Vector2(106,146),S.AQUA,connected)
 text(Vector2(126,153),"SENSORS ON" if connected else "SENSORS OFF",188,18,S.AQUA if connected else S.ROSE)
 H.vents(self,Vector2(369,140),19)
 box(Rect2(87,179,442,200),Color("071721"),S.LINE,14)
 for i in 13:
  var x:=102+i*34
  draw_line(Vector2(x,194),Vector2(x,363),Color(tone,.12))
 for y in range(199,366,27):draw_line(Vector2(100,y),Vector2(518,y),Color(tone,.12))
 var trace:=PackedVector2Array()
 var fingerprint:float=absi(row.name.hash())%11
 for i in 211:
  var x:=i/210.
  var k:=sin(x*31.+fingerprint)*.48+cos(x*19.+phase)*.52
  var level:float=2.+(69.*k*k if live else 0.)
  var y:=280+level*sin(x*(100+fingerprint*5)+phase*4.)
  trace.append(Vector2(99+i*2,y))
 draw_polyline(trace,Color(tone,.12),8.,true)
 draw_polyline(trace,tone,2.,true)
 var x:=99.+420.*phase/TAU
 if connected:draw_line(Vector2(x,186),Vector2(x,372),Color(tone,.47),2.,true)
 var packet:bool=row.has("expires")
 var left:=maxi(0,int(row.get("expires",0))-a.world.now)
 H.meter(self,Rect2(102,401,412,10),float(left)/a.world.calls.WINDOW if packet else float(live),32,tone)
 text(Vector2(100,448),"WINDOW   %02d:%02d"%[left/60,left%60] if packet else ("STORED" if live else "STANDBY"),240,19,tone)
 text(Vector2(339,448),"RX   %02d / %02d"%[pc.index+1,pc.items.size()] if live else "RX   00",177,18,S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
 badge(Vector2(608,155),row.get("symbol","radio"),tone,29)
 strong(Vector2(657,151),row.name,508,30,S.INK)
 text(Vector2(657,181),row.measure,508,21,tone)
 var copy:String=row.body
 if not connected and not live:copy="Turn on Sensors at the power distribution panel while docked to receive calls."
 prose(Rect2(586,206,602,80 if has_chart else 230),copy,22,S.INK)
 if single:
  draw_line(Vector2(92,477),Vector2(1184,477),S.LINE,2.)
  var job:Dictionary=row.get("plan",{})
  var info:=[["scan","Sensors"],["radio","Intercept"],["list","Captain’s log"]]
  if not job.is_empty():info=[["pin",a.CATALOG[job.target].name],["course",a.CATALOG[job.port].name],["bag",str(job.fee)+" cr"]]
  for i in 3:
   var p:=Vector2(114+i*375,528)
   S.Icons.draw(self,info[i][0],p,29,tone);text(p+Vector2(32,7),info[i][1],300,20,S.INK)

func contact(row:Dictionary):
 var site:int=pc.local_port()
 var staff:Dictionary=pc.desk.Rooms.STAFF.get(pc.ship.flight.avionics.CATALOG[site].site,{})
 var tone:Color=staff.get("color",ICE)
 H.bezel(self,Rect2(42,97,1194,489),22,tone)
 box(Rect2(76,128,355,424),FACE,tone,19)
 dots(Rect2(97,146,318,273),tone,16)
 var c:=Vector2(253,288)
 draw_circle(c,126,WELL)
 draw_arc(c,133,-PI*.77,PI*.77,96,tone,2.,true)
 draw_circle(c,118,tone.darkened(.35))
 if staff.get("model") in PORTRAIT:
  draw_texture_rect(pc.desk.CAST[PORTRAIT[staff.model]],Rect2(148,183,210,210),false)
 else:S.Icons.draw(self,"station",c,96,tone)
 center(Vector2(253,473),row.name,322,30,S.INK)
 center(Vector2(253,515),"PORT CONTACT",292,18,tone.lightened(.3))
 H.lamp(self,Vector2(495,166),S.AQUA)
 text(Vector2(515,174),"STATION   /   "+pc.latest_label.text,500,19,S.AQUA)
 H.vents(self,Vector2(1060,159),15)
 strong(Vector2(490,247),row.measure,679,34,S.INK)
 prose(Rect2(490,277,666,163),row.body,24,S.INK)
 if row.has("contact"):route(Rect2(488,454,686,92),pc.latest_label.text,row.measure,S.AQUA)
