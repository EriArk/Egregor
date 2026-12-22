# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The visible tile and its hit area share one rect. StartMenu still owns
## the actual callbacks, gamepad focus, pause state and simulator lifecycle.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Art=preload("training_art.gd")
const BASE:=Vector2(1152,642)
const DARK:=Color("0a1c29")
const INK:=Deck.INK
const GOLD:=Color("ffda86")
const MINT:=Color("70efd2")
const BLUE:=Color("87cfff")
const PEACH:=Color("ffa98b")
const LILAC:=Color("ccbaff")
const MUTED:=Color("afcbd4")
const PAINT:=[MINT,GOLD,BLUE,PEACH,LILAC,Color("b2e794"),Color("91a9ff"),Color("ffb6c2")]
var menu
var coach
var page:String
var tab:int
var cards:Array[Dictionary]=[]
var rows:Array=[]
var header:Button
var art:=Art.new()
var font:Font
var bold:FontVariation
var accent:Color
var recent_key:=""

func _ready() -> void:
 mouse_filter=MOUSE_FILTER_STOP
 get_viewport().size_changed.connect(fit)
 art.board=self

func fit() -> void:
 var screen:=get_viewport_rect().size
 scale=Vector2.ONE*minf((screen.x-32.)/size.x,(screen.y-24.)/size.y)
 position=((screen-size*scale)*.5).round()

func open(owner) -> void:
 menu=owner;coach=menu.ship.training;page=menu.page;tab=menu.training_tab
 font=coach.trip.font()
 bold=FontVariation.new();bold.base_font=font;bold.variation_embolden=.55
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
  choice("desk","New job","ticket",menu.begin_lesson.bind("desk"))
  choice("charting","Island survey","chart",menu.begin_lesson.bind("charting"))
  choice("academy","Flight academy","ship",menu.academy)
  choice("wiki","Encyclopedia","search",menu.open_wiki)
  choice("continue","Continue","play",menu.back)
  row(0,5,382,103)
 var focus_index:=0
 if page=="training":
  focus_index=coach.suggested(tab)
  if tab==0:
   if coach.voyage or (coach.lesson=="" and coach.trip.progress.decision not in ["skip","complete"]):focus_index=0
   else:focus_index+=1
 menu.items[focus_index].grab_focus()
 recent_key=coach._accept()
 queue_redraw()

func t(value:String)->String:
 return coach.trip.text(value)

func _curriculum() -> void:
 for i in coach.TABS.size():
  hit(tab_rect(i),coach.TABS[i][0],menu.switch_training.bind(i),false)
 if tab==0:choice("voyage",coach.trip.caption(),"course",menu.begin_voyage)
 for id in coach.section(tab):
  var info:Array=coach.LESSONS[id]
  choice(id,info[0],info[1],menu.begin_lesson.bind(id),info[2])
 var main:=cards.size()
 var first:=ceili(main*.5)
 row(0,first,372,81)
 row(first,main-first,464,81)
 if tab==0 and coach.trip.survey_allowed():
  choice("survey",coach.trip.text(coach.trip.SURVEY),"scan",menu.survey,coach.trip.text("Fly to an island and scan a specimen. No shipment or compression module needed."))
 if tab==0 and coach.trip.can_finish_scan():
  choice("reading",coach.trip.text(coach.trip.READING),"assigned",menu.finish_scan,coach.trip.text("Use your recorded discovery. Return aboard for the report."))
 if coach.lesson in coach.GOALS and not coach.voyage:
  choice("goal","Resume · "+coach.GOALS[coach.lesson][0],coach.GOALS[coach.lesson][1],menu.begin_lesson.bind(coach.lesson))
 choice("wiki","Encyclopedia","search",menu.open_wiki,"Look up a topic or launch a related exercise.")
 if coach.lesson!="":choice("stop","Stop training","clear",menu.stop_training,"Keep your voyage checkpoint. Restart from Training when ready.")
 choice("back","Back","back",menu.back,"Return to the pause menu.")
 row(main,cards.size()-main,570,50)
 header=hit(Rect2(52,287,265,46),"Start selected activity",activate,false)

