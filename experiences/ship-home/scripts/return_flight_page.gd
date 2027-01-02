# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A saved private message in the ordinary Journal, also opened from the receiver.
## Timing follows the recording, including while the transport is paused.
const SIGNAL=preload("res://assets/audio/return-flight/signal.ogg")
const DIALOGUE=[
 "…if you can hear this, then the receiver works after all.",
 "Good. Then we still have time.",
 "When you come back, buy a window seat. On the left.",
 "One more thing… You don't know who I am yet, do you?"]
const PUNCH:="A ticket punch clicks. A distant boarding announcement."
const PAUSE:="A long pause in the transmission."
const CUES:=[0.,4.05,7.60,9.36,14.9,15.8,17.81]
# Peaks from signal.ogg in 150 ms bins. The gap is part of the evidence.
const WAVE:=[2,2,1,17,14,14,16,15,13,15,9,12,13,9,11,14,8,3,14,12,15,18,13,11,11,1,1,1,1,18,14,14,12,1,1,1,1,1,16,17,17,15,11,9,10,11,10,9,10,4,2,12,13,1,3,5,13,13,6,9,7,5,3,16,16,17,13,12,12,16,16,16,16,9,13,11,10,10,10,1,1,1,18,18,16,17,2,1,1,1,7,18,13,18,18,14,6,1,1,1,16,16,13,13,3,3,2,2,2,2,2,2,2,2,2,2,2,2,2,14,14,17,15,10,12,14,14,2,12,12,5,1,2,1,1]
const Quay=preload("quay_jobs/availability.gd")
const Paper=preload("res://scripts/world_paper.gd")
var book
var story:
 get:return book.ship.training.trip.story
var player:=AudioStreamPlayer.new()
var keys:Array=[]
var position_s:=0.
var view:="summary"
var pilot:=""
var session:=0
var face:Font
var bold:Font
var summary_key:=""
var quote:Dictionary={}
var dispatch:Dictionary={}

func _ready()->void:
 size=book.BASE;mouse_filter=MOUSE_FILTER_IGNORE
 add_child(player);player.stream=SIGNAL;player.bus=&"Effects";player.volume_db=-3.
 player.finished.connect(finished)
 visibility_changed.connect(func():
  if not is_visible_in_tree():stop())

func stop()->void:
 player.stop();player.stream_paused=false
 view="summary";pilot="";session=0;position_s=0.;summary_key="";quote={};dispatch={}
 set_process(false)
 hide()

func quay_offer()->Dictionary:
 return quote if view=="work" and is_visible_in_tree() else {}

func valid()->bool:
 return is_visible_in_tree() and pilot==book.ship.profile and story.available() and not story.record.is_empty() and session==book.ship.store.pilot.get_instance_id()

func _process(_delta:float)->void:
 if not valid():
  stop();book.section(book.ACTIVE,false);return
 if view=="play":
  position_s=minf(SIGNAL.get_length(),player.get_playback_position())
  queue_redraw()

func t(source:String)->String:
 return story.text(source)

func present()->Array:
 if not story.available() or story.record.is_empty():
  stop();return []
 if session!=book.ship.store.pilot.get_instance_id():stop()
 pilot=book.ship.profile
 session=book.ship.store.pilot.get_instance_id()
 face=Paper.face(800);bold=Paper.face(950)
 show();set_process(true)
 var data:Dictionary=story.record
 var trip=book.ship.training.trip
 if view=="work" and not trip.work_choice():view="summary"
 dispatch=Quay.describe(book.ship.computer) if view=="work" else {}
 quote=dispatch.get("lot",{})
 if not quote.is_empty():Quay.Reading.present(book.ship.computer,self)
 if view=="work":
  dispatch.receipt=Quay.first_shift(book.ship.computer)
  keys=["survey"]
  if not quote.is_empty():keys.append("freight")
  elif dispatch.op in ["shift","watch","unwatch"]:keys.append(dispatch.op)
  keys.append("free")
 elif view in ["play","paused"]:
  keys=["pause" if view=="play" else "play","text","later" if data.phase!="complete" else "summary"]
 elif view=="text":keys=["summary","replay"]
 elif not data.heard:keys=["listen","later","free"]
 elif data.phase=="complete":keys=["replay","text"]
 else:
  var guiding:bool=book.ship.training.voyage and data.phase=="active"
  keys=["hide" if guiding else ("work" if trip.work_choice() else "voyage"),"replay","later"]
 var labels:={"listen":"Listen","later":"Later","free":"Free travel","pause":"Pause","play":"Play",
  "summary":"Back","text":"Read text","replay":"Replay","hide":"Hide guide","voyage":"First voyage",
  "work":"Choose work","survey":"Survey","freight":"Freight"}
 var result:=[]
 for key in keys:
  if key in ["shift","watch","unwatch"]:result.append(dispatch.action)
  elif key=="voyage" and trip.pending_report():result.append(trip.text("Send report"))
  else:result.append(t(labels[key]))
 queue_redraw()
 return result

