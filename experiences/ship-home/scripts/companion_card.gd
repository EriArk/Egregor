# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Hold a conversation in the actual cabin. No pause menu, modal OS dialog,
## inventory panel or commitment until the captain makes an explicit choice.
const Memory=preload("companion_memory.gd")
const L=Memory.L
const Face=preload("companion_card_face.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Talk=preload("conversations/helper.gd")
const ADJUST:=["presence","frequency","character","radio_note","fuel_note","effects","pulse","light","spoken","accent"]
var talk:=Talk.new()
var leaving:=false
var link
var paper:=Control.new()
var input:=LineEdit.new()
var keys:=preload("link_keys.gd").new()
var screen:=""
var prev:=""
var row:=0
var entries:Array=[]
var notice:=""
var bookmarks:={}
var first:=0
var contact:=""
var finger:=-1
var device:=-1
var origin:=Vector2.ZERO
var scrolled:=false
var hover_back:=false
var fitting_headset:=false
var spoken:=""
var accent:=""
var face:=Face.new()
const Questions=preload("companion_questions.gd")
var answers:={}
var asked:=""
var refresh_in:=.0

func bind(helper):
 link=helper
 hide();set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 for node in [paper,input,keys]:
  if node==paper:add_child(node)
  else:paper.add_child(node)
 paper.size=Vector2(1280,720);paper.draw.connect(paint)
 paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
 input.position=Face.FIELD.position;input.size=Face.FIELD.size
 input.max_length=18;input.context_menu_enabled=false
 input.add_theme_font_size_override("font_size",26)
 input.text_changed.connect(func(_text):notice="";paper.queue_redraw())
 input.focus_entered.connect(paper.queue_redraw)
 input.focus_exited.connect(paper.queue_redraw)
 input.hide();keys.position=Face.KEYS;keys.field=input;keys.hide()
 keys.mouse_filter=MOUSE_FILTER_IGNORE
 keys.finished.connect(_end_keys)
 link.ship.prompts.device_changed.connect(paper.queue_redraw)
 resized.connect(fit);fit()

func fit():
 cancel_contact()
 var k:=minf(size.x/1280.,size.y/720.)
 paper.scale=Vector2.ONE*maxf(.001,k)
 paper.position=(size-paper.size*k)*.5

func _notification(what:int):
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED] and visible and link:
  cancel_contact()
  link.quiet()

func t(key:String)->String:return Memory.t(key)

func open_card():
 if visible or link.ship.speech.visible:return
 prev="";bookmarks.clear()
 fit()
 Paper.stationery(self)
 input.add_theme_font_override("font",Paper.face(850))
 show();paper.show()
 page("preferences" if link.memory.option_for("presence")==3 else ("main" if link.memory.option_for("met") else "hello"))
 if screen in ["hello","main"]:
  var greeting:String=link.facts.personal(link.facts.WALK) if link.ship.outside else link.facts.introduction()
  if link.memory.headset():greeting="Hello, Captain. Can you hear me?"
  if not talk.begin(self,Talk.greeting(link,greeting)):message(greeting)

func finish():
 hide();leaving=false;talk.stop();cancel_contact()
 input.release_focus();input.hide();keys.hide()
 fitting_headset=false
 screen="";notice="";prev="";entries.clear();accent="";spoken=""
 answers.clear();asked="";bookmarks.clear();first=0;row=0

