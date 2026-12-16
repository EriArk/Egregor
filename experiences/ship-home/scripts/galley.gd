# SPDX-License-Identifier: GPL-3.0-or-later
# Cooking mechanics and art adapted from Mise (see assets/mise).
extends Control
const Activity=preload("res://scripts/activity_controls.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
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
var local_dishes:=[]
var life:
 get:return ship.flight.avionics.world.life
var local:bool:
 get:return selected>=BOOK.data.recipes.size()
var special:Array:
 get:return Life.MENU[selected-BOOK.data.recipes.size()]
var recipe:Dictionary:
 get:return local_dishes[selected-BOOK.data.recipes.size()] if local else BOOK.data.recipes[selected]

func prepare_local():
 for row in Life.MENU:
  var base=BOOK.data.recipes.filter(func(r):return r.id==row[2])[0].duplicate(true)
  base.name=row[1]
  if row[0]=="fillet":
   base.steps[0].label="Season the fillet";base.steps[2].label="Slice the fish"
  local_dishes.append(base)

func use_local(eat:bool)->bool:
 if not local or not ship.store.writable or ship.profile!=cook_player and not eat:return false
 var key=special[0]
 var previous=life.snapshot()
 var suit=ship.walker.suit_state()
 if eat:
  if not can_eat():return false
  life.meals[key]-=1
  for pool in special[3]:ship.walker.vitals.restore(pool,special[3][pool])
 else:
  if served or step!=Step.RESULT or not stocked() or life.meals.get(key,0)>=Life.CAP:return false
  life.pantry[key]-=1;life.meals[key]=life.meals.get(key,0)+1
 var world=ship.flight.avionics.world
 var port:int=world.R.GATE_CONTACT[ship.flight.avionics.sector]
 var paid:int=0 if eat else world.pay_local(port,world.GALLEY_FEE)
 if not ship.store.save(ship.rows):
  world.undo_local_payment(port,paid)
  life.restore(previous)
  if eat:
   ship.store.suit=suit
   for pool in special[3]:ship.walker.vitals.set(pool,suit[pool])
   ship.walker.vitals.changed.emit()
  workshop.notice="Could not save · try again"
  return false
 if eat:workshop.notice="Portion eaten";sync_inventory()
 else:served=true;field_fee=paid
 return true
var action:Dictionary:
 get:return recipe.steps[index]
var portion:Dictionary:
 get:
  if local:return {"effects":special[3]} if life.meals.get(special[0],0)>0 else {}
  return workshop.inventory.get("galley",{}).get("portions",{}).get(recipe.id,{})
const PAPER = Deck.BG
const INK = Deck.INK
const GREEN = Deck.AQUA
const AMBER = Deck.GOLD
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
var cook_player:=""
var submitting:=""
var fx:=AudioStreamPlayer.new()
var bed:=AudioStreamPlayer.new()

var drag:=Vector2.ZERO
var turn_rate:=0.0
var mouse_stir:=false

func _ready() -> void:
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
 field_only=field;rations=field;selected=0;index=0
 step=Step.MENU;leaving=false;served=false;field_fee=0;submitting="";cook_player="";score.clear()
 workshop.notice="";workshop.retry_on_open=true;workshop.refresh_workshop()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 show();set_process(true);sync_inventory()

func sync_inventory() -> void:
 if visible and step==Step.MENU and rations and portion.is_empty():
  var first:int=BOOK.data.recipes.find_custom(func(r):return workshop.inventory.get("galley",{}).get("portions",{}).has(r.id))
  if first>=0:selected=first
  else:
   for i in Life.MENU.size():
    if life.meals.get(Life.MENU[i][0],0)>0:selected=BOOK.data.recipes.size()+i;break
 queue_redraw()

func close() -> void:
 hide();set_process(false);held=false;bed.stop();fx.stop();dismissed.emit()

func _notification(what:int) -> void:
 if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
  held=false;stirring=false;mouse_stir=false;drag=Vector2.ZERO;turn_rate=0.

func _confirmed(player:String,operation:String) -> void:
 if visible and step==Step.RESULT and cook_player==player and submitting==operation:
  served=true;submitting="";queue_redraw()

func connected() -> bool:
 return workshop.supported and workshop.inventory.has("galley")

func stocked() -> bool:
 if local:return life.pantry.get(special[0],0)>0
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

func garnish_target() -> Vector2:
 var item:Array=recipe.items[placed.size()]
 return Vector2(item[1],item[2])

func finish_boil() -> void:
 sound("steam")
 finish_stage(1-absf(level-0.89)*0.9 if level>=0.78 and level<=1 else maxf(0.15,1-absf(level-clampf(level,0.78,1))*2.2))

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
 mouse_stir=false;drag=Vector2.ZERO;turn_rate=0.
 step=next;level=0;tilt=0;stage_time=0;opened=false;held=false;stirring=false
 good_turn=0;moving_time=0;heat=1;parts.clear();marks.clear();cursor=Vector2.ZERO
 if next==Step.BOIL:opened=action.item=="soup"
 if next==Step.PLATE:placed.clear();cursor=Vector2(-105,62)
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
     ambience(("stir" if action.tool=="chopsticks" else "loop-stir-"+action.tool) if turn>0.002 else "")
   last_angle=angle;stirring=true
   if level>=TAU*action.turns:finish_stage(0.55+0.45*good_turn/maxf(moving_time,0.001))
  Step.POUR:
   tilt=move_toward(tilt,1.0 if held else 0.0,delta*(3 if held else 5))
   if tilt>0.15:level=minf(1,level+(0.16 if action.liquid=="soy" else 0.24)*tilt*delta)
   ambience("pour" if tilt>0.15 else "")
   if level>=1 or (not held and tilt==0 and level>=action.target[0]):finish_stage(band(level,action.target[0],action.target[1]))
  Step.FRY:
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
 var distance:=absf(level-0.75)
 parts.append(maxf(0.1,1-distance*(0.8 if level>=0.62 and level<=0.88 else 2.6)))
 sound("flip");level=0
 if parts.size()==int(action.sides):finish_stage(average(parts))

# Same 960 x 540 canvas as _draw, including the letterbox on wide monitors.
func _board_point(at:Vector2) -> Vector2:
 var fit:=maxf(.001,minf(size.x/960,size.y/540))
 return (get_global_transform().affine_inverse()*at-size*.5)/fit+Vector2(480,270)

func _point(at:Vector2) -> void:
 var offset:=at-CENTER
 if step==Step.CUT:cursor.x=clampf(offset.x,-130,130)
 elif step==Step.PLATE:cursor=offset.clamp(Vector2(-163,-94),Vector2(163,94))
 elif step==Step.STIR and mouse_stir:
  drag=offset.normalized() if offset.length()>12 else Vector2.ZERO

func control(e:InputEvent) -> void:
 queue_redraw()
 var primary:=Activity.primary(e)
 var secondary:=Activity.secondary(e)
 var back:=e.is_action_pressed("cancel_ship")
 var move:=Activity.step(e)
 if e is InputEventMouse:
  var at:=_board_point(e.position)
  if e is InputEventMouseMotion:
   if not leaving and at.x<611 and at.y<461:_point(at)
   return
  if e.button_index==MOUSE_BUTTON_LEFT:
   if not e.pressed:
    mouse_stir=false;drag=Vector2.ZERO
   elif leaving:
    primary=Rect2(250,263,247,58).has_point(at)
    back=Rect2(497,263,220,58).has_point(at)
   elif Rect2(792,461,146,57).has_point(at):
    back=true
   elif step==Step.MENU and Rect2(620,82,291,44).has_point(at):
    move=-1 if at.x<766 else 1;primary=false
   elif step==Step.MENU and not field_only and Rect2(295,387,310,57).has_point(at):
    secondary=true;primary=false
   elif at.x>=611 and at.y<461:return
   elif step==Step.STIR:
    mouse_stir=true;stirring=false;_point(at)
   elif at.y<461:_point(at)
 if back:
  if leaving or step in [Step.MENU,Step.RESULT]:close()
  else:leaving=true;held=false;mouse_stir=false;stirring=false;ambience("")
  return
 if leaving:
  if primary:
   leaving=false
   if step==Step.FRY:ambience("fry")
   if step==Step.BOIL:ambience("boil")
  return
 if step==Step.MENU:
  if move:
   var choices:Array=BOOK.data.recipes+local_dishes
   for attempt in choices.size():
    selected=posmod(selected+move,choices.size())
    if not rations or not portion.is_empty():break
   index=0;workshop.notice="";return
  if not field_only and secondary:
   rations=not rations;workshop.notice="";sync_inventory();return
 if step==Step.FRY:
  if move<0:heat=maxi(0,heat-1)
  if move>0:heat=mini(2,heat+1)
 if step==Step.SALT and secondary:finish_stage(band(level,action.target[0],action.target[1]));return
 if step==Step.POUR and Activity.primary(e,false) and held:
  held=false;return
 if not primary:return
 match step:
  Step.MENU:
   if local:
    if rations:use_local(true);return
    if not stocked() or life.meals.get(special[0],0)>=Life.CAP:return
    practice=false;cook_player=ship.profile;score.clear();index=0;workshop.notice=""
    begin_stage(ACTIONS[action.type]);return
   if workshop.busy:return
   if rations:
    if can_eat():workshop.commit("collect",{"player_id":workshop.inventory.player_id,"eat":recipe.id,"item":portion.id},"eat")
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
    var force:=crack_meter()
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
    finish_stage(maxf(0.25,1-error*ideal*1.5))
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

func label_at(pos:Vector2,words:String,px:int,color:Color=INK) -> void:
 draw_string(ThemeDB.fallback_font,pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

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
 if local and special[0]=="fillet":
  if key=="steak":
   tile("vessel/steak",point,zoom)
   tile("garnish/greens",point+Vector2(-72,0)*zoom,zoom*.95)
   draw_fillet(point+Vector2(17,2)*zoom,zoom*.7,1.);return
  if key=="cut/steak" or key=="garnish/steak_slices" or key.begins_with("fry/steak/"):
   var size_factor:=.56 if key.begins_with("garnish") else .95
   draw_fillet(point,zoom*size_factor,clampf(level,0,1) if step==Step.FRY else (0. if step==Step.SALT else 1.));return
 var id:int=BOOK.data.tiles[key]
 var extent:=Vector2(400,256)*zoom
 draw_texture_rect_region(DISHES,Rect2(point-extent/2,extent),Rect2((id%8)*256,floori(id/8.0)*164,256,164))

func vessel(point:Vector2) -> void:
 match action.get("vessel","pot"):
  "pan":sprite(6,point)
  "bowl":sprite(19,point)
  _:tile("pot",point)

func hint(action:String) -> String:
 return str(glyph.call(action)) if glyph.is_valid() else action

func instruction() -> String:
 var pad:bool=ship.prompts.gamepad
 var use:=hint("interact") if pad else "LMB / Space"
 var horizontal:="← →" if pad else "A D / Wheel"
 match step:
  Step.MENU:
   if local:
    if not ship.store.writable:return "Ship save unavailable"
    if rations:return use+"   Eat one portion" if can_eat() else ("No portion aboard" if portion.is_empty() else "Suit resources full")
    if life.meals.get(special[0],0)>=Life.CAP:return "Food storage full"
    return use+"   Start cooking" if stocked() else special[4]
   if workshop.busy:return "Checking pantry…"
   if rations:
    if not connected():return use+"   Reconnect to inventory"
    if portion.is_empty():return "No portion in inventory"
    if not ship.store.writable:return "Ship save unavailable"
    if not can_eat():return "Suit resources full"
    return use+"   Eat one portion"
   if not connected():return use+"   Practice offline"
   if ingredients().is_empty():return use+"   Practice this recipe"
   if stocked():return use+"   Start cooking"
   return use+("   Collect daily provisions" if claimable() else "   Practice · today's ration claimed")
  Step.CRACK:return use+("   Open the shell" if opened else "   Tap inside the green band")
  Step.SALT:return use+"   Shake "+str(action.spice)+"     "+(hint("pick_item") if pad else "RMB / R")+"   Finish seasoning"
  Step.STIR:return "Rotate the left stick in steady circles" if ship.prompts.gamepad else "Drag in circles with LMB   ·   Or hold A or D"
  Step.POUR:return "Hold "+use+" to pour   ·   Release in the green band"
  Step.FRY:return horizontal+"   Heat     "+use+("   Take off heat" if parts.size()+1>=int(action.sides) else "   Turn over")
  Step.BOIL:return use+("   Lift / finish in the green band" if opened else "   Drop into boiling water")
  Step.CUT:return ("← →" if pad else "Mouse / A D")+"   Guide knife     "+use+"   Cut into %d even pieces"%int(action.cuts+1)
  Step.PLATE:return ("Left stick   Move     " if ship.prompts.gamepad else "Mouse / WASD   Move     ")+use+"   Place "+("fish" if local and special[0]=="fillet" and placed.size()==1 else str(recipe.items[placed.size()][0]).replace("_"," "))
  Step.RESULT:
   if served:return use+"   Done"
   if local:return use+"   Pack field ration"
   if practice:return use+"   Finish practice"
   if workshop.busy:return "Checking inventory…"
   if not connected():return use+"   Reconnect to pantry"
   if not stocked():return "Ingredients unavailable"
   return use+"   Serve to inventory"
 return ""

func hint_line(at:Vector2,words:String,px:int) -> void:
 if not ship.prompts.gamepad:label_at(at,words,px);return
 # Keep text and glyphs in the same logical coordinates as the cooking surface.
 var pen:=at
 var tokens:=words.split(" ",false)
 for token in tokens:
  if token in [hint("interact"),hint("cancel_ship"),hint("pick_item")]:
   Deck.Icons.pad_button(self,token,pen+Vector2(13,-px*.33),Deck.GOLD,Deck.BG);pen.x+=34
  else:
   label_at(pen,token,px)
   pen.x+=ThemeDB.fallback_font.get_string_size(token+" ",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func meter(value:float,low:float,high:float) -> void:
 draw_rect(Rect2(80,417,460,9),Deck.LINE)
 draw_rect(Rect2(80+460*low,417,460*(high-low),9),Deck.AQUA)
 draw_circle(Vector2(80+460*clampf(value,0,1),421),8,INK,true,-1,true)

func _draw() -> void:
 draw_rect(Rect2(Vector2.ZERO,size),Color("08151e"))
 var fit:=minf(size.x/960,size.y/540)
 draw_set_transform((size-Vector2(960,540)*fit)/2,0,Vector2.ONE*fit)
 draw_rect(Rect2(22,22,916,496),PAPER)
 draw_rect(Rect2(611,22,327,439),Deck.SURFACE)
 Deck.Icons.draw(self,"bag" if rations else "tea",Vector2(59,54),25,Deck.AQUA)
 label_at(Vector2(84,60),"FIELD RATIONS" if rations else "SHIP GALLEY",18,Deck.AQUA)
 var title:String=recipe.name if step in [Step.MENU,Step.RESULT] else action.label
 label_at(Vector2(48,106),title,27 if title.length()>25 else 33)
 Deck.Icons.draw(self,"list",Vector2(655,60),28,Deck.GOLD)
 label_at(Vector2(686,68),"Inventory" if rations else "Recipe",26)
 if step==Step.MENU:
  label_at(Vector2(644,111),"‹",25,Deck.AQUA)
  label_at(Vector2(696,111),"Ready to eat" if rations else "%d / %d"%[selected+1,BOOK.data.recipes.size()+Life.MENU.size()],20)
  label_at(Vector2(878,111),"›",25,Deck.AQUA)
  if local:
   Deck.Icons.draw(self,"bag" if rations else "tea",Vector2(660,155),25,Deck.AQUA)
   var qty:int=life.meals.get(special[0],0) if rations else life.pantry.get(special[0],0)
   label_at(Vector2(686,162),("Portions" if rations else str(special[0]).capitalize())+"   %d / 8"%qty,21)
   for i in 8:draw_rect(Rect2(644+i*31,184,25,6),Deck.AQUA if i<qty else Color(Deck.INK,.16))
   label_at(Vector2(644,230),"Ship stores",18,Deck.GOLD)
   label_at(Vector2(644,260),special[4],17)
  elif rations:
   label_at(Vector2(642,159),"Portions    %d"%workshop.units("food",recipe.id),21)
  else:
   var needs:=ingredients()
   var line:=157
   for sku in needs:
    label_at(Vector2(642,line),str(sku).capitalize(),19)
    label_at(Vector2(836,line),"%d / %d"%[workshop.units("ingredient",sku),needs[sku]],19)
    line+=30
   if needs.is_empty():label_at(Vector2(642,line),"Practice kitchen",19)
   if connected():label_at(Vector2(642,346),"Cooked   %d"%int(workshop.inventory.galley.get("cooked",{}).get(recipe.id,0)),17)
  var effects:Dictionary=special[3] if local else portion.get("effects",workshop.inventory.get("galley",{}).get("effects",{}).get(recipe.id,{}))
  var effect_text:=PackedStringArray()
  for pool in effects:effect_text.append("+%d %s"%[effects[pool],"HP" if pool=="health" else str(pool).capitalize()])
  label_at(Vector2(642,315),"   ".join(effect_text),19)
  if rations and not effects.is_empty():
   var vitals:=PackedStringArray()
   for pool in effects:vitals.append("%s %d/%d"%["HP" if pool=="health" else str(pool).capitalize(),floori(ship.walker.vitals.get(pool)),int(ship.walker.vitals.get("max_"+pool))])
   label_at(Vector2(642,347),"   ".join(vitals),17)
 else:
  for i in recipe.steps.size():
   var y:int=110+i*34
   draw_circle(Vector2(652,y-6),6,GREEN if score.size()>i else (INK if i==index else Color("#c9bca7")),true,-1,true)
   var label:String=recipe.steps[i].type.capitalize()
   label_at(Vector2(672,y),label,18)
   if score.size()>i:label_at(Vector2(854,y),"%d%%"%roundi(score[i]*100),16)
 match step:
  Step.MENU,Step.RESULT:
   tile(recipe.id,CENTER,1.22)
   if step==Step.RESULT:label_at(Vector2(64,416),"Technique   %d / 100"%roundi(average(score)*100),22)
   else:
    hint_line(Vector2(64,416),"← →   Browse dishes" if ship.prompts.gamepad else "A D / Wheel   Browse",18)
    if not field_only:hint_line(Vector2(306,416),(hint("pick_item") if ship.prompts.gamepad else "RMB / R")+("   Cookbook" if rations else "   Food inventory"),18)
  Step.CRACK:
   sprite(0,CENTER+Vector2(0,48));sprite(2 if opened else 1,CENTER+Vector2(0,-53))
   label_at(Vector2(65,390),"Egg %d / %d"%[mini(int(action.count),parts.size()+(0 if opened else 1)),int(action.count)],20)
   for i in parts.size()-(1 if opened else 0):sprite(3,CENTER+Vector2(-34+i*30,47),0.44)
   meter(crack_meter(),0.42,0.68)
  Step.SALT:
   if recipe.id=="steak":tile("cut/steak",CENTER+Vector2(0,34))
   elif recipe.id=="salad":tile("vessel/salad",CENTER+Vector2(0,34));tile("garnish/lettuce",CENTER+Vector2(0,26))
   else:sprite(19,CENTER+Vector2(0,34))
   tile("spice/"+action.spice,CENTER+Vector2(25,-65));meter(level,action.target[0],action.target[1])
  Step.STIR:
   vessel(CENTER+Vector2(0,32));tile("tool/"+action.tool,CENTER+Vector2(cos(last_angle)*30,-24+sin(last_angle)*13))
   meter(level/(action.turns*TAU),0,1)
  Step.POUR:
   vessel(CENTER+Vector2(0,42));tile("pour/"+action.liquid,CENTER+Vector2(-44,-58))
   if held:draw_line(CENTER+Vector2(-36,-30),CENTER+Vector2(-16,34),AMBER,5,true)
   meter(level,action.target[0],action.target[1])
  Step.FRY:
   sprite(6,CENTER,1.25);tile("fry/%s/%d"%[action.item,clampi(roundi(level/0.52),0,2)],CENTER+Vector2(-24,2),0.72)
   label_at(Vector2(63,390),"Side %d / %d   ·   %s heat"%[parts.size()+1,int(action.sides),["Low","Medium","High"][heat]],19)
   meter(level,0.62,0.88)
  Step.BOIL:
   tile("pot",CENTER)
   if opened:
    for bubble in 6:
     var phase:=fmod(stage_time*0.9+bubble*0.31,1.0)
     draw_arc(CENTER+Vector2(cos(bubble*2.4)*53,8-phase*27),2+phase*4,0,TAU,16,Color(1,0.98,0.85,1-phase),1.5,true)
   meter(level/1.4,0.78/1.4,1/1.4)
  Step.CUT:
   tile("cut/"+action.ing,CENTER)
   for cut in marks:
    var x:=CENTER.x+(cut-0.5)*260
    draw_line(Vector2(x,246),Vector2(x-4,284),INK,2,true)
   sprite(8,CENTER+Vector2(cursor.x,-50),0.86)
   draw_line(CENTER+Vector2(cursor.x,-19),CENTER+Vector2(cursor.x,30),AMBER,2)
   label_at(Vector2(64,412),"%d / %d cuts"%[marks.size(),int(action.cuts)],20)
  Step.PLATE:
   tile("vessel/"+recipe.id,CENTER,1.18)
   for i in placed.size():tile("garnish/"+recipe.items[i][0],CENTER+placed[i],0.8)
   draw_arc(CENTER+garnish_target(),20,0,TAU,36,GREEN,3,true)
   tile("garnish/"+recipe.items[placed.size()][0],CENTER+cursor,0.8)
 if served:
  var receipt:="Field ration packed" if local else "Added to inventory"
  if field_fee:receipt+="   ·   +%d cr"%field_fee
  label_at(Vector2(640,382),receipt,20)
 elif step not in [Step.MENU,Step.RESULT] and practice:label_at(Vector2(640,382),"Practice",18)
 elif step in [Step.MENU,Step.RESULT] and not workshop.notice.is_empty():
  draw_multiline_string(ThemeDB.fallback_font,Vector2(640,375),workshop.notice,HORIZONTAL_ALIGNMENT_LEFT,273,16,-1,INK)
 draw_rect(Rect2(22,461,916,57),Deck.SELECTED)
 hint_line(Vector2(43,498),instruction(),21)
 hint_line(Vector2(815,498),hint("cancel_ship")+"   Back",17)
 if leaving:
  draw_rect(Rect2(22,22,916,496),Color(0.09,0.14,0.13,0.86))
  label_at(Vector2(270,253),"Leave this dish unfinished?",30,INK)
  hint_line(Vector2(270,298),hint("interact")+"   Keep cooking       "+hint("cancel_ship")+"   Leave",21)
