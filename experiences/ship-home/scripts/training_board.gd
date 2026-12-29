# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The visible tile and its hit area share one rect. StartMenu still owns
## the actual callbacks, gamepad focus, pause state and simulator lifecycle.
const Paper=preload("res://scripts/world_paper.gd")
const L=preload("res://scripts/game_language.gd")
const Art=preload("training_art.gd")
const Card=preload("res://scripts/conversations/lesson_card.gd")
const Studios=preload("campus_arch/syllabus.gd")
var studio:=""
const BASE:=Vector2(1152,642)
const PAINT:=[Paper.SOFT,Paper.SUN,Paper.BLUE,Paper.PEACH,Paper.LILAC,Paper.SELECTED]
var menu
var coach
var page:String
var tab:int
var cards:Array[Dictionary]=[]
var rows:Array=[]
var header:Button
var tabs:Array[Button]=[]
var art:=Art.new()
var accent:Color
var recent_key:=""
var last_lesson:=0
var main_count:=0
var bookmarks:Dictionary={}

func _ready() -> void:
 mouse_filter=MOUSE_FILTER_STOP
 get_viewport().size_changed.connect(fit)
 art.board=self

func fit() -> void:
 var screen:=get_viewport_rect().size
 scale=Vector2.ONE*minf((screen.x-32.)/size.x,(screen.y-24.)/size.y)
 position=((screen-size*scale)*.5).round()

func open(owner,pod:="") -> void:
 menu=owner;coach=menu.ship.training;page=menu.page;tab=menu.training_tab
 studio=pod if page=="training" and Studios.PROGRAMS.has(pod) else ""
 accent=PAINT[tab]
 size=BASE if page=="training" else Vector2(1152,514 if page=="voyage_end" else 440)
 fit()
 if page=="training":_curriculum()
 elif page=="voyage_invite":
  choice("start","Start voyage","launch",menu.begin_voyage)
  choice("later","Later","clock",menu.decline_voyage.bind("later"))
  choice("skip","Already familiar","assigned",menu.decline_voyage.bind("skip"))
  row(0,3,307,103)
 else:
  choice("journal","Journal","assigned",menu.voyage_journal)
  choice("desk","New job","ticket",menu.begin_lesson.bind("desk"))
  choice("charting","Island survey","chart",menu.begin_lesson.bind("charting"))
  choice("academy","Flight academy","ship",menu.academy)
  choice("wiki","Encyclopedia","search",menu.open_wiki)
  choice("continue","Continue","play",menu.back)
  row(0,cards.size(),382,103)
 var focus_index:=0
 if not studio.is_empty():
  for i in main_count:
   if cards[i].id not in coach.done:
    focus_index=i
    break
  last_lesson=focus_index
 elif page=="training":
  focus_index=coach.suggested(tab)
  if tab==0 and coach.trip.story.available():
   if coach.voyage or (coach.lesson=="" and coach.trip.progress.decision not in ["skip","complete"]):focus_index=0
   else:focus_index+=1
  # Start rebuilds the board on every tab switch. Retain only stable ids
  # for this pilot and lesson, and keep the coach's suggestion as fallback.
  var context:=[coach.pilot,coach.lesson,coach.voyage,coach.trip.progress.decision]
  bookmarks=menu.get_meta("training_bookmarks",{})
  if bookmarks.get("context")!=context:
   bookmarks={"context":context}
   menu.set_meta("training_bookmarks",bookmarks)
  last_lesson=focus_index
  for i in cards.size():
   if cards[i].id==bookmarks.get(tab,""):focus_index=i;break
 menu.items[focus_index].grab_focus()
 recent_key=coach._accept()
 queue_redraw()

func t(value:String)->String:
 var caption:=L.t(value,"voyage")
 return L.t(value,"pointer-options") if caption==value else caption