func error(source:String)->void:
 book.message=t(source)
 book.present()

func read_record()->bool:
 if not story.heard():
  player.stop();view="summary"
  error("Could not save. Try again.");return false
 return true

func finished()->void:
 if not valid() or view!="play":return
 position_s=SIGNAL.get_length()
 view="text"
 if read_record():book.present()

func act(slot:int)->void:
 if not valid() or slot<0 or slot>=keys.size():return
 var ship=book.ship
 var pc=ship.computer
 if view=="work" and keys[slot] in ["freight","shift","watch","unwatch"]:
  if not ship.training.trip.work_choice() or not Quay.current(pc,dispatch):
   error("The offer has changed. Check the latest details.")
   if view=="work":book.highlight(mini(slot,keys.size()-1))
   return
 if view=="summary" and keys[slot] in ["listen","replay","text","work"]:summary_key=keys[slot]
 match keys[slot]:
  "listen","replay":
   view="play";position_s=0.
   player.stream_paused=false;player.play()
  "pause":
   view="paused";player.stream_paused=true
  "play":
   view="play";player.stream_paused=false
  "text":
   if not read_record():return
   player.stop();view="text"
  "summary":
   back();return
  "later","free":
   var free_flight:bool=keys[slot]=="free"
   if not story.defer(free_flight):
    error("Could not save. Try again.");return
   ship._pause(false)
   if free_flight:_leave_receiver()
   ship.notify(t("Recording saved under “For later” in the journal."))
   return
  "hide":
   ship.training.stop()
   ship._pause(false);return
  "work":
   view="work"
  "shift":
   # Opening the ordinary maintenance desk neither signs for freight nor
   # changes the recording, the voyage checkpoint or the first receipt.
   ship._pause(false)
   if ship.paused:return
   _leave_receiver()
   if not pc.wallet.open_port_shift():ship.notify(Quay.t(pc,"Listing changed"))
   return
  "watch","unwatch":
   book.message=Quay.alert(pc,keys[slot])
   book.present();book.highlight(slot)
   return
  "voyage","survey","freight":
   if keys[slot]!="voyage" and not ship.training.trip.work_choice():
    view="summary";error("The offer has changed. Check the latest details.");return
   if not ship.training.voyage and ship.training.lesson!="":
    error("Finish or stop your current lesson in Training first.");return
   if not story.follow(keys[slot]=="survey"):
    error("Could not save. Try again.");return
   ship._pause(false)
   _leave_receiver()
   return
 book.present()

func _leave_receiver()->void:
 var pc=book.ship.computer
 if pc.visible and pc.access.device==story.CHANNEL and pc.receiver.can_listen():pc.close()

func back()->bool:
 if view=="summary":return false
 player.stop();view="summary"
 if story.tab()!=book.tab:
  book.section(story.tab());book.select_job(story.KEY)
 else:book.present()
 var slot:=keys.find(summary_key)
 if slot>=0:book.highlight(slot)
 return true

func line(x:float,y:float,value:String,width:float,px:int,color:Color,heavy:=false,align:=HORIZONTAL_ALIGNMENT_LEFT)->void:
 Paper.print_at(self,Vector2(x,y),value,width,px,color,align,950 if heavy else 800)