func page(id:String):
 if talk.active():return
 cancel_contact()
 if screen!="" and screen!="forget" and row<entries.size():
  bookmarks[screen]=[entries[row].id,first]
 if id!="sound":fitting_headset=false
 prev=screen
 screen=id;row=0;first=0;notice="";entries=[]
 asked="";answers.clear()
 if id=="ask":
  notice="What’s on your mind, Captain?"
  answers=Questions.list(link.facts)
  refresh_in=.38
 input.hide();input.release_focus();keys.hide()
 if id=="notes":notice="Tell me what you’d like a nudge about. I’ll wait till you have a moment."
 if id=="forget":notice="Forget our trips and clear the pier pin? Your journal, promises and progress stay."
 if id=="find":notice="Which station shall I show you?"
 if id=="preferences":
  notice="If we change ships, I’ll remember your settings. I’ll carry my gyroscope myself."
  if link.memory.option_for("presence")!=3:link.voice.probe()
 if id=="name":
  input.text=link.memory.option_for("nickname")
  input.placeholder_text=t("Little fox")
  input.show();input.grab_focus();input.select_all()
  notice="What will you call me? Leave it blank if you like Little fox. I do."
  if link.ship.prompts.gamepad:keyboard()
 if id=="sound":choose_voice()
 rebuild()

func keyboard():
 cancel_contact()
 keys.show_keys()
 _translate_keys()

func _translate_keys():
 for i in 4:
  keys.get_child(i+34).text=t(["Shift","Space","Erase","Done"][i])
 face.keyboard(keys)
 paper.queue_redraw()

func _end_keys():
 cancel_contact();keys.hide();row=0;paper.queue_redraw()

# No menu event is forwarded through the page. Done restores this exact
# list. A second, explicit choice is needed to set a pin or request a guide.
func reply(value:String,depart:=false)->bool:
 if talk.active():return false
 leaving=depart
 var note:String=link.facts.device_name(link.facts.actual(link.guide)) if depart else ""
 if talk.begin(self,[value],[],note):return true
 leaving=false;message(value)
 return false

func reply_done(answer:String):
 if not visible:return
 if leaving:
  leaving=false
  # The captain already selected the destination and do_action saved the
  # order. This only releases the visit, never dispatches another command.
  var resume:bool=not (link.ship.transit_locked or link.ship.closing or link.ship.suspended_for_focus)
  link.close(resume)
  if resume and answer=="done" and link.motor:link.motor.play_cue("takeoff")
  return
 if screen=="ask" and answer=="" and asked!="":
  asked="";notice="What’s on your mind, Captain?"
 paper.show();rebuild()

func message(value:String):
 notice=value;rebuild()
 link.speak(value)

func option(id:String,key:String,icon:String,extra:="",literal:=false):
 entries.append({"id":id,"title":key if literal else t(key),"icon":icon,"value":extra})

