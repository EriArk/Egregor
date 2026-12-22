# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Hold a conversation in the actual cabin. No pause menu, modal OS dialog,
## inventory panel or commitment until the captain makes an explicit choice.
const Memory=preload("companion_memory.gd")
const L=Memory.L
const Face=preload("companion_card_face.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
var link
var paper:=Control.new()
var input:=LineEdit.new()
var keys:=preload("link_keys.gd").new()
var screen:=""
var prev:=""
var row:=0
var entries:Array=[]
var notice:=""
var repeat:=[false,false]
var buttons:Array[Label]=[]
var fitting_headset:=false
var spoken:=""
var accent:=""
var face:=Face.new()
var pad_used:=false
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
 input.position=Vector2(706,177);input.size=Vector2(473,63)
 input.max_length=18;input.context_menu_enabled=false
 input.add_theme_stylebox_override("normal",Deck.frame(Face.SLATE,Face.BEAD,18,8,15,2))
 input.add_theme_stylebox_override("focus",Deck.frame(Face.DARK,Face.MINT,18,8,15,2))
 input.add_theme_font_size_override("font_size",26)
 input.add_theme_color_override("font_color",Face.PAPER)
 input.text_changed.connect(func(_text):notice="";paper.queue_redraw())
 input.hide();keys.position=Vector2(661,323);keys.field=input;keys.hide()
 keys.finished.connect(_end_keys)
 for i in 2:
  var tab:=Label.new();tab.mouse_filter=Control.MOUSE_FILTER_IGNORE
  tab.size=Vector2(52,30);tab.position=Vector2(692+i*265,625)
  tab.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
  paper.add_child(tab);buttons.append(tab)
 resized.connect(fit);fit()

func fit():
 var k:=minf(size.x/1280.,size.y/720.)
 paper.scale=Vector2.ONE*maxf(.001,k)
 paper.position=(size-paper.size*k)*.5

func t(key:String)->String:return Memory.t(key)

func open_card():
 repeat=[false,false]
 prev=""
 fit()
 L.apply_font(self);face.choose_font()
 input.add_theme_font_override("font",face.font)
 show()
 page("preferences" if link.memory.option_for("presence")==3 else ("main" if link.memory.option_for("met") else "hello"))
 link.speak(notice)

func finish():
 input.release_focus();input.hide();keys.hide();hide()
 fitting_headset=false
 screen="";notice="";prev="";entries.clear();accent="";spoken=""
 answers.clear();asked=""

func page(id:String):
 if id!="sound":fitting_headset=false
 prev=screen
 screen=id;row=0;notice=""
 asked="";answers.clear()
 if id=="ask":
  notice="What’s on your mind?"
  answers=Questions.list(link.facts)
  refresh_in=.38
 input.hide();input.release_focus();keys.hide()
 if id in ["hello","main"]:
  notice=link.facts.personal(link.facts.WALK) if link.ship.outside else link.facts.introduction()
  if link.memory.headset():notice="Hello, Captain. Can you hear me?"
 if id=="notes":notice="Choose what I can mention. I’ll wait for a quiet moment."
 if id=="forget":notice="Forget our trips? Your journal, promises and progress will stay."
 if id=="find":notice="Which station shall I show you?"
 if id=="preferences":
  notice="These settings follow you between ships."
  if link.memory.option_for("presence")!=3:link.voice.probe()
 if id=="name":
  input.text=link.memory.option_for("nickname")
  input.placeholder_text=t("Little fox")
  input.show();input.grab_focus();input.select_all()
  notice="Pick a name, or leave it blank to use Little fox."
  if link.ship.prompts.gamepad:keyboard()
 if id=="sound":choose_voice()
 rebuild()

func keyboard():
 keys.show_keys()
 _translate_keys()

func _translate_keys():
 for i in 4:
  keys.get_child(i+34).text=t(["Shift","Space","Erase","Done"][i])

func _end_keys():
 keys.hide();row=0;paper.queue_redraw()

func message(value:String):
 notice=value;rebuild()
 link.speak(value)

func option(id:String,key:String,icon:String,extra:="",literal:=false):
 entries.append({"id":id,"title":key if literal else t(key),"icon":icon,"value":extra})

func rebuild():
 if not visible:return
 var mem=link.memory
 var prior:String=entries[row].id if row>0 and row<entries.size() else ""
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
    if notice in ["","Text only on this device.","Recorded lines. Other replies appear as text.","Synthetic voice on this device. Screen language stays the same."]:
     notice="Recorded lines. Other replies appear as text." if bundled else "Synthetic voice on this device. Screen language stays the same."
   elif notice=="":notice="Text only on this device."
   if mem.option_for("voice")!="":option("silent","Turn speech off","listen_off")
 for i in entries.size():
  if entries[i].id==prior:row=i;break
 row=clampi(row,0,entries.size()-1);pad_used=link.ship.prompts.gamepad
 for i in 2:
  link.ship.prompts.badge(buttons[i],"ui_cancel" if i else "ui_accept")
  buttons[i].position=Vector2(691+i*264,628)
 paper.queue_redraw()

func question(key:String):
 # Recheck at button-down, especially after another crew member handled it.
 var live:=Questions.list(link.facts)
 if not live.has(key) or not answers.has(key) or live[key]!=answers[key]:
  answers=live;asked="";notice="Let’s check again.";rebuild();return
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
 link.speak(fact.line,true,fact.args)
 link.cue=1.44
 if link.motor and not link.motor.muted:link.motor.play_cue("chirp")
 rebuild()

func tick(_dt:float):
 if screen=="ask":
  refresh_in-=_dt
  if refresh_in<=.0:
   refresh_in=.38
   var fresh:=Questions.list(link.facts)
   if fresh!=answers:
    if asked!="" and fresh.get(asked)!=answers.get(asked):
     asked="";notice="Let’s check again.";link.voice.hush()
    answers=fresh;rebuild()
 if pad_used!=link.ship.prompts.gamepad:rebuild()
 if screen=="find":
  var latest:Array=link.facts.hints_for_player()
  if latest.size()!=entries.size() or entries[0].id!="find/"+str(latest[0]):rebuild()

func choose_voice():
 if link.voice.languages().is_empty():return
 spoken=link.memory.option_for("spoken")
 if spoken not in link.voice.languages():spoken=L.current()
 if spoken not in link.voice.languages():spoken=link.voice.languages()[0]
 accent=link.memory.option_for("voice")

func back():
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
   notice="I’ll check after the next landing." if mode==1 else "Saved"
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
 if id=="back":back();return
 if id.begins_with("ask/"):question(id.get_slice("/",1));return
 if id=="keep":back();return
 if id=="clear":
  if link.memory.forget_trips():
   link.quiet();link.facts.reset();page("notes");notice="Shared trips forgotten."
  else:notice="Could not save. Try again."
  rebuild();return
 if id=="restore_tips":
  if store({"frequency":2,"radio_note":0,"fuel_note":0}):
   link.facts.reset();notice="Hints restored."
  rebuild();return
 if id in ["name","preferences","sound","find","ask","notes","forget"]:page(id);return
 if id in ["presence","frequency","character","radio_note","fuel_note","effects","pulse","light","spoken","accent"]:change(id,step);return
 if id=="save_name":
  if store({"nickname":Memory.nickname(input.text)}):back();notice="Saved";rebuild()
  return
 if id=="keys":keyboard();return
 if id=="preview":
  var sentence:String=link.facts.text("Hello, Captain. Can you hear me?",spoken)
  notice="Hello, Captain. Can you hear me?" if link.voice.preview(spoken,accent,sentence) else "Voice unavailable. Text is still on."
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
 if entries.is_empty():return
 if horizontal:
  if entries[row].id in ["presence","frequency","character","radio_note","fuel_note","effects","pulse","light","spoken","accent"]:
   change(entries[row].id,d);return
 row=posmod(row+d,entries.size())
 if screen=="find":notice="Which station shall I show you?"
 paper.queue_redraw()

func press_at(p:Vector2,hover:bool):
 if Face.RETURN.has_point(p):
  if not hover:back()
  return
 for k in entries.size():
  var r:=face.button(self,k)
  if not r.has_point(p):continue
  row=k;paper.queue_redraw()
  if not hover:act(entries[k].id,-1 if p.x<r.position.x+r.size.x*.521 else 1)
  return

func handle(e:InputEvent)->bool:
 if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
  var x:=int(e.axis)
  if absf(e.axis_value)<.34:repeat[x]=false
  if not repeat[x] and absf(e.axis_value)>.632:
   repeat[x]=true
   if keys.visible:
    var direction:=InputEventAction.new()
    direction.action=("ui_left" if e.axis_value<0 else "ui_right") if x==0 else ("ui_up" if e.axis_value<0 else "ui_down")
    direction.pressed=true;keys.handle(direction);_translate_keys()
   else:go(signi(roundi(e.axis_value)),x==0)
  return true
 if keys.visible and (e is InputEventJoypadButton or e is InputEventKey or e is InputEventAction):
  keys.handle(e);_translate_keys();return true
 if (e is InputEventMouse or e is InputEventScreenTouch):
  var p:Vector2=paper.get_global_transform_with_canvas().affine_inverse()*e.position
  if keys.visible and keys.get_rect().has_point(p):return false
  if input.visible and input.get_rect().has_point(p):return false
  if e is InputEventMouseMotion:press_at(p,true)
  elif e is InputEventMouseButton and e.pressed:
   if e.button_index==MOUSE_BUTTON_LEFT:press_at(p,false)
   elif e.button_index==MOUSE_BUTTON_RIGHT:back()
   elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:go(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
  elif e is InputEventScreenTouch and e.pressed:press_at(p,false)
  return true
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship") or e.is_action_pressed("pause_ship"):
  back();return true
 if screen=="name" and e is InputEventKey:
  if e.pressed and not e.echo and e.keycode in [KEY_ENTER,KEY_KP_ENTER]:act("save_name");return true
  return false
 if e.is_action_pressed("ui_up"):go(-1)
 elif e.is_action_pressed("ui_down"):go(1)
 elif e.is_action_pressed("ui_left"):go(-1,true)
 elif e.is_action_pressed("ui_right"):go(1,true)
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):
  if not entries.is_empty():act(entries[row].id)
 return true

func paint():
 if visible:face.paint(self)
