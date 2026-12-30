# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## Live tuning and previously received calls share the same selector.
const Tales=preload("signal_tales/words.gd")
const H=preload("instrument_hardware.gd")
const Siskin=preload("siskin/radio.gd")
var tuner:=preload("radio_tuner.gd").new()
var recording:=Button.new()
var phase:=0.
var interval:=0.
var track_point:=true
var sensors:=false
var targets:Array[Button]=[]
var ticket=preload("signal_ticket.gd").new()

func setup(computer):
 super.setup(computer)
 add_child(tuner);tuner.setup(pc)
 add_child(ticket);ticket.size=size;ticket.setup(pc,later)
 for i in 2:
  targets.append(hit(Rect2(586,286+i*86,593,74),"",choose_target.bind(i==1)))

 add_child(recording)
 recording.focus_mode=FOCUS_NONE;recording.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 recording.position=Vector2(317,22)
 recording.hide();recording.pressed.connect(listen)
 for state in ["normal","hover","pressed"]:
  var face:=Color("2e2a24") if state=="normal" else Color("4b3722")
  recording.add_theme_stylebox_override(state,preload("res://addons/avatar/deck_ui.gd").frame(face,Color("b98c57"),0,0,8,1))
 for state in ["font_color","font_hover_color","font_pressed_color"]:
  recording.add_theme_color_override(state,Color("ffda92"))

func can_listen()->bool:
 # Never steal a control or interrupt an acquired carrier, search or transfer.
 if not scanning() or not tuner.visible or tuner.search.age>=0. or tuner.showing_complete:return false
 if tuner.locked!="" or tuner.decoding!="" or pc.ship.flight.avionics.world.calls.download!=null:return false
 return pc.access.device=="radio-scanner" and pc.access.valid(pc.ship) and pc.ship.training.trip.story.available()

func listen()->void:
 if can_listen():pc.ship.training.trip.story.open_receiver()

func show_recording()->void:
 recording.visible=can_listen()
 if not recording.visible:return
 if recording.text=="":pc.ship.prompts.button_hint(recording,"pick_item")
 var story=pc.ship.training.trip.story
 var caption:String=story.text("Emergency recording")+"   "+story.text("+24 h")
 if recording.text==caption:return
 var font:Font=pc.ship.training.trip.font()
 var px:=mini(19,floori(19.*318./font.get_string_size(caption,0,-1,19).x))
 recording.text=caption
 recording.add_theme_font_override("font",font)
 recording.add_theme_font_size_override("font_size",px)
 recording.size=Vector2(380,47)

func present():
 ticket.reset()
 display(504,84)
 if scanning() or reviewing():
  for b in buttons+arrows:b.hide()
 var row:Dictionary=pc.items[pc.index]
 var a=pc.ship.flight.avionics
 sensors=a.enabled[2]
 for i in 2:
  targets[i].visible=can_choose()
  if targets[i].visible:
   targets[i].accessibility_name=("Fly to " if i else "Track ")+a.CATALOG[row.waypoint if i else row.source].name
 if scanning():tuner.present()
 else:tuner.hide()
 show_recording()
 if reviewing():ticket.present(row)
 if can_choose():choose_target(true)
 queue_redraw()

func reviewing()->bool:
 if pc.page!=pc.SIGNALS or pc.items.is_empty():return false
 var row:Dictionary=pc.items[pc.index]
 return row.has("signal_offer") or Siskin.ticket(row)

func later():
 if not reviewing():return
 # Already committed on decode. Leaving a ticket never requires another write.
 var story:=Siskin.ticket(pc.items[pc.index])
 pc.select(pc.items.size()-1)
 pc.notice.text=Siskin.t("Recording kept at the scanner") if story else Tales.t("Saved  ·  Journal → For later")

func scanning()->bool:
 return pc.page==pc.SIGNALS and not pc.items.is_empty() and pc.items[pc.index].id=="quiet"

func needs_refresh(world)->bool:
 if scanning() and tuner.showing_complete:return false
 if sensors!=pc.ship.flight.avionics.enabled[2]:return true
 if Siskin.recorded(world)!=pc.items.any(Siskin.ticket):return true
 for row in pc.items:
  if row.id=="transmission" and (world.phase_of(row.source)=="distress")!=(row.symbol=="sos"):return true
 var live:Array=world.calls.inbox(world)
 var shown:Array=pc.items.filter(func(entry):return entry.has("signal_offer"))
 if live.size()!=shown.size():return true
 for i in live.size():
  if shown[i].id_check!=live[i].plan.id:return true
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
 show_recording()
 if tuner.visible or ticket.visible:return
 interval+=dt
 if interval<.1:return
 phase=fposmod(phase+interval*1.5,TAU);interval=0.
 queue_redraw()

func card(row:Dictionary)->Array:
 var subtitle:String=row.measure
 if row.has("signal_offer"):return [row.symbol,colour(row),Tales.title(row.plan.title),Tales.Language.t("For later","voyage")+"   ·   "+row.measure.get_slice("   ·   ",0)]
 return [row.get("symbol","radio"),colour(row),Tales.t(row.name) if row.id in ["lark","black-cat"] else row.name,subtitle]

func colour(row:Dictionary)->Color:
 if row.id=="lark" or row.get("plan",{}).get("family")=="rescue" or row.get("symbol")=="sos":return S.ROSE
 return S.AQUA

func _draw():
 if not visible or pc.items.is_empty() or pc.page!=pc.SIGNALS:return
 var row:Dictionary=pc.items[pc.index]
 var a=pc.ship.flight.avionics
 var tone:=colour(row)
 var connected:bool=a.enabled[2]
 if not ticket.visible and not tuner.visible:ribbon(false)
 text(Vector2(426,53),pc.latest_label.text,637,21,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 if tuner.visible or ticket.visible:return
 var bottom:=482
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
  var level:float=2.+69.*k*k
  var y:=280+level*sin(x*(100+fingerprint*5)+phase*4.)
  trace.append(Vector2(115+i*1.92,y))
 draw_polyline(trace,Color(tone,.12),8.,true)
 draw_polyline(trace,tone,2.,true)
 var x:=115.+403.*phase/TAU
 if connected:draw_line(Vector2(x,186),Vector2(x,372),Color(tone,.47),2.,true)
 text(Vector2(113,432),Tales.t("Recorded message") if row.id in ["lark","black-cat"] else "Recorded message",397,21,tone)
 badge(Vector2(590,147),row.get("symbol","radio"),tone,26)
 strong(Vector2(637,148),Tales.t(row.name) if row.id in ["lark","black-cat"] else row.name,540,29,S.INK)
 text(Vector2(637,180),row.measure,534,20,tone)
 var copy:String=row.body
 prose(Rect2(569,199,608,81 if can_choose() else 252),copy,22,S.INK)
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