func rebuild():
 if not visible:return
 if finger!=-1:cancel_contact()
 var mem=link.memory
 var prior:String=entries[row].id if row<entries.size() else ""
 if entries.is_empty() and bookmarks.has(screen):
  prior=bookmarks[screen][0];first=bookmarks[screen][1]
 entries=[]
 match screen:
  "hello":
   option("hello","Say hello","chat")
   option("name","Give a name","user")
   if mem.visible():
    option("find","Show me","pin")
    option("nest","Rest in your nest","charge")
   option("preferences","Settings","tune")
  "main":
   if mem.visible():option("pat","Pet","life")
   option("ask","Ask","chat")
   if mem.visible():
    if not link.ship.outside:option("find","Show me","pin")
    option("wait" if mem.option_for("order")=="follow" else "follow","Stay here" if mem.option_for("order")=="follow" else "Come with me","manual" if mem.option_for("order")=="follow" else "friends")
    option("nest","Rest in your nest","charge")
   option("hush","End quiet time" if mem.option_for("hush") else "Quiet until docking","listen" if mem.option_for("hush") else "listen_off")
   if not link.ship.outside:option("preferences","Settings","tune")
  "ask":
   for key in answers:
    var answer:Dictionary=answers[key]
    var sub:=""
    if key==asked:sub=t("Take me there" if mem.visible() and answer.target!="" else "Repeat")
    if key=="pier" and key==asked:sub=t(answer.mark)
    option("ask/"+key,answer.title,answer.icon,sub)
  "find":
   for id in link.facts.hints_for_player():
    var actual:String=link.facts.actual(id)
    option("find/"+id,link.facts.device_name(actual),link.facts.LOOK.get(actual,["","modules"])[1],"",true)
  "preferences":
   option("presence","Presence","friends",t(mem.MODES[mem.option_for("presence")]))
   option("name","Name","user",mem.name_for())
   option("character","Personality","chat",t(mem.NATURES[mem.option_for("character")]))
   option("notes","Hints & memory","manual",t(mem.LEVELS[mem.option_for("frequency")]))
   option("sound","Voice & sound","listen")
   option("light","Glow","charge",t("On" if mem.option_for("light") else "Off"))
   option("pulse","Light pulse","auto",t("On" if mem.option_for("pulse") else "Off"))
  "notes":
   option("frequency","Hints","chat",t(mem.LEVELS[mem.option_for("frequency")]))
   option("radio_note","Radio signals","radio",t(mem.NOTES[mem.option_for("radio_note")]))
   option("fuel_note","Low fuel","fuel",t(mem.NOTES[mem.option_for("fuel_note")]))
   option("restore_tips","Restore hints","auto")
   option("forget","Forget shared trips","clock")
  "forget":
   option("keep","Keep memories","friends")
   option("clear","Forget shared trips","clock")
  "name":
   option("save_name","Save name","assigned")
   option("keys","Keyboard","controller")
  "sound":
   option("effects","Mechanical sounds","tune",t("On" if mem.option_for("effects") else "Off"))
   if not link.voice.languages().is_empty():
    if spoken not in link.voice.languages():choose_voice()
    option("spoken","Spoken language","globe",L.NAMES[L.LANGS.find(spoken)])
    var list:Array=link.voice.choices(spoken)
    var k:=list.find_custom(func(item):return item.id==accent)
    if k<0 and not list.is_empty():accent=list[0].id;k=0
    var bundled:bool=accent==link.voice.KIT
    option("accent","Local voice","listen",t("Little fox") if bundled else (list[k].name if k>=0 else "—"))
    option("preview","Listen","play")
    var enable:bool=fitting_headset or mem.option_for("presence")==3
    var active:bool=mem.option_for("presence") in [0,2] and spoken==mem.option_for("spoken") and accent==mem.option_for("voice")
    var label:="Use in headset" if enable else ("Enable speech" if mem.option_for("presence")==1 else "Use this voice")
    option("voice",label,"speaking",t("On") if active and not enable else "")
    if notice in ["","Text only on this device.","Recorded lines. Other replies appear as text.","This device synthesizes my voice. The text stays in your screen language."]:
     notice="Recorded lines. Other replies appear as text." if bundled else "This device synthesizes my voice. The text stays in your screen language."
   elif notice=="":notice="Text only on this device."
   if mem.option_for("voice")!="":option("silent","Turn speech off","listen_off")
 for i in entries.size():
  if entries[i].id==prior:row=i;break
 row=clampi(row,0,maxi(0,entries.size()-1))
 reveal_row()
 paper.queue_redraw()

func reveal_row():
 first=clampi(first,maxi(0,row-Face.COUNT+1),mini(row,maxi(0,entries.size()-Face.COUNT)))

func question(key:String):
 # Recheck on activation, especially after another crew member handled it.
 var live:=Questions.list(link.facts)
 if not live.has(key) or not answers.has(key) or live[key]!=answers[key]:
  answers=live;asked="";notice="Oh, that’s changed. Let me look again.";rebuild();return
 var fact:Dictionary=live[key]
 if key=="pier" and asked==key:
  var clear:bool=link.memory.option_for("pier")==fact.site
  if not store({"pier":-1 if clear else fact.site}):return
  link.voice.hush()
  link.shore.pointed=false;link.shore.look_ahead=0.
  answers=Questions.list(link.facts)
  notice=Questions.Pier.CLEARED if clear else Questions.Pier.SET
  rebuild()
  return
 if link.memory.visible() and asked==key and fact.target!="":
  link.do_action("find/"+fact.target)
  return
 asked=key
 notice=Questions.answer(link.facts,fact)
 if not talk.begin(self,[fact.line],fact.args,t(fact.title)):
  asked="";notice="Oh, that’s changed. Let me look again.";rebuild();return
 link.cue=1.44
 if link.motor and not link.motor.muted:link.motor.play_cue("chirp")
 rebuild()