func _curriculum() -> void:
 if studio.is_empty():
  for i in coach.TABS.size():
   tabs.append(hit(tab_rect(i),coach.TABS[i][0],menu.switch_training.bind(i),false))
 if tab==0 and coach.trip.story.available():choice("voyage",coach.trip.caption(),"course",menu.begin_voyage)
 var exercises:Array=coach.section(tab) if studio.is_empty() else Studios.PROGRAMS[studio]
 for id in exercises:
  var info:Array=coach.LESSONS[id]
  choice(id,info[0],info[1],menu.begin_lesson.bind(id),info[2])
 var main:=cards.size()
 main_count=main
 var first:=ceili(main*.5)
 row(0,first,372,81)
 row(first,main-first,464,81)
 if tab==0 and coach.trip.survey_allowed():
  choice("survey",coach.trip.text(coach.trip.SURVEY),"scan",menu.survey,coach.trip.text("Fly to an island and scan a specimen. No shipment or compression module needed."))
 if tab==0 and coach.trip.can_finish_scan():
  choice("reading",coach.trip.text(coach.trip.READING),"assigned",menu.finish_scan,coach.trip.text("Use your recorded discovery. Return aboard for the report."))
 if studio.is_empty():
  if coach.lesson in coach.GOALS and not coach.voyage:
   choice("goal",t("Resume")+" · "+t(coach.GOALS[coach.lesson][0]),coach.GOALS[coach.lesson][1],menu.begin_lesson.bind(coach.lesson))
  if coach.lesson=="" and coach.pilot!="" and not menu.ship.crew.bridge.guest and not menu.ship.flight.remote_helm:
   choice("hint",L.t(coach.help_action(),"first-outcomes"),"tune",_field_help)
  choice("wiki","Encyclopedia","search",menu.open_wiki,"Look up a topic or launch a related exercise.")
  if coach.lesson!="":choice("stop","Stop training","clear",menu.stop_training,"Keep your voyage checkpoint. Resume in Journal when ready.")
  choice("back","Back","back",menu.back,"Return to the pause menu.")
 else:
  choice("back","Back","back",menu.back,L.t("Step out of the simulator.","nearshore-rooms"))
 row(main,cards.size()-main,570,50)
 header=hit(Rect2(52,287,265,46),"Start selected activity",activate,false)

func _field_help() -> void:
 if not is_visible_in_tree() or menu.page!="training" or not menu.ship.paused or coach.pilot!=menu.ship.profile:return
 coach.help_here()
 menu.ship._pause(false)

func slot_for(id:String) -> int:
 for i in main_count:
  if cards[i].id==id:return i
 return -1

func activate() -> void:
 if menu.highlighted<0 or menu.highlighted>=main_count:return
 menu.items[menu.highlighted].pressed.emit()

func _select(slot:int) -> void:
 menu.highlighted=slot
 if page=="training":
  bookmarks[tab]=cards[slot].id
  header.visible=slot<main_count
  if header.visible:last_lesson=slot
 queue_redraw()

func hit(rect:Rect2,label:String,callback:Callable,selectable:bool) -> Button:
 var b:=Button.new();add_child(b)
 b.text=t(label);b.accessibility_name=b.text;b.clip_text=true
 b.add_theme_font_size_override("font_size",12)
 b.position=rect.position;b.size=rect.size
 b.self_modulate=Color.TRANSPARENT # Art and labels are drawn in one pass below.
 b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 b.pressed.connect(callback)
 if selectable:
  var slot:int=menu.items.size()
  menu.items.append(b)
  b.focus_entered.connect(_select.bind(slot))
  # Opening a page under a stationary pointer must not steal pad focus.
  b.gui_input.connect(func(e):
   if e is InputEventMouseMotion and not e.relative.is_zero_approx() and is_visible_in_tree():b.grab_focus())
 else:
  b.focus_mode=FOCUS_NONE
  b.mouse_entered.connect(queue_redraw)
  b.mouse_exited.connect(queue_redraw)
  b.button_down.connect(queue_redraw)
  b.button_up.connect(queue_redraw)
 return b

func choice(id:String,label:String,icon:String,callback:Callable,help:="") -> void:
 cards.append({"id":id,"label":t(label),"icon":icon,"help":t(help),"callback":callback})

func row(start:int,count:int,y:int,height:int) -> void:
 var line:=[]
 var width:=(1104.-(count-1)*12.)/count
 for i in count:
  var index:=start+i
  var data:Dictionary=cards[index]
  data.box=Rect2(24+i*(width+12),y,width,height)
  var cb:Callable=data.callback
  hit(data.box,data.label,cb,true)
  line.append(index)
 rows.append(line)

