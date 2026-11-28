# SPDX-License-Identifier: GPL-3.0-or-later
# Tamagoyaki mechanics and art adapted from Mise (see assets/mise).
extends Control
signal dismissed

enum Step { MENU, CRACK, SALT, STIR, POUR, FRY, CUT, PLATE, RESULT }
const TITLES = ["Rolled omelette", "Crack the eggs", "Season the eggs", "Whisk with chopsticks",
 "Pour into the pan", "Roll on the heat", "Slice the roll", "Arrange the plate", "Tamagoyaki"]
const TECHNIQUES = ["Crack eggs", "Season", "Whisk", "Pour", "Roll and turn", "Slice", "Plate"]
const TARGETS = [Vector2(-64,-18), Vector2(6,4), Vector2(84,34)]
const GARNISH = ["Shiso leaf", "Omelette slices", "Grated daikon"]
const PAPER = Color("#f8edd8")
const INK = Color("#253e3c")
const GREEN = Color("#7eb898")
const AMBER = Color("#e8ae5e")
const CENTER = Vector2(313,266)
const ATLAS = preload("res://assets/mise/utensils.png")
const AUDIO = {
 "crack":preload("res://assets/mise/crack.ogg"), "drip":preload("res://assets/mise/drip.ogg"),
 "shake":preload("res://assets/mise/shake.ogg"), "stir":preload("res://assets/mise/loop-stir-chopsticks.ogg"),
 "pour":preload("res://assets/mise/loop-pour.ogg"), "fry":preload("res://assets/mise/loop-sizzle.ogg"),
 "flip":preload("res://assets/mise/flip.ogg"), "cut":preload("res://assets/mise/chop-tamago.ogg"),
 "plate":preload("res://assets/mise/plate.ogg")}
var workshop
var glyph:Callable
var step:=Step.MENU
var score:Array[float]=[]
var parts:Array[float]=[]
var marks:Array[float]=[]
var placed:Array[Vector2]=[]
var stage_time:=0.0
var level:=0.0
var tilt:=0.0
var heat:=1
var opened:=false
var held:=false
var stirring:=false
var last_angle:=0.0
var good_turn:=0.0
var moving_time:=0.0
var cursor:=Vector2.ZERO
var leaving:=false
var practice:=false
var served:=false
var cook_player:=""
var submitting:=""
var fx:=AudioStreamPlayer.new()
var bed:=AudioStreamPlayer.new()

func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 process_mode=Node.PROCESS_MODE_PAUSABLE
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 for voice in [fx,bed]:
  add_child(voice);voice.volume_db=-5
 for key in ["stir","pour","fry"]:AUDIO[key].loop=true
 hide();set_process(false)

func open() -> void:
 step=Step.MENU;leaving=false;served=false;submitting="";cook_player="";score.clear()
 workshop.notice="";workshop.retry_on_open=true;workshop.refresh_workshop()
 show();set_process(true);queue_redraw()

func close() -> void:
 hide();set_process(false);held=false;bed.stop();fx.stop();dismissed.emit()

func _notification(what:int) -> void:
 if what==NOTIFICATION_PAUSED:held=false;stirring=false

func _confirmed(player:String,operation:String) -> void:
 if visible and step==Step.RESULT and cook_player==player and submitting==operation:
  served=true;submitting="";queue_redraw()

func connected() -> bool:
 return workshop.supported and workshop.inventory.has("galley")

func stocked() -> bool:
 return workshop.units("ingredient","egg")>=3 and workshop.units("ingredient","salt")>=1

func claimable() -> bool:
 return workshop.inventory.get("galley",{}).get("can_claim",false)

func sound(key:String) -> void:
 fx.stream=AUDIO[key];fx.play()

func ambience(key:String) -> void:
 if key.is_empty():
  bed.stop()
 elif not bed.playing or bed.stream!=AUDIO[key]:
  bed.stream=AUDIO[key];bed.play()

func begin_stage(next:int) -> void:
 step=next;level=0;tilt=0;stage_time=0;opened=false;held=false;stirring=false
 good_turn=0;moving_time=0;heat=1;parts.clear();marks.clear();cursor=Vector2.ZERO
 if next==Step.PLATE:placed.clear();cursor=Vector2(-105,62)
 ambience("fry" if next==Step.FRY else "")