func tick(_dt:float):
 talk.tick()
 if not visible or leaving:return
 if screen=="ask":
  refresh_in-=_dt
  if refresh_in<=.0:
   refresh_in=.38
   var fresh:=Questions.list(link.facts)
   if fresh!=answers:
    cancel_contact()
    if asked!="" and fresh.get(asked)!=answers.get(asked):
     asked="";notice="Oh, that’s changed. Let me look again.";talk.stop();link.quiet()
    answers=fresh;rebuild()
 if talk.active():return
 if screen=="find":
  var latest:Array=link.facts.hints_for_player()
  if latest.size()!=entries.size() or (not latest.is_empty() and entries[0].id!="find/"+str(latest[0])):
   cancel_contact();rebuild()

func choose_voice():
 if link.voice.languages().is_empty():return
 spoken=link.memory.option_for("spoken")
 if spoken not in link.voice.languages():spoken=L.current()
 if spoken not in link.voice.languages():spoken=link.voice.languages()[0]
 accent=link.memory.option_for("voice")

func back():
 if not visible or link.ship.speech.visible:return
 cancel_contact()
 if keys.visible:_end_keys();return
 match screen:
  "name":
   var back_to:="preferences" if prev=="preferences" else ("main" if link.memory.option_for("met") else "hello")
   page(back_to)
  "preferences":
   if not link.memory.headset() and (not link.memory.visible() or not link.fox or not link.fox.visible):link.close()
   else:page("main" if link.memory.option_for("met") else "hello")
  "forget":page("notes")
  "sound","notes":link.voice.hush();page("preferences")
  "find","ask":page("main" if link.memory.option_for("met") else "hello")
  _:link.close()

func store(changes:Dictionary)->bool:
 if not link.memory.save(changes):
  notice="Could not save. Try again.";paper.queue_redraw();return false
 link.update_effects()
 return true

func change(id:String,step:int):
 var mem=link.memory
 if id in ["radio_note","fuel_note"]:
  var mode:=posmod(int(mem.option_for(id))+step,mem.NOTES.size())
  if store({id:mode}):
   link.facts.reset()
   notice="I’ll hold that thought till we land." if mode==1 else "Saved"
 elif id in ["pulse","light","effects"]:
  if store({id:not mem.option_for(id)}):notice="Saved"
 elif id in ["frequency","character","presence"]:
  var total:int={"frequency":mem.LEVELS.size(),"character":mem.NATURES.size(),"presence":mem.MODES.size()}[id]
  var n:=posmod(mem.option_for(id)+step,total)
  if id=="presence" and n==2 and mem.option_for("voice")=="":
   if not link.voice.languages().is_empty():
    fitting_headset=true
    page("sound")
    notice="Choose a voice to talk through the headset."
    paper.queue_redraw()
    return
   n=posmod(n+step,total)
  if store({id:n}):
   notice="Saved"
   if id=="presence":link.apply_presence()
   elif id=="character":message(link.facts.personal(link.facts.HELLO))
 elif id=="spoken":
  var codes:Array=link.voice.languages()
  if codes.is_empty():return
  link.voice.hush();notice=""
  spoken=codes[posmod(codes.find(spoken)+step,codes.size())];accent=""
 elif id=="accent":
  var list:Array=link.voice.choices(spoken)
  if list.is_empty():return
  link.voice.hush();notice=""
  accent=list[posmod(list.find_custom(func(item):return item.id==accent)+step,list.size())].id
 rebuild()