func block(x:float,y:float,source:String,width:float,height:float,px:int,color:Color,heavy:=false)->void:
 Paper.lines(self,Rect2(x,y,width,height),t(source),px,color,950 if heavy else 800)

func trace()->void:
 var active:=view in ["play","paused"]
 var ratio:=position_s/SIGNAL.get_length() if active else 0.
 var x:=171.
 for i in WAVE.size():
  var tone:=Paper.GOLD if active and i<WAVE.size()*ratio else Paper.SEA
  var half:float=WAVE[i]*1.85
  draw_line(Vector2(x+i*3,356-half),Vector2(x+i*3,356+half),tone,2.,true)
 if active:
  var cursor:=x+ratio*405.
  draw_line(Vector2(cursor,313),Vector2(cursor,396),Paper.ROSE,2.)
  draw_circle(Vector2(cursor,313),4,Paper.ROSE)
 line(x,423,"00:%02d  /  00:20"%floori(position_s if active else 0.),147,17,Paper.HEAD,true)
 line(323,423,t("Emergency recording"),252,17,Paper.GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)

func header()->void:
 line(151,222,t(story.TITLE),440,34,Paper.DARK,true)
 Paper.card(self,Rect2(146,246,451,201),Paper.CREAM,23)
 Paper.pill(self,Rect2(164,262,42,42),Paper.HEAD)
 Paper.Icons.draw(self,"radio",Vector2(185,283),25,Paper.CREAM)
 var call_sign:String=story.record.call
 if bold.get_string_size(call_sign,0,-1,14).x<=256:
  line(214,291,call_sign,256,22,Paper.DARK,true)
 else:
  # Long unbroken CJK names still fit above the waveform.
  var cut:=ceili(call_sign.length()*.5)
  line(214,278,call_sign.left(cut),256,16,Paper.DARK,true)
  line(214,298,call_sign.substr(cut),256,16,Paper.DARK,true)
 Paper.pill(self,Rect2(476,263,102,40),Paper.SUN)
 line(481,291,t("+24 h"),92,22,Paper.DARK,true,HORIZONTAL_ALIGNMENT_CENTER)
 Paper.pill(self,Rect2(157,312,429,86),Paper.FERN)
 trace()
 for i in 2:
  var y:=485.+48*i
  line(151,y,t("Sent" if i else "Received"),160,18,book.RUST if i else book.TEAL,true)
  line(315,y,story.stamp(i==1),277,19,book.INK,false,HORIZONTAL_ALIGNMENT_RIGHT)
 draw_dashed_line(Vector2(150,554),Vector2(592,554),Paper.RULE,1.5,6.)
 var where:int=story.record.get("berth",-1)
 var port:String=book.ship.flight.NAMES[where] if where>=0 and where<book.ship.flight.NAMES.size() else t("Aboard ship")
 if book.ship.desktop_input:port=story.L.t(port,"pilot-card")
 book.Icons.draw(self,"pin",Vector2(164,584),21,book.PLUM)
 line(187,591,port,403,19,book.PLUM,true)
 Paper.pill(self,Rect2(691,126,50,48),Paper.HEAD)
 line(691,157,"01",50,21,Paper.CREAM,true,HORIZONTAL_ALIGNMENT_CENTER)
 line(755,160,t(story.CHAPTER),377,30,Paper.DARK,true)

func playback()->void:
 var index:=0
 while index+1<CUES.size() and position_s>=CUES[index+1]:index+=1
 var text:Array=[DIALOGUE[0],DIALOGUE[1],PUNCH,DIALOGUE[2],"One more thing…",PAUSE,"You don't know who I am yet, do you?"]
 var sound:=index in [2,5]
 var label:="Paused" if view=="paused" else "Background" if sound else "Voice"
 var ink:Color=book.PLUM if sound else Paper.HEAD
 Paper.card(self,Rect2(683,195,458,253),Paper.CREAM,22)
 Paper.pill(self,Rect2(701,210,239,39),Paper.LILAC if sound else Paper.SELECTED)
 line(714,236,t(label),213,19,ink,true)
 block(704,265,text[index],414,160,28,ink if sound else Paper.DARK,true)
 if book.message=="":line(695,487,t("The text notes sounds and pauses too."),431,17,Paper.MUTED)