func activate() -> void:
 menu.items[menu.highlighted].pressed.emit()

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
  b.focus_entered.connect(func():menu.highlighted=slot;queue_redraw())
  # Opening a page under a stationary pointer must not steal pad focus.
  b.gui_input.connect(func(e):
   if e is InputEventMouseMotion and not e.relative.is_zero_approx() and is_visible_in_tree():b.grab_focus())
 else:b.focus_mode=FOCUS_NONE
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
  elif page=="training" and (i+dx<0 or i+dx>=rows[r].size()):
   menu.switch_training(tab+dx);return true
  else:pos=rows[r][posmod(i+dx,rows[r].size())]
  menu.items[pos].grab_focus()
  return true
 return false

func tab_rect(i:int) -> Rect2:
 return Rect2(69+i*170,16,164,46)

func label(at:Vector2,value:String,width:float,px:int,colour:Color,center:=false,strong:=false) -> void:
 value=t(value)
 var face:Font=bold if strong else font
 px=mini(px,floori(px*width/maxf(width,face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)))
 draw_string(face,at,value,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,width,px,colour)

func frame(rect:Rect2,fill:Color,edge:Color,r:=12,w:=1) -> void:
 draw_style_box(Deck.frame(fill,edge,0,0,r,w),rect)

func symbol(key:String,pos:Vector2,px:int,colour:Color) -> void:
 Deck.Icons.draw(self,key,pos,px,colour)

func _process(_dt:float) -> void:
 if not is_visible_in_tree():return
 if recent_key!=coach._accept():recent_key=coach._accept();queue_redraw()

func _draw() -> void:
 if cards.is_empty() or not visible or menu.highlighted>=cards.size():return
 var outer:=Deck.frame(Color("0b202d"),Color("456671"),0,0,22,2)
 outer.shadow_color=Color("000b13aa");outer.shadow_size=14
 draw_style_box(outer,Rect2(Vector2.ZERO,size))
 var selected:Dictionary=cards[menu.highlighted]
 if page=="training":
  for i in coach.TABS.size():
   var box:=tab_rect(i)
   var focus:bool=i==tab
   var tint:Color=PAINT[i]
   if focus:frame(box,tint,tint,12)
   symbol(coach.TABS[i][1],box.position+Vector2(22,23),21,DARK if focus else tint)
   label(box.position+Vector2(39,30),coach.TABS[i][0],box.size.x-48,19,DARK if focus else INK,true,focus)
  for i in 2:
   var key:String=menu.ship.prompts.button_name(JOY_BUTTON_LEFT_SHOULDER+i) if coach.pad else ["[","]"][i]
   label(Vector2(19+i*1072,46),key,42,17,MUTED,true,true)
  var focus:Dictionary=selected if selected.box.position.y<560 else cards[0]
  header.visible=focus==selected
  _poster(focus)
  draw_line(Vector2(26,557),Vector2(1126,557),Deck.LINE)
 elif page=="voyage_invite":_poster({"id":"invite"})
 else:_report()
 for i in cards.size():_tile(i,i==menu.highlighted)

func _poster(info:Dictionary) -> void:
 var id:String=info.id
 var voyage:=id in ["voyage","invite"]
 var y:=80. if page=="training" else 24.
 var sim:bool=id in coach.SCHOOL or id in coach.DRILLS
 var tag:="SIMULATOR    /    NO COST" if sim else "LIVE TRAINING"
 var title:String=info.get("label","")
 var copy:String=info.get("help","")
 var action:="Start exercise" if sim else "Start lesson"
 var tone:Color=accent
 if voyage:
  var p=coach.trip.progress
  var resume:bool=p.decision=="started"
  title="First voyage" if not resume else coach.trip.TITLES[p.chapter][0]
  tag=t("FIRST VOYAGE    /    %02d OF %02d")%[p.STAGES.find(p.chapter)+1,p.STAGES.size()] if resume else "GUIDED TRIP    /    ABOUT 35 MIN"
  if id=="invite":title="Try the new first voyage?"
  action="Resume voyage" if resume else ("Replay voyage" if p.decision=="complete" else "Start voyage")
  copy=coach.trip.description() if resume else coach.trip.text("Take a delivery or go straight to an island survey. Pause and resume whenever you like.")
  tone=GOLD
 elif id==coach.lesson and not coach.voyage:action="Resume lesson"
 elif id in coach.done:action="Practise again"
 if id=="trial" and coach.record>0:tag+="    /    BEST %.2f s"%coach.record
 var panel:=Rect2(24,y,1104,274)
 art.paint(panel,id,tab)
 label(Vector2(52,y+39),tag,520,16,tone,false,true)
 label(Vector2(50,y+95),title,535,46,INK,false,true)
 draw_multiline_string(font,Vector2(52,y+132),copy,HORIZONTAL_ALIGNMENT_LEFT,508,20,3,Color("d4ebed"))
 if id=="invite":
  label(Vector2(52,y+238),"Available later in Training",495,18,MINT);return
 if header.visible:
  var box:=header.get_rect()
  frame(box,tone,tone,23)
  if coach.pad:Deck.Icons.pad_button(self,recent_key,box.position+Vector2(29,23),DARK,tone)
  else:
   frame(Rect2(box.position+Vector2(10,9),Vector2(56,28)),Color(DARK,.06),Color(DARK,.6),7)
   label(box.position+Vector2(11,29),recent_key,54,16,DARK,true,true)
  label(box.position+Vector2(69,30),action,165,20,DARK,true,true)
  symbol("next",box.position+Vector2(241,23),18,DARK)
 if voyage:art.route(y+224)
 elif id in coach.done:
  symbol("assigned",Vector2(358,y+230),22,MINT);label(Vector2(377,y+237),"Completed",141,19,MINT)