func navigate(event:InputEvent) -> bool:
 var dx:=int(event.is_action_pressed("ui_right",true))-int(event.is_action_pressed("ui_left",true))
 var dy:=int(event.is_action_pressed("ui_down",true))-int(event.is_action_pressed("ui_up",true))
 if dx==0 and dy==0:return false
 var pos:int=menu.highlighted
 for r in rows.size():
  var i:int=rows[r].find(pos)
  if i<0:continue
  if dy!=0:
   var next:Array=rows[posmod(r+dy,rows.size())]
   var x:float=cards[pos].box.get_center().x
   pos=next[0]
   for n in next:
    if absf(cards[n].box.get_center().x-x)<absf(cards[pos].box.get_center().x-x):pos=n
  elif page=="training" and studio.is_empty() and (i+dx<0 or i+dx>=rows[r].size()):
   menu.switch_training(tab+dx);return true
  else:pos=rows[r][posmod(i+dx,rows[r].size())]
  menu.items[pos].grab_focus()
  return true
 return false

func tab_rect(i:int) -> Rect2:
 return Paper.tab_area(Vector2(68.,16.),1016.,coach.TABS.size(),i)

func label(at:Vector2,value:String,width:float,px:int,colour:Color,center:=false,strong:=false) -> void:
 Paper.print_at(self,at,t(value),width,px,colour,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,900 if strong else 800)

# The illustrator uses these callbacks for the actual instruments, route
# diagram and cargo manifest in the right half of the lesson.
func frame(rect:Rect2,fill:Color,edge:Color,r:=12,w:=1) -> void:
 draw_style_box(Paper.frame(fill,edge,0,0,r,w),rect)

func symbol(key:String,pos:Vector2,px:int,colour:Color) -> void:
 Paper.Icons.draw(self,key,pos,px,colour)

func _process(_dt:float) -> void:
 if not is_visible_in_tree():return
 if recent_key!=coach._accept():recent_key=coach._accept();queue_redraw()

func _draw() -> void:
 if cards.is_empty() or not visible or menu.highlighted<0 or menu.highlighted>=cards.size():return
 Paper.card(self,Rect2(Vector2.ZERO,size))
 if page=="training":
  for i in tabs.size():
   var box:=tab_rect(i)
   var active:=i==tab
   var hover:=tabs[i].is_hovered()
   var ink:=Paper.tab_pill(self,box,active,hover)
   symbol(coach.TABS[i][1],box.position+Vector2(22,23),21,ink)
   label(box.position+Vector2(39,30),coach.TABS[i][0],box.size.x-48,19,ink,true,true)
  if not studio.is_empty():
   symbol("ship" if studio=="flight_pod" else "sos",Vector2(53,40),36,Paper.HEAD)
   label(Vector2(88,51),L.t(Studios.NAMES[studio],"nearshore-rooms"),650,29,Paper.HEAD,false,true)
   var count:=0
   for id in Studios.PROGRAMS[studio]:
    if id in coach.done:count+=1
   label(Vector2(782,48),t("Completed")+"   %d / %d"%[count,main_count],339,22,Paper.HEAD,true,true)
  elif not menu.ship.prompts.touch:
   var pair:PackedStringArray=menu.ship.prompts.glyph("tab_pair").split(" ",false)
   for i in mini(2,pair.size()):
    var key:=Rect2(16.+i*1074.,23.,46.,32.)
    Paper.pill(self,key,Paper.PAPER)
    label(key.position+Vector2(1.,22.),pair[i],44.,17,Paper.HEAD,true,true)
  _poster(cards[last_lesson])
  draw_line(Vector2(26,557),Vector2(1126,557),Paper.RULE,2.)
 elif page=="voyage_invite":_poster({"id":"invite"})
 else:_report()
 for i in cards.size():_tile(i,i==menu.highlighted)

func _plate(panel:Rect2,id:String) -> void:
 art.paint(panel,id,tab if page=="training" else 0)
 # Leave the original scene and its live diagrams intact on the right.
 # The text area, including the action, always has a solid paper backing.
 draw_rect(Rect2(panel.position-Vector2(2,2),Vector2(530,panel.size.y+4)),Paper.PAPER)
 Paper.card(self,Rect2(panel.position,Vector2(544,panel.size.y)),Paper.PAPER,23,false)
 frame(panel.grow(10),Color.TRANSPARENT,Paper.CREAM,32,12)
 frame(panel,Color.TRANSPARENT,Paper.RULE,22,2)

