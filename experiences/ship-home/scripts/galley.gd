# SPDX-License-Identifier: GPL-3.0-or-later
# Cooking mechanics and art adapted from Mise (see assets/mise).
extends "instrument_panel.gd"
const Traits = preload("res://scripts/pilot_traits/effects.gd")
const Tasting=preload("pilot_traits/tasting.gd")
const Counter=preload("galley_counter.gd")
var counter:Counter
const Table=preload("galley_table.gd")
var table:=Table.new()
var tech:=preload("mise_techniques.gd").new()
const Activity=preload("res://scripts/activity_controls.gd")
const Deck=preload("res://scripts/world_paper.gd")
const UI=preload("activity_paper.gd")
var press:=UI.Press.new()
signal dismissed

enum Step { MENU, CRACK, SALT, STIR, POUR, FRY, CUT, PLATE, RESULT, BOIL }
const BOOK=preload("res://assets/mise/cookbook.json")
const DISHES=preload("res://assets/mise/recipes.png")
const ACTIONS={"crack":Step.CRACK,"season":Step.SALT,"stir":Step.STIR,"pour":Step.POUR,"fry":Step.FRY,
 "chop":Step.CUT,"plate":Step.PLATE,"boil":Step.BOIL}
const FRY_RATE={"tamago":0.17,"pancake":0.15,"onion":0.17,"steak":0.13,"garlic":0.2}
const MINUTES={"soup":6.0,"egg":7.0,"noodles":5.5}
var ship
var selected:=0
var index:=0
var rations:=false
var field_only:=false
const Life=preload("district_life.gd")
const Kitchen=preload("shore_income/kitchen.gd")
const KEEP_PLATE:=Rect2(23,469,292,51)
const SERVE_PLATE:=Rect2(326,469,457,51)
const HAND_OVER:=1000
var local_dishes:=[]
var life:
 get:return ship.flight.avionics.world.life
var local:bool:
 get:return selected>=BOOK.data.recipes.size()
var special:Array:
 get:return Life.MEALS[selected-BOOK.data.recipes.size()]
func takeaway(k:int)->bool:
 return k>=BOOK.data.recipes.size()+Life.MENU.size()
var recipe:Dictionary:
 get:
  if takeaway(selected):return {"id":special[0],"name":Life.meal_name(special),"steps":[]}
  return local_dishes[selected-BOOK.data.recipes.size()] if local else BOOK.data.recipes[selected]


func prepare_local():
 for row in Life.MENU:
  var base=BOOK.data.recipes.filter(func(r):return r.id==row[2])[0].duplicate(true)
  base.name=row[1]
  if row[0]=="fillet":
   base.steps[0].label="Season the fillet";base.steps[2].label="Slice the fish"
  local_dishes.append(base)

func use_local(eat:bool)->bool:
 if not local or not ship.store.writable:return false
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"galley")
 if not eat:return Kitchen.pack(self,deed)
 if not can_eat():return false
 var previous=life.snapshot()
 var suit=ship.walker.suit_state()
 life.meals[special[0]]-=1
 for pool in special[3]:ship.walker.vitals.restore(pool,special[3][pool])
 if not deed.save():
  life.restore(previous)
  ship.store.suit=suit
  for pool in special[3]:ship.walker.vitals.set(pool,suit[pool])
  ship.walker.vitals.changed.emit()
  workshop.notice="Could not save · try again"
  return false
 workshop.notice="Portion eaten";sync_inventory()
 return true

func field_action()->String:
 Kitchen.read(self)
 if field_terms.is_empty():return UI.t("Ship save unavailable")
 if shelf_full():
  if not field_terms.fee:return UI.t("Food storage full")
  return Kitchen.Words.t("Orders only · %s · %d cr")%[Kitchen.Words.buyer(ship.flight.avionics.world,field_terms),field_terms.fee]
 return UI.t("Start cooking")+"   ·   "+Kitchen.Words.request(ship.flight.avionics.world,field_terms)

func shelf_full()->bool:
 return life.meals.get(special[0],0)>=Life.CAP

func has_order()->bool:
 return step==Step.RESULT and local and not served and not practice and Kitchen.booked(self)

func hand_over()->void:
 if not has_order():return
 var deed=preload("pilot_deeds/deeds.gd").watch(ship,"galley")
 Kitchen.serve(self,deed)
 reset_pointer();queue_redraw()