func _tile(i:int,focus:bool) -> void:
 var data:Dictionary=cards[i]
 var id:String=data.id
 var rect:Rect2=data.box
 var footer:bool=rect.position.y>=560
 var tone:Color=PAINT[i%PAINT.size()]
 if id=="voyage":tone=GOLD
 if id=="stop":tone=PEACH
 var fill:=DARK.lerp(tone,.22 if focus else (.04 if footer else .105))
 frame(rect,fill,GOLD if focus else DARK.lerp(tone,.27),14,3 if focus else 1)
 var center:=rect.get_center()
 var name:String=data.label
 if id=="voyage":name=t("First voyage")
 if footer:
  var width:=minf(rect.size.x-58,font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+2)
  symbol(data.icon,Vector2(center.x-width*.5-15,center.y),21,tone)
  label(Vector2(center.x-width*.5+15,center.y+7),name,width,19,INK,true)
 elif page!="training":
  symbol(data.icon,center+Vector2.UP*15,34,tone)
  label(Vector2(rect.position.x+6,center.y+31),name,rect.size.x-12,20,INK,true,true)
 else:
  var x:float=rect.position.x
  draw_circle(Vector2(x+37,center.y),23,tone,true,-1,true)
  symbol(data.icon,Vector2(x+37,center.y),27,DARK)
  var complete:bool=id in coach.done or (id=="voyage" and coach.trip.progress.decision=="complete")
  var active:bool=(id==coach.lesson and not coach.voyage) or (id=="voyage" and coach.trip.progress.decision=="started")
  var width:=rect.size.x-85
  if complete or active:
   label(Vector2(x+72,center.y-3),name,width,19,INK,false,true)
   label(Vector2(x+72,center.y+21),"Resume" if active else "Completed",width,16,GOLD if active else MINT)
  else:
   var lines:=font.get_multiline_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,width,19)
   draw_multiline_string(font,Vector2(x+72,center.y+(7 if lines.y<32 else -5)),name,HORIZONTAL_ALIGNMENT_LEFT,width,19,2,INK)

func _report() -> void:
 var trip=coach.trip
 art.paint(Rect2(24,24,1104,216),"report",0)
 label(Vector2(52,68),"CAPTAIN’S LOG    /    FIRST VOYAGE",510,17,GOLD,false,true)
 label(Vector2(50,127),"Voyage complete",550,46,INK,false,true)
 label(Vector2(52,172),"Choose a new activity or keep exploring.",530,21,INK)
 var wins:Array=trip.results()
 for i in wins.size():
  var w:float=(1104.-12.*(wins.size()-1))/wins.size()
  var rect:=Rect2(24+i*(w+12),257,w,99)
  frame(rect,Deck.SURFACE,Deck.LINE,14)
  var at:=rect.position
  if wins[i][0]=="sample":art.sample(trip.sample,at+Vector2(47,49),86)
  elif wins[i][0]=="cartridge":art.cartridge(trip.sample,at+Vector2(47,49),89)
  else:symbol(wins[i][0],at+Vector2(47,49),39,PAINT[i])
  label(at+Vector2(95,36),wins[i][1],w-108,15,PAINT[i],false,true)
  label(at+Vector2(95,70),wins[i][2],w-108,22,INK,false,true)