func finish_stage(value:float) -> void:
 score.append(clampf(value,0.0,1.0));begin_stage(step+1)

func average(values:Array[float]) -> float:
 return float(values.reduce(func(a,b):return a+b,0.0))/maxi(1,values.size())

func band(value:float,low:float,high:float) -> float:
 var center:=(low+high)*0.5
 if value>=low and value<=high:return 1.0-0.2*absf(value-center)/(high-center)
 return maxf(0.2,0.8-absf(value-clampf(value,low,high))*(3.0 if step==Step.POUR else 2.5))

func crack_meter() -> float:
 return (sin(stage_time*2.6)+1)*0.5

func _process(delta:float) -> void:
 if step in [Step.MENU,Step.RESULT] or leaving:return
 var stick:=Input.get_vector("walk_left","walk_right","walk_forward","walk_back",0.18)
 if stick.is_zero_approx():stick=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
 tick(delta,stick);queue_redraw()

func tick(delta:float,stick:Vector2) -> void:
 if leaving:return
 stage_time+=delta
 match step:
  Step.STIR:
   if stick.length()<0.45:
    stirring=false;ambience("");return
   var angle:=stick.angle()
   if stirring:
    var turn:=absf(angle_difference(last_angle,angle))
    if turn<1.2:
     level+=turn
     if turn/delta>0.5:moving_time+=delta
     if turn/delta>=2.5 and turn/delta<=14:good_turn+=delta
     ambience("stir" if turn>0.002 else "")
   last_angle=angle;stirring=true
   if level>=TAU*5:finish_stage(0.55+0.45*good_turn/maxf(moving_time,0.001))
  Step.POUR:
   tilt=move_toward(tilt,1.0 if held else 0.0,delta*(3 if held else 5))
   if tilt>0.15:level=minf(1,level+0.24*tilt*delta)
   ambience("pour" if tilt>0.15 else "")
   if level>=1 or (not held and tilt==0 and level>=0.5):finish_stage(band(level,0.5,0.72))
  Step.FRY:
   level+=delta*0.2125*[0.55,1.0,1.6][heat]
   if level>=1.2:turn_roll()
  Step.CUT:
   cursor.x=clampf(cursor.x+stick.x*130*delta,-130,130)
  Step.PLATE:
   cursor=(cursor+stick*150*delta).clamp(Vector2(-163,-94),Vector2(163,94))

func turn_roll() -> void:
 var distance:=absf(level-0.75)
 parts.append(maxf(0.1,1-distance*(0.8 if level>=0.62 and level<=0.88 else 2.6)))
 sound("flip");level=0
 if parts.size()==2:finish_stage(average(parts))

func control(e:InputEvent) -> void:
 queue_redraw()
 if e.is_action_pressed("cancel_ship"):
  if leaving or step in [Step.MENU,Step.RESULT]:close()
  else:leaving=true;held=false;ambience("")
  return
 if leaving:
  if e.is_action_pressed("interact"):
   leaving=false
   if step==Step.FRY:ambience("fry")
  return
 if step==Step.FRY:
  if e.is_action_pressed("ui_left"):heat=maxi(0,heat-1)
  if e.is_action_pressed("ui_right"):heat=mini(2,heat+1)
 if step==Step.SALT and e.is_action_pressed("pick_item"):finish_stage(band(level,0.55,0.80));return
 if step==Step.POUR and e.is_action_released("interact") and held:
  held=false;return
 if not e.is_action_pressed("interact"):return
 match step:
  Step.MENU:
   if workshop.busy:return
   if connected() and not stocked() and claimable():
    workshop.commit("collect",{"player_id":workshop.inventory.player_id,"galley":"provisions"},"galley_provisions");return
   workshop.notice=""
   practice=not connected() or not stocked()
   cook_player=str(workshop.inventory.get("player_id",""));score.clear();begin_stage(Step.CRACK)
  Step.CRACK:
   if not opened:
    var force:=crack_meter()
    parts.append(0.75 if force<0.42 else (0.55 if force>0.68 else 1-absf(force-0.55)*0.6))
    opened=true;sound("crack")
   else:
    sound("drip");opened=false
    if parts.size()==3:finish_stage(average(parts))
  Step.SALT:
   sound("shake");level+=randf_range(0.07,0.10)
   if level>=1:finish_stage(band(level,0.55,0.80))
  Step.POUR:held=true;ambience("pour")
  Step.FRY:turn_roll()
  Step.CUT:
   var cut:float=clampf(cursor.x/260+0.5,0.03,0.97)
   for m in marks:
    if absf(m-cut)<0.035:return
   marks.append(cut);sound("cut")
   if marks.size()==4:
    marks.sort()
    var prev:=0.0
    var error:=0.0
    for edge in marks+[1.0]:
     error+=absf(float(edge)-prev-0.2)/0.2;prev=edge
    finish_stage(maxf(0.25,1-error*0.3))
  Step.PLATE:
   var distance:float=cursor.distance_to(TARGETS[placed.size()])
   if distance>190:return
   placed.append(cursor);parts.append(1-0.55*minf(1,distance/140));sound("plate")
   if placed.size()==3:finish_stage(average(parts))
   else:cursor=Vector2(-105,62)
  Step.RESULT:
   if served or practice:close();return
   if workshop.busy:return
   if not connected():workshop.retry_on_open=true;workshop.refresh_workshop();return
   if cook_player!=workshop.inventory.player_id or not stocked():return
   workshop.commit("collect",{"player_id":cook_player,"galley":"tamagoyaki"},"galley_serve")
   var order:Dictionary=workshop.pending_order(cook_player)
   if order.get("feedback")=="galley_serve":submitting=order.args.operation_id