func current_note(id:String)->Dictionary:
 if page!="training" or not header.visible:return {}
 return coach.lesson_note(id)

func _current(y:float,note:Dictionary) -> void:
 # Explain the same observed step the pilot just left. Never tick a lesson
 # from the pause screen or reset the motion reference on resume.
 var count:int=note.count
 var progress:="    ·    %d / %d"%[mini(note.step+1,count),count] if count>1 else ""
 var text:String=note.title+progress
 var span:=minf(494.,Card.width(text,16)+32.)
 Paper.pill(self,Rect2(48,y+14,span,34),Paper.SELECTED)
 Card.line(self,Rect2(62,y+14,span-28,34),text,16,Paper.HEAD)
 var x:=49.
 if note.key!="":x=Card.keycap(self,Vector2(x,y+78),note.key,coach.pad,132.,18)+12.
 Card.line(self,Rect2(x,y+52,542.-x,52),note.action,30,Paper.DARK)
 var alt:String=note.alternate
 Card.note(self,Rect2(50,y+106,492,64 if alt!="" else 93),note.why,20)
 if alt!="":
  symbol("next",Vector2(61,y+184),17,Paper.HEAD)
  Card.line(self,Rect2(80,y+168,456,32),alt,18,Paper.HEAD)

func _poster(info:Dictionary) -> void:
 var id:String=info.id
 var voyage:=id in ["voyage","invite"]
 var y:=80. if page=="training" else 24.
 var sim:bool=id in coach.SCHOOL or id in coach.DRILLS
 var tag:="SIMULATOR    /    NO COST" if sim else "LIVE TRAINING"
 var title:String=info.get("label","")
 var copy:String=info.get("help","")
 var action:="Start exercise" if sim else "Start lesson"
 var tone:=accent
 if voyage:
  var p=coach.trip.progress
  var resume:bool=p.decision=="started"
  title="First voyage" if not resume else coach.trip.TITLES[p.chapter][0]
  tag=t("FIRST VOYAGE    /    %02d OF %02d")%[p.STAGES.find(p.chapter)+1,p.STAGES.size()] if resume else "GUIDED TRIP    /    ABOUT 35 MIN"
  if id=="invite":title="Try the new first voyage?"
  action="Resume voyage" if resume else ("Replay voyage" if p.decision=="complete" else "Start voyage")
  copy=coach.trip.description() if resume else coach.trip.text("Take a delivery or go straight to an island survey. Pause and resume whenever you like.")
  tone=Paper.SUN
 elif id==coach.lesson and not coach.voyage:action="Resume lesson"
 elif id in coach.done:action="Practise again"
 tag=t(tag)
 if id=="trial" and coach.record>0:tag+="    /    "+t("Best %.2f s")%coach.record
 _plate(Rect2(24,y,1104,274),id)
 var note:=current_note(id)
 if not note.is_empty():_current(y,note)
 else:
  var tag_width:=minf(498.,Paper.face().get_string_size(tag,0,-1,16).x+30.)
  Paper.pill(self,Rect2(48,y+14,tag_width,34),tone)
  label(Vector2(62,y+37),tag,tag_width-28,16,Paper.DARK,false,true)
  label(Vector2(48,y+92),title,494,41,Paper.DARK,false,true)
  Paper.lines(self,Rect2(50,y+104,492,95),t(copy),20,Paper.DARK)
 if id=="invite":
  label(Vector2(52,y+238),"Available later in Journal",480,19,Paper.HEAD);return
 if header.visible:
  var box:=header.get_rect()
  Paper.pill(self,box,Paper.SEA if header.button_pressed else Paper.HEAD,Paper.HONEY if header.is_hovered() else Paper.HEAD,3)
  if coach.pad:Paper.Icons.pad_button(self,recent_key,box.position+Vector2(29,23),Paper.CREAM,Paper.HEAD)
  else:
   Paper.pill(self,Rect2(box.position+Vector2(10,9),Vector2(56,28)),Paper.CREAM)
   label(box.position+Vector2(11,29),recent_key,54,16,Paper.HEAD,true,true)
  label(box.position+Vector2(69,30),action,163,20,Paper.CREAM,true,true)
  symbol("next",box.position+Vector2(241,23),18,Paper.CREAM)
 else:
  var selected:Dictionary=cards[menu.highlighted]
  Paper.lines(self,Rect2(50,y+205,490,60),selected.help if selected.help!="" else selected.label,18,Paper.HEAD)
 if voyage and header.visible:art.route(y+224)
 elif header.visible and id in coach.done:
  symbol("assigned",Vector2(350,y+230),22,Paper.HEAD)
  label(Vector2(369,y+237),"Completed",159,18,Paper.HEAD)