func act(id:String,step:=1):
 if not visible or link.ship.speech.visible or not link.memory.allowed():return
 if id=="back":back();return
 if id.begins_with("ask/"):question(id.get_slice("/",1));return
 if id=="keep":back();return
 if id=="clear":
  if screen!="forget":return
  if link.memory.forget_trips():
   link.quiet();link.facts.reset();page("notes");notice="I’ve cleared my trip memories and the pier pin."
  else:notice="Could not save. Try again."
  rebuild();return
 if id=="restore_tips":
  if store({"frequency":2,"radio_note":0,"fuel_note":0}):
   link.facts.reset();notice="Hints restored."
  rebuild();return
 if id in ["name","preferences","sound","find","ask","notes","forget"]:page(id);return
 if id in ADJUST:change(id,step);return
 if id=="save_name":
  if store({"nickname":Memory.nickname(input.text)}):back();notice="Saved";rebuild()
  return
 if id=="keys":keyboard();return
 if id=="preview":
  var sentence:String=link.facts.text("Hello, Captain. Can you hear me?",spoken)
  notice="Hello, Captain. Can you hear me?" if link.voice.preview(spoken,accent,sentence) else "I can’t use that voice just now. I’ll write instead."
  paper.queue_redraw();return
 if id in ["voice","silent"]:
  var settings:={"voice":accent,"spoken":spoken} if id=="voice" else {"voice":"","spoken":""}
  var mode:int=link.memory.option_for("presence")
  if id=="silent" and mode==2:settings.presence=1
  if id=="voice":
   if fitting_headset or mode==3:settings.presence=2
   elif mode==1:settings.presence=0
  if store(settings):
   link.voice.hush()
   if settings.has("presence"):link.apply_presence()
   if fitting_headset:page("preferences")
   notice="Saved";rebuild()
  return
 link.do_action(id)
 if visible:rebuild()

func go(d:int,horizontal:=false):
 if entries.is_empty() or talk.active():return
 hover_back=false
 if input.has_focus():input.release_focus()
 if horizontal and entries[row].id in ADJUST:
  change(entries[row].id,d);return
 row=posmod(row+d,entries.size())
 reveal_row()
 if screen=="find":notice="Which station shall I show you?"
 paper.queue_redraw()

func cancel_contact():
 contact="";finger=-1;device=-1;scrolled=false;hover_back=false
 if is_instance_valid(paper):paper.queue_redraw()

func _at(p:Vector2)->String:
 if Face.RETURN.has_point(p):return "back"
 if keys.visible:
  for i in keys.get_child_count():
   if keys.get_child(i).get_rect().has_point(p-keys.position):return "key/"+str(i)
  return ""
 for i in range(first,mini(first+Face.COUNT,entries.size())):
  if face.button(self,i).has_point(p):return entries[i].id
 if entries.size()>Face.COUNT:
  if Face.UP.has_point(p):return "up"
  if Face.DOWN.has_point(p):return "down"
 return ""

func _hover(id:String):
 var back_hot:=id=="back"
 if back_hot!=hover_back:hover_back=back_hot;paper.queue_redraw()
 if id.begins_with("key/"):
  var index:=id.get_slice("/",1).to_int()
  if keys.cursor!=index:
   keys.cursor=index;keys.refresh();_translate_keys()
  return
 for i in entries.size():
  if entries[i].id!=id:continue
  if row!=i:row=i;paper.queue_redraw()
  return

func _use(id:String,p:Vector2):
 if id=="back":back();return
 if keys.visible:
  if id.begins_with("key/"):
   keys.press(id.get_slice("/",1).to_int());_translate_keys()
  return
 if id=="up" or id=="down":
  if id=="up" and first>0:_scroll(-1)
  if id=="down" and first+Face.COUNT<entries.size():_scroll(1)
  return
 if row>=entries.size() or entries[row].id!=id:return
 var r:=face.button(self,row)
 act(id,face.step_at(r,p) if id in ADJUST else 1)