func label_at(pos:Vector2,words:String,px:int,color:Color=INK) -> void:
 draw_string(ThemeDB.fallback_font,pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func sprite(id:int,point:Vector2,zoom:=1.0) -> void:
 var extent:=Vector2(400,256)
 var source:=Rect2(Vector2(id%5*400,floori(id/5.0)*256),extent)
 draw_texture_rect_region(ATLAS,Rect2(point-extent*zoom*0.5,extent*zoom),source)

func hint(action:String) -> String:
 return str(glyph.call(action)) if glyph.is_valid() else action

func instruction() -> String:
 var use:=hint("interact")
 match step:
  Step.MENU:
   if workshop.busy:return "Checking pantry…"
   if not connected():return use+"   Practice offline"
   if stocked():return use+"   Start cooking"
   return use+("   Collect daily provisions" if claimable() else "   Practice · today's ration claimed")
  Step.CRACK:return use+("   Open the shell" if opened else "   Tap inside the green band")
  Step.SALT:return use+"   Shake salt     "+hint("pick_item")+"   Finish seasoning"
  Step.STIR:return "Rotate the left stick in steady circles"
  Step.POUR:return "Hold "+use+" to pour   ·   Release in the green band"
  Step.FRY:return "← →   Heat     "+use+("   Finish roll" if parts.size() else "   Turn roll")
  Step.CUT:return "← →   Guide knife     "+use+"   Cut into five even pieces"
  Step.PLATE:return "Left stick   Move     "+use+"   Place "+GARNISH[placed.size()]
  Step.RESULT:
   if served:return use+"   Done"
   if practice:return use+"   Finish practice"
   if workshop.busy:return "Checking inventory…"
   if not connected():return use+"   Reconnect to pantry"
   if not stocked():return "Ingredients unavailable"
   return use+"   Serve to inventory"
 return ""

func meter(value:float,low:float,high:float) -> void:
 draw_rect(Rect2(80,417,460,9),Color("#cdbfa9"))
 draw_rect(Rect2(80+460*low,417,460*(high-low),9),Color("#559578"))
 draw_circle(Vector2(80+460*clampf(value,0,1),421),8,INK,true,-1,true)

func _draw() -> void:
 draw_rect(Rect2(Vector2.ZERO,size),INK)
 var fit:=minf(size.x/960,size.y/540)
 draw_set_transform((size-Vector2(960,540)*fit)/2,0,Vector2.ONE*fit)
 draw_rect(Rect2(22,22,916,496),PAPER)
 draw_rect(Rect2(611,22,327,439),Color("#eadac1"))
 label_at(Vector2(48,60),"SHIP GALLEY",18)
 label_at(Vector2(48,106),TITLES[step],34)
 label_at(Vector2(642,68),"Tamagoyaki",26)
 label_at(Vector2(642,96),"3 eggs   ·   Sea salt",17)
 for i in range(1,8):
  var y:=112+i*32
  draw_circle(Vector2(652,y-6),6,GREEN if score.size()>=i else (INK if i==step else Color("#c9bca7")),true,-1,true)
  label_at(Vector2(671,y),TECHNIQUES[i-1],17)
  if score.size()>=i:label_at(Vector2(854,y),"%d%%"%roundi(score[i-1]*100),16)
 match step:
  Step.MENU,Step.RESULT:
   sprite(18,CENTER,1.32)
   if step==Step.RESULT:
    label_at(Vector2(64,416),"Technique   %d / 100"%roundi(average(score)*100),22)
   else:
    label_at(Vector2(64,416),"Pantry   %d eggs   ·   %d salt"%[workshop.units("ingredient","egg"),workshop.units("ingredient","salt")] if connected() else "Practice kitchen",20)
  Step.CRACK:
   sprite(0,CENTER+Vector2(0,48));sprite(2 if opened else 1,CENTER+Vector2(0,-53))
   label_at(Vector2(65,390),"Egg %d / 3"%mini(3,parts.size()+(0 if opened else 1)),20)
   for i in parts.size()-(1 if opened else 0):sprite(3,CENTER+Vector2(-34+i*30,47),0.44)
   meter(crack_meter(),0.42,0.68)
  Step.SALT:
   sprite(19,CENTER+Vector2(0,34));sprite(4,CENTER+Vector2(25,-65));meter(level,0.55,0.8)
  Step.STIR:
   sprite(19,CENTER+Vector2(0,32));sprite(5,CENTER+Vector2(cos(last_angle)*30,-24+sin(last_angle)*13))
   meter(level/(5*TAU),0,1)
  Step.POUR:
   sprite(6,CENTER+Vector2(0,42));sprite(7,CENTER+Vector2(-44,-58))
   if held:draw_line(CENTER+Vector2(-36,-30),CENTER+Vector2(-16,34),AMBER,5,true)
   meter(level,0.5,0.72)
  Step.FRY:
   sprite(6,CENTER,1.25);sprite(9,CENTER+Vector2(-24,2),0.52)
   label_at(Vector2(63,390),"Side %d / 2   ·   %s heat"%[parts.size()+1,["Low","Medium","High"][heat]],19)
   meter(level,0.62,0.88)
  Step.CUT:
   sprite(9,CENTER,1.26)
   for cut in marks:
    var x:=CENTER.x+(cut-0.5)*260
    draw_line(Vector2(x,246),Vector2(x-4,284),INK,2,true)
   sprite(8,CENTER+Vector2(cursor.x,-50),0.86)
   draw_line(CENTER+Vector2(cursor.x,-19),CENTER+Vector2(cursor.x,30),AMBER,2)
   label_at(Vector2(64,412),"%d / 4 cuts"%marks.size(),20)
  Step.PLATE:
   sprite(14,CENTER,1.18)
   for i in placed.size():sprite(15+i,CENTER+placed[i],0.8)
   draw_arc(CENTER+TARGETS[placed.size()],20,0,TAU,36,GREEN,3,true)
   sprite(15+placed.size(),CENTER+cursor,0.8)
 if served:label_at(Vector2(640,382),"Added to inventory",20)
 elif step not in [Step.MENU,Step.RESULT] and practice:label_at(Vector2(640,382),"Practice",18)
 elif step in [Step.MENU,Step.RESULT] and not workshop.notice.is_empty():
  draw_multiline_string(ThemeDB.fallback_font,Vector2(640,375),workshop.notice,HORIZONTAL_ALIGNMENT_LEFT,273,16,-1,INK)
 draw_rect(Rect2(22,461,916,57),Color("#324c46"))
 label_at(Vector2(43,498),instruction(),21,PAPER)
 label_at(Vector2(815,498),hint("cancel_ship")+"   Back",17,PAPER)
 if leaving:
  draw_rect(Rect2(22,22,916,496),Color(0.09,0.14,0.13,0.86))
  label_at(Vector2(270,253),"Leave this dish unfinished?",30,PAPER)
  label_at(Vector2(270,298),hint("interact")+"   Keep cooking       "+hint("cancel_ship")+"   Leave",21,PAPER)