# Use the same two actions for pointer, touch and pad. The original
# primary choice stays personal even if an order becomes unavailable.
func field_footer()->void:
 table.button(KEEP_PLATE,not shelf_full() and not SERVE_PLATE.has_point(table.hover) and not Table.BACK.has_point(table.hover))
 table.button(SERVE_PLATE)
 var keep:=UI.t("Food storage full") if shelf_full() else table.shortcut("interact")+Kitchen.Words.t("For yourself")
 var serve:=table.shortcut("pick_item")+Kitchen.Words.t("Hand over · +%d cr")%field_terms.fee
 hint_line(KEEP_PLATE.position+Vector2(14,32),keep,19,KEEP_PLATE.size.x-28)
 hint_line(SERVE_PLATE.position+Vector2(14,32),serve,19,SERVE_PLATE.size.x-28)
 table.button(Table.BACK)
 hint_line(Table.BACK.position+Vector2(10,32),table.shortcut("cancel_ship")+UI.t("Back","devices"),17,Table.BACK.size.x-20)

var action:Dictionary:
 get:return recipe.steps[index]
var portion:Dictionary:
 get:
  if local:return {"effects":special[3]} if life.meals.get(special[0],0)>0 else {}
  return workshop.inventory.get("galley",{}).get("portions",{}).get(recipe.id,{})
