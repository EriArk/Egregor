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
const GOLD:=Color("ffd389")
const MINT:=Color("8bedce")
const DARK:=Color("0f3035")
var book
var story:
 get:return book.ship.training.trip.story
var player:=AudioStreamPlayer.new()
var keys:Array=[]
var position_s:=0.
var view:="summary"
var pilot:=""
var face:Font
var bold:=FontVariation.new()

func _ready()->void:
 size=book.BASE;mouse_filter=MOUSE_FILTER_IGNORE
 add_child(player);player.stream=SIGNAL;player.bus=&"Effects";player.volume_db=-3.
 player.finished.connect(finished)
 visibility_changed.connect(func():
  if not is_visible_in_tree():stop())

func stop()->void:
 player.stop();player.stream_paused=false
 view="summary";pilot="";position_s=0.
 set_process(false)
 hide()

func valid()->bool:
 return is_visible_in_tree() and pilot==book.ship.profile and story.available() and not story.record.is_empty()

func _process(_delta:float)->void:
 if not valid():
  stop();book.section(book.ACTIVE,false);return
 if view=="play":
  position_s=minf(SIGNAL.get_length(),player.get_playback_position())
  queue_redraw()

func t(source:String)->String:
 return story.text(source)

func present()->Array:
 pilot=book.ship.profile
 face=book.ship.training.trip.font()
 bold.base_font=face;bold.variation_embolden=.67
 show();set_process(true)
 var data:Dictionary=story.record
 if view in ["play","paused"]:
  keys=["pause" if view=="play" else "play","text","later" if data.phase!="complete" else "summary"]
 elif view=="text":keys=["summary","replay"]
 elif not data.heard:keys=["listen","later","free"]
 elif data.phase=="complete":keys=["replay","text"]
 else:
  var guiding:bool=book.ship.training.voyage and data.phase=="active"
  keys=["hide" if guiding else "voyage","replay","later"]
 var labels:={"listen":"Listen","later":"Later","free":"Free travel","pause":"Pause","play":"Play",
  "summary":"Back","text":"Read text","replay":"Replay","hide":"Hide guide","voyage":"First voyage"}
 var result:=[]
 for key in keys:result.append(t(labels[key]))
 queue_redraw()
 return result

func action_widths(labels:Array)->Array[float]:
 # Allow longer translated labels to borrow room from short actions.
 var widths:Array[float]=[]
 var total:=0.
 for label in labels:
  var needed:=bold.get_string_size(label,0,-1,20).x+29.
  widths.append(needed);total+=needed
 for i in widths.size():
  if total>450.:widths[i]=29.+(widths[i]-29.)*(450.-29.*widths.size())/(total-29.*widths.size())
  else:widths[i]+=(450.-total)/widths.size()
 return widths

func error(source:String)->void:
 book.message=t(source)
 book.present()

func read_record()->bool:
 if not story.heard():
  error("Could not save. Try again.");return false
 return true

func finished()->void:
 if not valid() or view!="play":return
 position_s=SIGNAL.get_length()
 view="text"
 if read_record():book.present()

func act(slot:int)->void:
 if not valid() or slot>=keys.size():return
 var ship=book.ship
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
   player.stop();view="summary"
   if story.tab()!=book.tab:
    book.section(story.tab());book.select_job(story.KEY);return
  "later","free":
   if not story.defer(keys[slot]=="free"):
    error("Could not save. Try again.");return
   ship._pause(false)
   ship.notify(t("Recording saved in Journal → For later."))
   return
  "hide":
   ship.training.stop()
   ship._pause(false);return
  "voyage":
   if not ship.training.voyage and ship.training.lesson!="":
    error("Finish or stop your current lesson in Training first.");return
   if not story.follow():
    error("Could not save. Try again.");return
   ship._pause(false)
   if ship.computer.visible and ship.computer.access.device==story.CHANNEL and ship.computer.receiver.can_listen():ship.computer.close()
   return
 book.present()

func back()->bool:
 if view=="summary":return false
 player.stop();view="summary"
 if story.tab()!=book.tab:
  book.section(story.tab());book.select_job(story.KEY)
 else:book.present()
 return true

func line(x:float,y:float,value:String,width:float,px:int,color:Color,heavy:=false,align:=HORIZONTAL_ALIGNMENT_LEFT)->void:
 var font:Font=bold if heavy else face
 var points:=mini(px,floori(px*width/maxf(1.,font.get_string_size(value,0,-1,px).x)))
 draw_string(font,Vector2(x,y),value,align,width,points,color)

func block(x:float,y:float,source:String,width:float,height:float,px:int,color:Color,heavy:=false)->void:
 var font:Font=bold if heavy else face
 var value:=t(source)
 while px>14 and font.get_multiline_string_size(value,0,width,px).y>height:px-=1
 draw_multiline_string(font,Vector2(x,y+font.get_ascent(px)),value,0,width,px,-1,color)

