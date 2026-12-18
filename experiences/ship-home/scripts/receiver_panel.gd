# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## The trace is decorative. Offer, timer, origin and destinations are live.
const H=preload("instrument_hardware.gd")
var phase:=0.
var interval:=0.
var track_point:=true
var sensors:=false
var targets:Array[Button]=[]

func setup(computer):
 super.setup(computer)
 for i in 2:
  targets.append(hit(Rect2(586,286+i*86,593,74),"",choose_target.bind(i==1)))

func present():
 display(490,99,Vector2(565,373))
 if pc.items.size()==1:buttons[0].hide()
 var row:Dictionary=pc.items[pc.index]
 var a=pc.ship.flight.avionics
 sensors=a.enabled[2]
 for i in 2:
  targets[i].visible=can_choose()
  if targets[i].visible:
   targets[i].accessibility_name=("Fly to " if i else "Track ")+a.CATALOG[row.waypoint if i else row.source].name
 if can_choose():choose_target(true)
 queue_redraw()

func needs_refresh(world)->bool:
 if sensors!=pc.ship.flight.avionics.enabled[2]:return true
 for row in pc.items:
  if row.id=="transmission" and (world.phase_of(row.source)=="distress")!=(row.symbol=="sos"):return true
 var live:Array=world.calls.inbox(world)
 var shown:Array=pc.items.filter(func(entry):return entry.has("expires"))
 if live.size()!=shown.size():return true
 for i in live.size():
  if shown[i].id_check!=live[i].plan.id or shown[i].expires!=live[i].until:return true
 return false

func can_choose()->bool:
 if pc.page!=pc.SIGNALS or pc.items.is_empty():return false
 var row:Dictionary=pc.items[pc.index]
 return row.id=="transmission" and row.symbol!="sos" and row.source!=row.waypoint

func choose_target(point:bool):
 if not can_choose():return
 track_point=point
 pc.action.text="Track destination" if point else "Track ship"
 pc.notice.text=""
 queue_redraw()

func destination(row:Dictionary)->int:
 return row.waypoint if can_choose() and track_point else row.source

func _process(dt:float):
 if not is_visible_in_tree() or pc.page!=pc.SIGNALS:return
 interval+=dt
 if interval<.1:return
 phase=fposmod(phase+interval*1.5,TAU);interval=0.
 queue_redraw()

func card(row:Dictionary)->Array:
 var subtitle:String=row.measure
 if row.has("expires"):subtitle=pc.ship.flight.avionics.CATALOG[row.source].name
 return [row.get("symbol","radio"),colour(row),row.name,subtitle]

func colour(row:Dictionary)->Color:
 if row.id=="quiet":return S.MUTED
 if row.id=="lark" or row.get("plan",{}).get("family")=="rescue" or row.get("symbol")=="sos":return S.ROSE
 return S.AQUA

func _draw():
 if not visible or pc.items.is_empty() or pc.page!=pc.SIGNALS:return
 var row:Dictionary=pc.items[pc.index]
 var a=pc.ship.flight.avionics
 var tone:=colour(row)
 var connected:bool=a.enabled[2]
 var live:bool=row.id!="quiet"
 var single:bool=pc.items.size()==1
 ribbon(false)
 text(Vector2(426,53),pc.latest_label.text,637,21,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 var bottom:=588 if single else 472
 H.bezel(self,Rect2(67,92,1146,bottom-92),21)
 for x in [91,1189]:
  for y in [116,bottom-24]:H.screw(self,Vector2(x,y),x*.09+y)
 H.lamp(self,Vector2(123,146),S.AQUA,connected)
 text(Vector2(144,153),"SENSORS ON" if connected else "SENSORS OFF",188,18,S.AQUA if connected else S.ROSE)
 H.vents(self,Vector2(369,140),19)
 box(Rect2(104,179,425,200),Color("071721"),S.LINE,14)
 for i in 13:
  var x:=115+i*33
  draw_line(Vector2(x,194),Vector2(x,363),Color(tone,.12))
 for y in range(199,366,27):draw_line(Vector2(115,y),Vector2(518,y),Color(tone,.12))
 var trace:=PackedVector2Array()
 var fingerprint:float=absi(row.name.hash())%11
 for i in 211:
  var x:=i/210.
  var k:=sin(x*31.+fingerprint)*.48+cos(x*19.+phase)*.52
  var level:float=2.+(69.*k*k if live else 0.)
  var y:=280+level*sin(x*(100+fingerprint*5)+phase*4.)
  trace.append(Vector2(115+i*1.92,y))
 draw_polyline(trace,Color(tone,.12),8.,true)
 draw_polyline(trace,tone,2.,true)
 var x:=115.+403.*phase/TAU
 if connected:draw_line(Vector2(x,186),Vector2(x,372),Color(tone,.47),2.,true)
 var packet:bool=row.has("expires")
 var left:=maxi(0,int(row.get("expires",0))-a.world.now)
 if packet:
  H.meter(self,Rect2(112,399,411,10),float(left)/a.world.calls.WINDOW,32,tone)
  text(Vector2(113,446),"Offer ends in  %d:%02d"%[left/60,left%60],265,21,tone)
  strong(Vector2(407,446),str(row.plan.fee)+" cr",108,25,S.GOLD)
 else:
  text(Vector2(113,432),"Recorded message" if live else "Waiting for a call" if connected else "Receiver offline",397,21,tone)
 badge(Vector2(590,147),row.get("symbol","radio"),tone,26)
 strong(Vector2(637,148),row.name,540,29,S.INK)
 var sub:String="From  ·  "+a.CATALOG[row.source].name if packet else row.measure
 text(Vector2(637,180),sub,534,20,tone)
 var copy:String=row.body
 if not connected and not live:copy="Turn on Sensors at the power distribution panel while docked to receive calls."
 prose(Rect2(569,199,608,81 if has_chart or can_choose() else 252),copy,22,S.INK)
 if can_choose():
  for i in 2:
   var r:=targets[i].get_rect()
   var on:=track_point==(i==1)
   var point:int=row.waypoint if i else row.source
   box(r,FACE.lerp(tone,.13 if on else .0),tone if on else S.LINE,15,2 if on else 1)
   S.Icons.draw(self,"pin" if i else "ship",Vector2(r.position.x+36,r.get_center().y),33,tone)
   text(r.position+Vector2(70,44),"Destination" if i else "Sender",159,19,S.MUTED)
   strong(r.position+Vector2(231,45),a.CATALOG[point].name,305,23,S.INK)
   if on:S.Icons.draw(self,"assigned",r.end-Vector2(34,37),27,tone)
 if single:
  draw_line(Vector2(107,477),Vector2(1172,477),S.LINE,2.)
  if packet:
   var job:Dictionary=row.plan
   var kit:="EVA + repair tool" if job.family=="power" else "EVA suit"
   var info:=[["user",kit],["course","Return to "+a.CATALOG[job.port].name],["list","Track in Journal"]]
   for i in 3:
    var p:=Vector2([132,465,936][i],528)
    S.Icons.draw(self,info[i][0],p,29,tone)
    text(p+Vector2(29,7),info[i][1],[263,396,194][i],20,S.INK)
  else:
   var help:="Accepted work stays in your journal after a signal fades."
   if can_choose():help="Pick the ship or its destination. Confirm to change your course."
   elif live:help="Review the next step in your journal." if row.id in ["lark","black-cat"] else "Set course for the ship that sent the distress call."
   center(Vector2(640,535),help,1030,20,S.MUTED)