func _scroll(step:int):
 if keys.visible or entries.is_empty():return
 row=clampi(row+step,0,entries.size()-1)
 first=clampi(first+step,0,maxi(0,entries.size()-Face.COUNT))
 reveal_row();paper.queue_redraw()

func _pointer(e:InputEvent)->bool:
 var touch:=e is InputEventScreenTouch or e is InputEventScreenDrag
 if touch and e.index<0:return true
 var index:int=e.index if touch else -2
 if not e.position.is_finite():cancel_contact();return true
 var p:Vector2=paper.get_global_transform_with_canvas().affine_inverse()*e.position
 var motion:=e is InputEventMouseMotion or e is InputEventScreenDrag
 if e.device==InputEvent.DEVICE_ID_EMULATION:
  return not (input.visible and input.get_rect().has_point(p))
 if finger!=-1 and (finger!=index or device!=e.device):
  # Switching away from the virtual pointer can cancel its release upstream.
  # A second finger, however, must never inherit the first touch.
  if finger!=-2 or (not touch and not (e is InputEventMouseButton and e.pressed)):return true
  cancel_contact()
 if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:
  if e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:back()
  elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   cancel_contact();_scroll(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
  return true
 if finger==-1 and input.visible and input.get_rect().has_point(p):
  if keys.visible and not motion and e.pressed:_end_keys()
  return false
 var id:=_at(p)
 if motion:
  if finger==-1:
   if not touch:_hover(id)
   return true
  var travel:=p-origin
  if entries.size()>Face.COUNT and not keys.visible and absf(travel.y)>=Face.PITCH*.55 and contact not in ["back","up","down"]:
   scrolled=true;origin=p;_scroll(-1 if travel.y>0 else 1)
  elif travel.length_squared()>676. or contact!=id:scrolled=true
  return true
 if e.pressed:
  if finger==-2:cancel_contact()
  if finger!=-1 or id=="" or e.canceled:return true
  if id in ["clear","restore_tips","voice","silent"] or id.begins_with("ask/"):
   if (e.double_tap if touch else e.double_click):return true
  finger=index;device=e.device;origin=p;contact=id
  _hover(id);paper.queue_redraw()
 elif finger==index:
  var use:bool=not scrolled and not e.canceled and contact==id and origin.distance_squared_to(p)<=676.
  cancel_contact()
  if use:_use(id,p)
 return true

func handle(e:InputEvent)->bool:
 if not visible:return false
 if link.ship.speech.visible or link.ship.paused or link.ship.suspended_for_focus:return true
 if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:return _pointer(e)
 # MenuPad owns both sticks and converts the active layout to ui_* once.
 if e is InputEventJoypadMotion:return true
 if not (e is InputEventJoypadButton or e is InputEventKey or e is InputEventAction):return true
 if not e.is_pressed():return not (e is InputEventKey and input.has_focus())
 cancel_contact()
 var typing:bool=input.has_focus() and e is InputEventKey
 if e.is_action_pressed("ui_cancel") or (not typing and (e.is_action_pressed("cancel_ship") or e.is_action_pressed("pause_ship"))):
  back();return true
 if keys.visible:
  keys.handle(e);_translate_keys();return true
 if typing:
  if e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
   if not e.echo:act("save_name")
   return true
  if not (e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down") or e.keycode==KEY_TAB):return false
  input.release_focus();row=0;paper.queue_redraw();return true
 if input.has_focus():input.release_focus()
 if e.is_action_pressed("ui_up",true):go(-1)
 elif e.is_action_pressed("ui_down",true):go(1)
 elif e.is_action_pressed("ui_left"):go(-1,true)
 elif e.is_action_pressed("ui_right"):go(1,true)
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact") or e.is_action_pressed("field_interact"):
  if not entries.is_empty():act(entries[row].id)
 elif screen=="name" and e is InputEventKey and e.keycode==KEY_TAB:input.grab_focus()
 return true

func paint():
 if visible and not talk.active():face.paint(self)