func trace()->void:
 var active:=view in ["play","paused"]
 var ratio:=position_s/SIGNAL.get_length() if active else 0.
 var x:=171.
 for i in WAVE.size():
  var tone:=GOLD if active and i<WAVE.size()*ratio else MINT
  draw_rect(Rect2(x+i*3,356-WAVE[i]*1.85,2,WAVE[i]*3.7),tone)
 if active:
  var cursor:=x+ratio*405.
  draw_line(Vector2(cursor,313),Vector2(cursor,396),GOLD,2.)
  draw_circle(Vector2(cursor,313),4,GOLD)
 line(x,423,"00:%02d  /  00:20"%floori(position_s if active else 0.),165,17,MINT)
 line(355,423,t("Emergency recording"),220,17,GOLD,false,HORIZONTAL_ALIGNMENT_RIGHT)

func box(rect:Rect2,color:Color,radius:int)->void:
 draw_style_box(book.Deck.frame(color,color,0,0,radius,0),rect)

func header()->void:
 line(151,222,t(story.TITLE),440,34,book.INK,true)
 box(Rect2(146,246,451,201),Color("94673b"),16)
 box(Rect2(149,249,445,195),DARK,14)
 book.Icons.draw(self,"radio",Vector2(186,283),26,GOLD)
 line(211,291,story.record.call,255,23,book.PAPER,true)
 line(467,291,t("+24 h"),106,24,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
 for x in [161,583]:
  for y in [262,431]:draw_circle(Vector2(x,y),3,Color("918367"))
 trace()
 for i in 2:
  var y:=485.+48*i
  line(151,y,t("Sent" if i else "Received"),160,18,book.RUST if i else book.TEAL,true)
  line(315,y,story.stamp(i==1),277,19,book.INK,false,HORIZONTAL_ALIGNMENT_RIGHT)
 draw_dashed_line(Vector2(150,554),Vector2(592,554),Color("d0b486"),1.5,6.)
 var where:int=story.record.get("berth",-1)
 var port:String=book.ship.flight.NAMES[where] if where>=0 and where<book.ship.flight.NAMES.size() else t("Aboard ship")
 book.Icons.draw(self,"pin",Vector2(164,584),21,book.PLUM)
 line(187,591,port,403,19,book.PLUM,true)
 line(693,161,"01   ·   "+t(story.CHAPTER),441,30,book.INK,true)

func playback()->void:
 var index:=0
 while index+1<CUES.size() and position_s>=CUES[index+1]:index+=1
 var text:Array=[DIALOGUE[0],DIALOGUE[1],PUNCH,DIALOGUE[2],"One more thing…",PAUSE,"You don't know who I am yet, do you?"]
 var sound:=index in [2,5]
 var label:="Paused" if view=="paused" else "Background" if sound else "Voice"
 var ink:Color=book.PLUM if sound else book.TEAL
 line(695,230,t(label),414,20,ink,true)
 block(695,256,text[index],426,167,28,ink if sound else book.INK,true)
 line(695,487,t("The transcript includes sound cues."),431,17,book.PEN)

func transcript()->void:
 var lines:=[DIALOGUE[0],DIALOGUE[1],PUNCH,DIALOGUE[2],PAUSE,DIALOGUE[3]]
 var top:=188.
 for i in lines.size():
  var sound:=i in [2,4]
  var h:=48. if sound else 58.
  if sound:book.Icons.draw(self,"radio" if i==2 else "clock",Vector2(706,top+14),19,book.PLUM)
  block(725 if sound else 695,top,lines[i],405 if sound else 435,h-1,17 if sound else 21,book.PLUM if sound else book.INK)
  top+=h

func summary()->void:
 var data:Dictionary=story.record
 var learned:="The receiver saved a message addressed to my call sign. It was sent a day after it arrived."
 if data.heard:learned="Someone knows my call sign. They want me to sit by the left window on the way back."
 var next_px:=21
 var next:="Listen now or make yourself at home. Try the wardrobe, rest on the bed or take the lift downstairs."
 if data.heard:next="Start your first voyage with a delivery or survey an island without cargo. The recording stays here."
 if data.phase=="complete":
  next="First voyage complete. The recording and the original call sign are in History."
  if data.get("outcome")=="survey":next="Island survey complete. The recording and the original call sign are in History."
  var chapter:String=book.ship.training.trip.payday.brief()
  if chapter!="":
   next=chapter
   # A 24-character call sign may occupy a whole line before wrapping.
   while next_px>14 and face.get_multiline_string_size(chapter,0,431,next_px).x>431:next_px-=1
 elif data.heard and book.ship.training.trip.progress.decision=="started":
  next="Continue from your voyage checkpoint. You can hide the guide and resume here at any time."
 line(695,213,t("What I know"),430,19,book.TEAL,true)
 block(695,226,learned,431,99,21,book.INK)
 line(695,364,t("What changed" if data.phase=="complete" else "What I can try"),430,19,book.RUST,true)
 block(695,377,next,431,124,next_px,book.INK)

func _draw()->void:
 if not valid():return
 header()
 match view:
  "play","paused":playback()
  "text":transcript()
  _:summary()
 if book.message!="":
  box(Rect2(683,469,458,64),book.PAPER,7)
  block(695,473,book.message,427,55,18,book.RUST,true)