const PAPER = Deck.CREAM
const INK = Deck.INK
const GREEN = Deck.SELECTED
const AMBER = Deck.SUN
const CENTER = Vector2(313,266)
const ATLAS = preload("res://assets/mise/utensils.png")
const AUDIO = {
 "boil":preload("res://assets/mise/loop-boil.ogg"), "steam":preload("res://assets/mise/steam.ogg"),
 "chop-cucumber":preload("res://assets/mise/chop-cucumber.ogg"),
 "chop-scallion":preload("res://assets/mise/chop-scallion.ogg"),
 "chop-garlic":preload("res://assets/mise/chop-garlic.ogg"),
 "chop-onion":preload("res://assets/mise/chop-onion.ogg"),
 "chop-tomato":preload("res://assets/mise/chop-tomato.ogg"),
 "chop-lettuce":preload("res://assets/mise/chop-lettuce.ogg"),
 "chop-steak":preload("res://assets/mise/chop-steak.ogg"),
 "chop-tofu":preload("res://assets/mise/chop-tofu.ogg"),
 "loop-stir-whisk":preload("res://assets/mise/loop-stir-whisk.ogg"),
 "loop-stir-spatula":preload("res://assets/mise/loop-stir-spatula.ogg"),
 "loop-stir-tongs":preload("res://assets/mise/loop-stir-tongs.ogg"),
 "loop-stir-ladle":preload("res://assets/mise/loop-stir-ladle.ogg"),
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
var field_fee:=0
var field_terms:Dictionary={}
var field_world:WeakRef
var field_saving:=false
var cook_player:=""
var submitting:=""
var fx:=AudioStreamPlayer.new()
var bed:=AudioStreamPlayer.new()

var drag:=Vector2.ZERO
var turn_rate:=0.0
var mouse_stir:=false

func _ready() -> void:
 table.g=self;tech.g=self
 prepare_local()
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 process_mode=Node.PROCESS_MODE_PAUSABLE
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 for voice in [fx,bed]:
  voice.bus=&"Effects";add_child(voice);voice.volume_db=-5
 for key in AUDIO:
  if key in ["stir","pour","fry","boil"] or key.begins_with("loop-"):AUDIO[key].loop=true
 hide();set_process(false)

func open(field:=false) -> void:
 reset_pointer()
 Kitchen.clear(self)
 field_only=field;rations=field;selected=0;index=0;practice=false
 step=Step.MENU;leaving=false;served=false;field_fee=0;submitting="";cook_player="";score.clear()
 workshop.notice="";workshop.retry_on_open=true;workshop.refresh_workshop()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 show();set_process(true);sync_inventory()

func sync_inventory() -> void:
 if step in [Step.MENU,Step.RESULT]:press.reset()
 if not rations and takeaway(selected):
  selected=0;index=0
 if visible and step==Step.MENU and rations and portion.is_empty():
  var first:int=BOOK.data.recipes.find_custom(func(r):return workshop.inventory.get("galley",{}).get("portions",{}).has(r.id))
  if first>=0:selected=first
  else:
   for i in Life.MEALS.size():
    if life.meals.get(Life.MEALS[i][0],0)>0:selected=BOOK.data.recipes.size()+i;break
 queue_redraw()

func close() -> void:
 Kitchen.clear(self)
 reset_pointer()
 if counter:counter.finish();counter=null
 hide();set_process(false);held=false;bed.stop();fx.stop();dismissed.emit()

func _notification(what:int) -> void:
 if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
  reset_pointer()
  held=false;stirring=false;mouse_stir=false;drag=Vector2.ZERO;turn_rate=0.

func _confirmed(player:String,operation:String) -> void:
 if visible and step==Step.RESULT and cook_player==player and submitting==operation:
  served=true;submitting="";queue_redraw()

func connected() -> bool:
 return workshop.supported and workshop.inventory.has("galley")

func stocked() -> bool:
 if local:return not takeaway(selected) and life.pantry.get(special[0],0)>0
 var needs:=ingredients()
 if needs.is_empty():return false
 for sku in needs:
  if workshop.units("ingredient",sku)<needs[sku]:return false
 return true

func ingredients() -> Dictionary:
 return workshop.inventory.get("galley",{}).get("recipes",{"tamagoyaki":{"egg":3,"salt":1}}).get(recipe.id,{})

func can_eat() -> bool:
 if portion.is_empty() or not ship.store.writable or (not local and (not connected() or ship.profile.is_empty())):return false
 var v=ship.walker.vitals
 for pool in portion.effects:
  if pool in ["health","energy","shield","mana"] and v.get(pool)<v.get("max_"+pool):return true
 return false

func eat_portion()->bool:
 if not can_eat():return false
 if local:return use_local(true)
 if workshop.busy or not workshop.inventory.has("revision") or ship.sample_player()=="" or not workshop.pending_order(ship.sample_player()).is_empty():return false
 workshop.commit("collect",{"player_id":workshop.inventory.player_id,"eat":recipe.id,"item":portion.id},"eat")
 return workshop.busy

func garnish_target() -> Vector2:
 var item:Array=recipe.items[placed.size()]
 return Vector2(item[1],item[2])

func finish_boil() -> void:
 sound("steam")
 var reading:=Traits.correct(Traits.current(ship),"craft","aroma_threshold",level,0.89)
 finish_stage(1-absf(reading-0.89)*0.9 if reading>=0.78 and reading<=1 else maxf(0.15,1-absf(reading-clampf(reading,0.78,1))*2.2))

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
 reset_pointer()
 mouse_stir=false;drag=Vector2.ZERO;turn_rate=0.
 tech.flip=0.
 step=next;level=0;tilt=0;stage_time=0;opened=false;held=false;stirring=false
 good_turn=0;moving_time=0;heat=1;parts.clear();marks.clear();cursor=Vector2.ZERO
 if next==Step.BOIL:opened=action.item=="soup"
 if next==Step.PLATE:placed.clear();cursor=Vector2(-105,62)
 if not counter:
  counter=Counter.new()
  counter.start(self)
 counter.stage()
 queue_redraw()
 ambience("fry" if next==Step.FRY else ("boil" if next==Step.BOIL else ""))

func finish_stage(value:float) -> void:
 score.append(clampf(value,0.0,1.0))
 if index+1==recipe.steps.size():
  begin_stage(Step.RESULT)
  return
 index+=1;begin_stage(ACTIONS[action.type])

func average(values:Array[float]) -> float:
 return float(values.reduce(func(a,b):return a+b,0.0))/maxi(1,values.size())

func band(value:float,low:float,high:float) -> float:
 var center:=(low+high)*0.5
 if step==Step.POUR or step==Step.SALT:
  value=Traits.correct(Traits.current(ship),"craft","dose_error",value,center)
 if value>=low and value<=high:return 1.0-0.2*absf(value-center)/(high-center)
 return maxf(0.2,0.8-absf(value-clampf(value,low,high))*(3.0 if step==Step.POUR else 2.5))

func crack_meter() -> float:
 return (sin(stage_time*2.6)+1)*0.5

func _process(delta:float) -> void:
 if step in [Step.MENU,Step.RESULT] or leaving:return
 var stick:Vector2=ship.walker.sticks.move_stick()
 # The shared movement vector already includes WASD. Keep digital input
 # separate here so it can drive a smooth turn instead of a fixed angle.
 var digital:=Input.get_vector("walk_key_left","walk_key_right","walk_key_forward","walk_key_back")
 if digital.is_zero_approx():digital=Activity.wasd()
 if stick.is_zero_approx() and digital.is_zero_approx():digital=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
 if not digital.is_zero_approx():stick=digital
 if step==Step.STIR:
  if mouse_stir:stick=drag
  elif not digital.is_zero_approx():
   var side:=digital.x if absf(digital.x)>.1 else -digital.y
   turn_rate=move_toward(turn_rate,signf(side)*5.8,delta*12.)
   stick=Vector2.from_angle(last_angle+turn_rate*delta)
  else:turn_rate=0.
 tick(delta,stick)
 if counter:counter.update_food()
 queue_redraw()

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
     ambience(("stir" if action.tool=="chopsticks" else "loop-stir-"+action.tool) if turn>0.002 else "")
   last_angle=angle;stirring=true
   if level>=TAU*action.turns:finish_stage(0.55+0.45*good_turn/maxf(moving_time,0.001))
  Step.POUR:
   tilt=move_toward(tilt,1.0 if held else 0.0,delta*(3 if held else 5))
   if tilt>0.15:level=minf(1,level+(0.16 if action.liquid=="soy" else 0.24)*tilt*delta)
   ambience("pour" if tilt>0.15 else "")
   if level>=1 or (not held and tilt==0 and level>=action.target[0]):finish_stage(band(level,action.target[0],action.target[1]))
  Step.FRY:
   tech.flip=maxf(0.,tech.flip-delta)
   level+=delta*1.25*FRY_RATE[action.item]*[0.55,1.0,1.6][heat]
   if level>=1.2:turn_roll()
  Step.BOIL:
   if opened:level+=delta/MINUTES[action.item]
   if level>1.4:finish_boil()
  Step.CUT:
   cursor.x=clampf(cursor.x+stick.x*130*delta,-130,130)
  Step.PLATE:
   cursor=(cursor+stick*150*delta).clamp(Vector2(-163,-94),Vector2(163,94))

func turn_roll() -> void:
 if tech.flip>0.:return
 tech.flip=tech.FLIP;tech.previous=level
 var distance:=Traits.value(Traits.current(ship),"craft","aroma_threshold",absf(level-0.75))
 parts.append(maxf(0.1,1-distance*(0.8 if level>=0.62 and level<=0.88 else 2.6)))
 sound("flip");level=0
 if parts.size()==int(action.sides):finish_stage(average(parts))

# Use the drawing transform for mouse, touch and the viewport-local pad pointer.
func board_transform()->Transform2D:
 var fit:=maxf(.001,minf(size.x/960.,size.y/540.))
 return Transform2D(0.,Vector2.ONE*fit,0.,(size-Vector2(960,540)*fit)*.5)

func _board_point(at:Vector2) -> Vector2:
 return (get_global_transform_with_canvas()*board_transform()).affine_inverse()*at

func _point(at:Vector2) -> void:
 var offset:=at-CENTER
 if step==Step.CUT:cursor.x=clampf(offset.x,-130,130)
 elif step==Step.PLATE:cursor=offset.clamp(Vector2(-163,-94),Vector2(163,94))
 elif step==Step.STIR and mouse_stir:
  drag=offset.normalized() if offset.length()>12 else Vector2.ZERO

func reset_pointer():
 press.reset();table.hover=Vector2(-1,-1)

func back():
 reset_pointer()
 if leaving or step in [Step.MENU,Step.RESULT]:close()
 else:leaving=true;held=false;mouse_stir=false;stirring=false;ambience("")

func resume_dish():
 reset_pointer();leaving=false
 if step==Step.FRY:ambience("fry")
 if step==Step.BOIL:ambience("boil")

func choose_mode(packed:bool):
 if field_only or rations==packed:return
 reset_pointer()
 Kitchen.clear(self)
 rations=packed;workshop.notice="";sync_inventory()

func browse(move:int):
 var choices:=table.recipes()
 if choices.is_empty():return
 Kitchen.clear(self)
 selected=choices[posmod(choices.find(selected)+move,choices.size())]
 index=0;workshop.notice=""

func pointer(e:InputEvent):
 if not press.owns(e):return
 var at:=_board_point(e.position)
 var motion:=e is InputEventMouseMotion or e is InputEventScreenDrag
 table.hover=Vector2(-1,-1) if e is InputEventScreenTouch and not e.pressed else at
 # Cooking gestures start on press, and pouring stops even off the board.
 # They must never turn into a click on a button underneath the release.
 if press.active and press.target==Table.Hit.WORK:
  if motion:
   if Table.WORKTOP.has_point(at):_point(at)
  elif not e.pressed:
   press.reset();mouse_stir=false;drag=Vector2.ZERO
   if step==Step.POUR:held=false
  return
 var hit:=table.target(at)
 if hit==Table.Hit.PRIMARY and has_order():
  if SERVE_PLATE.has_point(at):hit=HAND_OVER
  elif not KEEP_PLATE.has_point(at):hit=Table.Hit.NONE
 if motion:
  if not press.active and hit==Table.Hit.WORK:_point(at)
  press.click(e,hit);return
 if e.pressed and not leaving and step not in [Step.MENU,Step.RESULT] and hit in [Table.Hit.WORK,Table.Hit.PRIMARY]:
  press.click(e,Table.Hit.WORK)
  if hit==Table.Hit.WORK and step==Step.FRY:
   for i in 3:
    if tech.heat_rect(i).has_point(at):heat=i;return
  if step==Step.STIR:mouse_stir=true;stirring=false
  if hit==Table.Hit.WORK or step==Step.STIR:_point(at)
  primary_action();return
 if not press.click(e,hit):return
 match hit:
  Table.Hit.BACK,Table.Hit.LEAVE:back()
  Table.Hit.KEEP:resume_dish()
  Table.Hit.COOKBOOK,Table.Hit.RATIONS:choose_mode(hit==Table.Hit.RATIONS)
  Table.Hit.PREV,Table.Hit.NEXT:browse(-1 if hit==Table.Hit.PREV else 1)
  Table.Hit.DISH,Table.Hit.PRIMARY:primary_action()
  HAND_OVER:hand_over()
  _:
   if hit>=Table.Hit.MEAL:
    Kitchen.clear(self)
    selected=hit-Table.Hit.MEAL;index=0;workshop.notice=""

func control(e:InputEvent) -> void:
 queue_redraw()
 if e is InputEventMouseMotion or e is InputEventScreenTouch or e is InputEventScreenDrag or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
  pointer(e);return
 if e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION:return
 if e.is_pressed() and press.target!=Table.Hit.WORK:reset_pointer()
 var primary:=Activity.primary(e)
 if leaving or step in [Step.MENU,Step.RESULT]:primary=primary or e.is_action_pressed("ui_accept")
 var secondary:=Activity.secondary(e)
 var move:=Activity.step(e)
 if e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"):back();return
 if leaving:
  if primary:resume_dish()
  return
 if step==Step.MENU:
  if move:browse(move);return
  if secondary or e.is_action_pressed("previous_item") or e.is_action_pressed("next_item"):
   choose_mode(not rations);return
 if step==Step.FRY:
  if e is InputEventKey and e.pressed and Activity.key(e) in [KEY_1,KEY_2,KEY_3]:
   heat=Activity.key(e)-KEY_1;return
  if move<0:heat=maxi(0,heat-1)
  if move>0:heat=mini(2,heat+1)
 if step==Step.RESULT and secondary and not e is InputEventMouseButton and has_order():
  hand_over();return
 if step==Step.SALT and secondary:finish_stage(band(level,action.target[0],action.target[1]));return
 if step==Step.POUR and Activity.primary(e,false) and held:
  held=false;return
 if primary:primary_action()

func primary_action():
 match step:
  Step.MENU:
   if local:
    if rations:eat_portion();return
    if not stocked():return
    if not Kitchen.review(self):queue_redraw();return
    if shelf_full() and not Kitchen.booked(self):return
    practice=false;cook_player=ship.profile;score.clear();index=0;workshop.notice=""
    begin_stage(ACTIONS[action.type]);return
   if workshop.busy:return
   if rations:
    if can_eat():eat_portion()
    elif not connected():workshop.retry_on_open=true;workshop.refresh_workshop()
    return
   if connected() and not stocked() and claimable() and not ingredients().is_empty():
    var grant:={"player_id":workshop.inventory.player_id,"galley":"provisions"}
    if recipe.id!="tamagoyaki":grant.menu=recipe.id
    workshop.commit("collect",grant,"galley_provisions");return
   workshop.notice=""
   practice=not connected() or not stocked()
   cook_player=str(workshop.inventory.get("player_id",""));score.clear();index=0;begin_stage(ACTIONS[action.type])
  Step.CRACK:
   if not opened:
    var force:=Traits.correct(Traits.current(ship),"craft","surface_threshold",crack_meter(),0.55)
    parts.append(0.75 if force<0.42 else (0.55 if force>0.68 else 1-absf(force-0.55)*0.6))
    opened=true;sound("crack")
   else:
    sound("drip");opened=false
    if parts.size()==int(action.count):finish_stage(average(parts))
  Step.SALT:
   sound("shake");level+=randf_range(0.07,0.10)
   if level>=1:finish_stage(band(level,action.target[0],action.target[1]))
  Step.POUR:held=true;ambience("pour")
  Step.BOIL:
   if opened:finish_boil()
   else:opened=true;sound("drip")
  Step.FRY:turn_roll()
  Step.CUT:
   var cut:float=clampf(cursor.x/260+0.5,0.03,0.97)
   for m in marks:
    if absf(m-cut)<0.035:return
   marks.append(cut);sound("cut" if action.ing=="tamago" else "chop-"+action.ing)
   if marks.size()==int(action.cuts):
    marks.sort()
    var prev:=0.0
    var error:=0.0
    var ideal:=1.0/(marks.size()+1)
    for edge in marks+[1.0]:
     error+=absf(float(edge)-prev-ideal)/ideal;prev=edge
    finish_stage(maxf(0.25,1-Traits.value(Traits.current(ship),"craft","cut_sway",error)*ideal*1.5))
  Step.PLATE:
   var distance:float=cursor.distance_to(garnish_target())
   if distance>190:return
   placed.append(cursor);parts.append(1-0.55*minf(1,distance/140));sound("plate")
   if placed.size()==recipe.items.size():finish_stage(average(parts))
   else:cursor=Vector2(-105,62)
  Step.RESULT:
   if served or practice:close();return
   if local:use_local(false);return
   if workshop.busy:return
   if not connected():workshop.retry_on_open=true;workshop.refresh_workshop();return
   if cook_player!=workshop.inventory.player_id or not stocked():return
   workshop.commit("collect",{"player_id":cook_player,"galley":recipe.id},"galley_serve")
   var order:Dictionary=workshop.pending_order(cook_player)
   if order.get("feedback")=="galley_serve":submitting=order.args.operation_id

# Mise still owns all burner geometry and gestures. Only adapt the two
# styles it passes to the local canvas; other instrument panels stay unchanged.
func box(r:Rect2,fill:Color,rim:Color,radius:=12,width:=1):
 if fill==S.SURFACE or fill==S.SELECTED:
  Deck.row(self,r,fill==S.SELECTED,false,false,radius)
 else:draw_style_box(Deck.frame(fill,rim,0,0,radius,width),r)

func text(at:Vector2,value:String,width:float,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 var caption:=UI.t(value,"goods" if value in ["Line-caught fish","Garden salad","Pasture pancakes","Wild steak","Fresh greens"] else "activities-paper")
 if step==Step.FRY and tint==S.INK and value.begins_with("Side "):
  caption=UI.t("Side %d / %d")%[parts.size()+1,int(action.sides)]
 if tint==S.INK or tint==S.MUTED:tint=INK
 elif tint==S.GOLD:tint=Deck.HEAD
 Deck.print_at(self,at,caption,width,px,tint,align)

func label_at(pos:Vector2,words:String,px:int,color:Color=INK) -> void:
 draw_string(Deck.face(),pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func sprite(id:int,point:Vector2,zoom:=1.0) -> void:
 var extent:=Vector2(400,256)
 var source:=Rect2(Vector2(id%5*400,floori(id/5.0)*256),extent)
 draw_texture_rect_region(ATLAS,Rect2(point-extent*zoom*0.5,extent*zoom),source)

# Match Mise's plate, garnish and line weight, with the fillet visible at every step.
func draw_fillet(point:Vector2,zoom:float,cooked:float):
 var fish:=PackedVector2Array()
 for i in 44:
  var angle:=TAU*i/44.
  var s:=sin(angle);var c:=cos(angle)
  fish.append(Vector2(c*123.,s*(43.-15.*c)-4.*c)*zoom+point)
 var ink:=Color("553834")
 var coral:=Color("e97c73").lerp(Color("e5a062"),cooked)
 draw_colored_polygon(fish,coral)
 for i in range(-4,5):
  var x:=i*24.;var y:=(40.-13.*x/123.)*sqrt(1.-x*x/(123.*123.))
  var centre:=point+Vector2(x,-x/31.)*zoom
  draw_polyline(PackedVector2Array([centre+Vector2(-4.,-y*.85)*zoom,centre+Vector2(7.,0.)*zoom,centre+Vector2(-4.,y*.85)*zoom]),Color("ffe3b7"),4.*zoom,true)
 fish.append(fish[0]);draw_polyline(fish,ink,5.*zoom,true)
 if cooked>.55:
  var lemon:=point+Vector2(69.,-24.)*zoom
  draw_circle(lemon,26.*zoom,ink)
  draw_circle(lemon,23.*zoom,Color("fff2bf"))
  for i in 6:
   var angle:=TAU*i/6.
   draw_arc(lemon,13.*zoom,angle+.12,angle+.92,9,Color("eeba44"),13.*zoom,true)

func tile(key:String,point:Vector2,zoom:=1.0) -> void:
 var id:int=BOOK.data.tiles[key]
 var extent:=Vector2(400,256)*zoom
 draw_texture_rect_region(DISHES,Rect2(point-extent/2,extent),Rect2((id%8)*256,floori(id/8.0)*164,256,164))

func hint(action:String) -> String:
 return str(glyph.call(action)) if glyph.is_valid() else action

func instruction() -> String:
 var pad:bool=ship.prompts.gamepad
 var use:=hint("interact") if pad else "LMB / "+hint("interact")
 if ship.prompts.touch and step in [Step.MENU,Step.RESULT]:use=""
 var horizontal:=UI.t(hint("activity_select"))
 match step:
  Step.MENU:
   if local:
    if not ship.store.writable:return UI.t("Ship save unavailable")
    if rations:return use+"   "+UI.t("Eat one portion") if can_eat() else UI.t("No portion aboard" if portion.is_empty() else "This meal won’t restore anything")
    if shelf_full() and not stocked():return UI.t("Food storage full")
    return use+"   "+field_action() if stocked() else UI.t(special[4])
   if workshop.busy:return UI.t("Checking pantry…")
   if rations:
    if not connected():return use+"   "+UI.t("Reconnect to inventory")
    if portion.is_empty():return UI.t("No portion in inventory")
    if not ship.store.writable:return UI.t("Ship save unavailable")
    if not can_eat():return UI.t("This meal won’t restore anything")
    return use+"   "+UI.t("Eat one portion")
   if not connected():return use+"   "+UI.t("Practice offline")
   if ingredients().is_empty():return use+"   "+UI.t("Practice this recipe")
   if stocked():return use+"   "+UI.t("Start cooking")
   return use+"   "+UI.t("Collect daily provisions" if claimable() else "Practice · today's ration claimed")
  Step.CRACK:return use+"   "+UI.t("Open the shell" if opened else "Tap inside the green band")
  Step.SALT:
   var shake:=UI.t("Shake %s")%UI.t(str(action.spice))
   return use+"   "+shake+"     "+(hint("pick_item") if pad else "RMB / "+hint("pick_item"))+"   "+UI.t("Finish seasoning")
  Step.STIR:return UI.t("Rotate the left stick in steady circles" if pad else "Drag in circles with LMB   ·   Or hold A or D")
  Step.POUR:return UI.t("Hold %s to pour   ·   Release in the green band")%use
  Step.FRY:return horizontal+"   "+UI.t("Heat")+"     "+use+"   "+UI.t("Take off heat" if parts.size()+1>=int(action.sides) else "Turn over")
  Step.BOIL:return use+"   "+UI.t("Finish cooking in the green band" if opened else "Drop into boiling water")
  Step.CUT:return ("← →" if pad else UI.t("Mouse / A D"))+"   "+UI.t("Guide knife")+"     "+use+"   "+UI.t("Cut into %d even pieces")%int(action.cuts+1)
  Step.PLATE:
   var garnish:="fish" if local and special[0]=="fillet" and placed.size()==1 else str(recipe.items[placed.size()][0]).replace("_"," ")
   return UI.t("Left stick   Move" if pad else "Mouse / WASD   Move")+"     "+use+"   "+UI.t("Place %s")%UI.t(garnish)
  Step.RESULT:
   if served:return use+"   "+UI.t("Done","wardrobe")
   if local:return use+"   "+UI.t("Pack field ration")
   if practice:return use+"   "+UI.t("Finish practice")
   if workshop.busy:return UI.t("Checking inventory…")
   if not connected():return use+"   "+UI.t("Reconnect to pantry")
   if not stocked():return UI.t("Ingredients unavailable")
   return use+"   "+UI.t("Serve to inventory")
 return ""

func hint_line(at:Vector2,words:String,px:int,width:=720.) -> void:
 if not ship.prompts.gamepad:
  Deck.print_at(self,at,words,width,px,INK);return
 # Measure controller badges separately from the localized words.
 var tokens:=words.split(" ",false)
 var keys:=[hint("interact"),hint("cancel_ship"),hint("pick_item")]
 var font:=Deck.face()
 while px>14:
  var span:=0.
  for token in tokens:span+=34. if token in keys else font.get_string_size(token+" ",0,-1,px).x
  if span<=width:break
  px-=1
 var pen:=at
 for token in tokens:
  if token in keys:
   Deck.Icons.pad_button(self,token,pen+Vector2(13,-px*.33),Deck.HEAD,Deck.CREAM);pen.x+=34
  else:
   label_at(pen,token,px)
   pen.x+=font.get_string_size(token+" ",0,-1,px).x

func meter(value:float,low:float,high:float) -> void:
 Deck.pill(self,Rect2(61,404,498,35),Deck.CREAM,Deck.LINE,2)
 Deck.pill(self,Rect2(80,416,460,11),Deck.LINE)
 Deck.pill(self,Rect2(80+460*low,416,460*(high-low),11),Deck.SEA)
 var point:=Vector2(80+460*clampf(value,0,1),421)
 draw_circle(point,10,INK,true,-1,true)
 draw_circle(point,6,Deck.SUN,true,-1,true)

func canvas_transform_reset():
 draw_set_transform_matrix(board_transform())

func technique():
 var report:=Tasting.inspect(self)
 var rows:=Tasting.lines(report)
 var note:bool=step==Step.RESULT and (served or practice or workshop.notice!="")
 # Table.steps owns the score, each 41 px step and any transaction notice.
 # Keep both quality conditions ahead of optional detail above the footer.
 var end:int=120+41*recipe.steps.size()
 var y:=end+(29 if note else 0)
 var count:=clampi(floori((Table.PRIMARY.position.y-y-18.)/26.),0,rows.size())
 var bottom:=y+26*count+9 if count else end+(49 if note else 4)
 Deck.card(self,Rect2(612,77,333,bottom-77),PAPER,21)
 Deck.card(self,Rect2(68,81,490,52),Deck.FERN,20)
 table.header();table.steps()
 var result:="Practice complete" if practice else ("Packed" if served else "Ready to serve")
 if served and field_fee:result=Kitchen.Words.t("Served")
 elif has_order():result=Kitchen.Words.buyer(ship.flight.avionics.world,field_terms)
 if report.has("shift"):
  if has_order():Deck.lines(self,Rect2(80,84,217,46),result,16,INK)
  else:text(Vector2(86,114),result,208,20,INK)
  Deck.print_at(self,Vector2(302,114),Tasting.t("Max. offset · %d mm")%roundi(report.shift),238,18,Deck.ROSE,2)
 else:
  center(Vector2(313,116),result if step==Step.RESULT else action.label,470,23,INK)
 if not count:return
 if report.has("step"):
  Deck.pill(self,Rect2(616,127+41*report.step,5,22),Deck.ROSE)
 if not note:draw_line(Vector2(630,y+4),Vector2(927,y+4),Deck.RULE,1.)
 for i in count:
  var row:Array=rows[i]
  var width:=minf(96.,ceilf(Deck.face().get_string_size(row[1],0,-1,17).x)+3.)
  var ink:=Deck.ROSE if i==2 else (Deck.HEAD if row[2] else Deck.MUTED)
  Deck.print_at(self,Vector2(630,y+24),row[0],289-width,17,INK)
  Deck.print_at(self,Vector2(927-width,y+24),row[1],width,17,ink,2)
  y+=26

func _draw() -> void:
 if step==Step.MENU:
  draw_rect(Rect2(Vector2.ZERO,size),Color(Deck.DARK,.28))
  canvas_transform_reset()
  Deck.card(self,Rect2(8,6,944,526),PAPER,27)
  table.header();table.courses()
 else:
  canvas_transform_reset()
  Deck.card(self,Rect2(18,7,923,58),PAPER,19)
  technique()
 match step:
  Step.CRACK:
   box(Rect2(80,352,178,42),PAPER,Deck.LINE,15)
   label_at(Vector2(97,381),UI.t("Egg %d / %d")%[clampi(parts.size()+(0 if opened else 1),1,int(action.count)),int(action.count)],20)
   meter(crack_meter(),.42,.68)
  Step.SALT,Step.POUR:meter(level,action.target[0],action.target[1])
  Step.STIR:meter(level/(action.turns*TAU),0,1)
  Step.FRY:tech.pan()
  Step.BOIL:tech.boil()
  Step.CUT:
   tech.cuts()
   box(Rect2(216,375,194,47),PAPER,Deck.LINE,16)
   center(Vector2(313,406),UI.t("%d / %d cuts")%[marks.size(),int(action.cuts)],172,20,INK)
  Step.PLATE:
   draw_arc(CENTER+garnish_target(),22,0,TAU,40,Color("0b4547"),6,true)
   draw_arc(CENTER+garnish_target(),22,0,TAU,40,GREEN,3,true)
   draw_circle(CENTER+cursor,4,AMBER,true,-1,true)
 if has_order():field_footer()
 else:table.footer()
 if leaving:
  draw_rect(Rect2(0,0,960,540),Color(Deck.DARK,.5))
  table.leave_dialog()