func _tile(i:int,focus:bool) -> void:
 var data:Dictionary=cards[i]
 var id:String=data.id
 var rect:Rect2=data.box
 var footer:bool=page=="training" and i>=main_count
 var tone:Color=PAINT[i%PAINT.size()]
 if id=="voyage":tone=Paper.SUN
 if id=="stop":tone=Paper.PEACH
 Paper.row(self,rect,focus,false,id=="stop",18)
 var center:=rect.get_center()
 var words:String=t("First voyage") if id=="voyage" else data.label
 var ink:=Paper.HEAD if focus else Paper.DARK
 if footer:
  var width:=minf(rect.size.x-50,Paper.face().get_string_size(words,0,-1,19).x+2)
  symbol(data.icon,Vector2(center.x-width*.5-15,center.y),21,Paper.ROSE if id=="stop" else Paper.HEAD)
  if Paper.face().get_string_size(words,0,-1,16).x>width:
   Paper.lines(self,Rect2(center.x-width*.5+15,rect.position.y+3,width,44),words,17,ink,900,HORIZONTAL_ALIGNMENT_CENTER)
  else:label(Vector2(center.x-width*.5+15,center.y+7),words,width,19,ink,true,true)
 elif page!="training":
  draw_circle(center+Vector2.UP*18,24,tone,true,-1,true)
  symbol(data.icon,center+Vector2.UP*18,31,Paper.DARK)
  label(Vector2(rect.position.x+8,center.y+34),words,rect.size.x-16,20,ink,true,true)
 else:
  var x:=rect.position.x
  draw_circle(Vector2(x+36,center.y),23,tone,true,-1,true)
  symbol(data.icon,Vector2(x+36,center.y),27,Paper.DARK)
  var complete:bool=id in coach.done or (id=="voyage" and coach.trip.progress.decision=="complete")
  var active:bool=(id==coach.lesson and not coach.voyage) or (id=="voyage" and coach.trip.progress.decision=="started")
  var width:=rect.size.x-80
  var room:=48. if complete or active else 65.
  var px:=19
  var face:=Paper.face()
  while px>14 and face.get_multiline_string_size(words,0,width,px).y>room:px-=1
  var height:=face.get_multiline_string_size(words,0,width,px).y
  var top:=center.y-height*.5-(11 if complete or active else 0)
  draw_multiline_string(face,Vector2(x+68,top+face.get_ascent(px)),words,0,width,px,2,ink)
  if complete or active:
   label(Vector2(x+68,center.y+29),"Resume" if active else "Completed",width,16,Paper.HEAD,false,true)

func _report() -> void:
 var trip=coach.trip
 _plate(Rect2(24,24,1104,216),"report")
 label(Vector2(50,68),"CAPTAIN’S LOG    /    FIRST VOYAGE",494,17,Paper.HEAD,false,true)
 label(Vector2(48,127),"Voyage complete",496,42,Paper.DARK,false,true)
 Paper.lines(self,Rect2(50,145,490,74),t("Choose a new activity or keep exploring."),21,Paper.HEAD)
 var wins:Array=trip.results()
 for i in wins.size():
  var w:float=(1104.-12.*(wins.size()-1))/wins.size()
  var rect:=Rect2(24+i*(w+12),257,w,99)
  Paper.card(self,rect,PAINT[i],19,false)
  var at:=rect.position
  if wins[i][0]=="sample":art.sample(trip.sample,at+Vector2(47,49),86)
  elif wins[i][0]=="cartridge":art.cartridge(trip.sample,at+Vector2(47,49),89)
  else:symbol(wins[i][0],at+Vector2(47,49),39,Paper.HEAD)
  label(at+Vector2(95,30),wins[i][1],w-108,16,Paper.HEAD,false,true)
  Paper.lines(self,Rect2(at+Vector2(95,37),Vector2(w-108,55)),t(wins[i][2]),21,Paper.DARK,900)