func transcript()->void:
 var lines:=[DIALOGUE[0],DIALOGUE[1],PUNCH,DIALOGUE[2],PAUSE,DIALOGUE[3]]
 var top:=188.
 for i in lines.size():
  var sound:=i in [2,4]
  var h:=48. if sound else 58.
  if book.message!="":h=42. if sound else 48.
  if sound:
   Paper.pill(self,Rect2(684,top-1,457,h-2),Paper.LILAC)
   Paper.Icons.draw(self,"radio" if i==2 else "clock",Vector2(706,top+20),19,book.PLUM)
  block(725 if sound else 695,top,lines[i],405 if sound else 435,h-1,17 if sound else 21,book.PLUM if sound else Paper.DARK)
  top+=h

func work_detail(pc)->String:
 if quote.is_empty():return Quay.detail(pc,dispatch)
 var collect:=Quay.collection(quote,dispatch.site)
 var destination:=Quay.place(pc,quote.dest)
 var route:=Quay.place(pc,quote.source)+" → "+destination
 if collect:route=destination+" → "+route
 var cargo:String=pc.ship.training.trip.payday.cargo_label(quote)
 return route+"\n"+cargo+("\n"+dispatch.reason if dispatch.code=="module" else "")

func summary()->void:
 var data:Dictionary=story.record
 var learned:="That’s my call sign. I check both dates again. The message reached me a whole day before it was sent."
 if data.heard:learned="They know my call sign. They even tell me which ticket to buy for the trip back. What am I supposed to see out of that left window?"
 var next_px:=21
 var next:="This came in when Brin handed me Wayfarer. I can listen here or at the receiver behind the pilot’s seat. Or fly first."
 if data.heard:next="Freight for my first run? I’d get paid on delivery. Or I could take my scanner out to an island. I can listen again later."
 var heading:=t("Freight" if view=="work" else ("What changed" if data.phase=="complete" else "What I can try"))
 if view=="work":
  learned="Dr. Neri needs one scan from an island. I could scan a flower, leave it growing and send her the reading from the ship."
  var trip=book.ship.training.trip
  var pc=book.ship.computer
  if book.ship.kit.tool_id(1)=="":
   learned=Quay.t(pc,"For a survey I need a working scanner in my gear.")
  elif trip._island(true,true)<0:learned=trip._survey_description()
  heading=dispatch.title if quote.is_empty() else Quay.reward(pc,quote)
  next=work_detail(pc)
 elif data.phase=="complete":
  next="My first voyage is behind me. I can still find the recording in History, right beside the original call sign."
  if data.get("outcome")=="survey":next="I’ve finished the island survey. The recording is still in History, along with the original call sign."
  var chapter:String=book.ship.training.trip.next_chapter()
  if chapter!="":
   next=chapter
   # A 24-character call sign may occupy a whole line before wrapping.
   while next_px>14 and face.get_multiline_string_size(chapter,0,431,next_px).x>431:next_px-=1
 elif data.heard and not book.ship.training.trip.work_choice():
  next=book.ship.training.trip.description()
 line(695,213,book.ship.training.trip.text("Survey without cargo") if view=="work" else t("What I know"),430,19,book.TEAL,true)
 block(695,226,learned,431,99,21,book.INK)
 line(695,364,heading,430,19,book.RUST,true)
 block(695,377,next,431,124 if book.message=="" else 84,next_px,Paper.DARK)

func _draw()->void:
 if not valid():return
 header()
 match view:
  "play","paused":playback()
  "text":transcript()
  _:summary()
 if book.message!="":
  Paper.card(self,Rect2(683,469,458,64),Paper.PEACH,17,false)
  block(695,473,book.message,427,55,18,book.RUST,true)
