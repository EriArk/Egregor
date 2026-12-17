# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var problems:Array[String]=[]
var home
var g
var c
func check(ok:bool,message:String) -> void:
 if not ok:problems.append(message);push_error(message)
func button(id:int,down:bool) -> void:
 var event:=InputEventJoypadButton.new();event.button_index=id;event.pressed=down
 root.push_input(event,true)
func press(id:int) -> void:
 button(id,true);button(id,false)
func receive(result:Dictionary) -> void:
 c._packet({"id":str(c.serial),"result":result})
func snapshot(data:Dictionary) -> void:
 receive(data);receive({"items":[],"next":null})

func capture(name:String) -> void:
 var destination:=OS.get_environment("COOKBOOK_SHOTS")
 if destination.is_empty():return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(destination.path_join(name+".jpg"),0.90)==OK,"Capture "+name)

func click(board:Vector2) -> void:
 var event:=InputEventMouseButton.new()
 var fit:=minf(g.size.x/960.,g.size.y/540.)
 event.position=g.get_global_transform()*(g.size*.5+(board-Vector2(480,270))*fit)
 event.button_index=MOUSE_BUTTON_LEFT
 event.pressed=true;root.push_input(event,true)
 event.pressed=false;root.push_input(event,true)

func cook_stage() -> void:
 match g.step:
  g.Step.CRACK:
   for i in int(g.action.count)*2:press(JOY_BUTTON_B)
  g.Step.SALT:
   while g.level<g.action.target[0]:press(JOY_BUTTON_B)
   press(JOY_BUTTON_X)
  g.Step.STIR:
   for i in 240:
    if g.step!=g.Step.STIR:break
    g.tick(0.04,Vector2.from_angle(i*0.24))
  g.Step.POUR:
   button(JOY_BUTTON_B,true)
   while g.level<g.action.target[0]:g.tick(1.0/60,Vector2.ZERO)
   button(JOY_BUTTON_B,false)
   for i in 13:g.tick(1.0/60,Vector2.ZERO)
  g.Step.FRY:
   var before:float=g.level
   click(g.tech.heat_rect(2).get_center())
   check(g.heat==2 and g.level==before and g.parts.is_empty() and g.step==g.Step.FRY,"Burner selection does not flip food")
   click(g.tech.heat_rect(1).get_center())
   for i in int(g.action.sides):
    while g.level<0.75:g.tick(1.0/60,Vector2.ZERO)
    press(JOY_BUTTON_B)
  g.Step.CUT:
   var count:=int(g.action.cuts)
   for i in range(1,count+1):
    var target:=260.0*(float(i)/(count+1)-0.5)
    var offset:float=target-g.cursor.x
    g.tick(absf(offset)/130,Vector2(signf(offset),0));press(JOY_BUTTON_B)
  g.Step.BOIL:
   if not g.opened:press(JOY_BUTTON_B)
   while g.level<0.89:g.tick(1.0/60,Vector2.ZERO)
   press(JOY_BUTTON_B)
  g.Step.PLATE:
   for garnish in g.recipe.items:
    var offset:Vector2=Vector2(garnish[1],garnish[2])-g.cursor
    g.tick(offset.length()/150,offset.normalized());press(JOY_BUTTON_B)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home);home._pause(false)
 g=home.galley;c=home.avatar_client;c.disconnect_host()
 home.store.directory="user://cookbook-test";home._load_profile("pilot")
 home._open_galley(false)
 var count:int=g.table.recipes().size()
 click(g.table.cell(count-1,count).get_center())
 check(g.step==g.Step.MENU and g.selected==count-1 and g.local,"Dish strip previews the last local dish without starting it")
 click(g.table.cell(0,count).get_center())
 check(g.step==g.Step.MENU and g.selected==0 and not g.local,"Return directly to the first Mise dish")
 g.close()
 var pilot_camera:=root.get_camera_3d()
 for idx in g.BOOK.data.recipes.size():
  home._open_galley(false)
  for i in idx:press(JOY_BUTTON_DPAD_RIGHT)
  press(JOY_BUTTON_B)
  check(g.counter and g.counter.eye.current and not root.disable_3d and not home.galley_knife.visible,"Enter the real worktop")
  check(g.practice and g.selected==idx,"Select offline recipe %d"%idx)
  for action in g.recipe.steps:
   if g.step!=g.ACTIONS[action.type]:
    check(false,"Wrong step for "+g.recipe.id);break
   cook_stage()
  check(g.step==g.Step.RESULT and g.score.size()==g.recipe.steps.size(),"Complete "+g.recipe.name)
  check(g.average(g.score)>0.85,"Technique scoring for "+g.recipe.name)
  if g.recipe.id=="tomato_soup":await capture("soup")
  check(g.counter.servings.size()==g.recipe.items.size(),"Every recipe component is on the plate")
  g.close()
  check(root.get_camera_3d()==pilot_camera and home.galley_knife.visible and home.walker.visible,"Leave the table and restore pilot camera")
 # Exercise the local recipes through the same cookbook actions.
 for pos in g.Life.MENU.size():
  var sku=g.Life.MENU[pos][0]
  home._open_galley(false);g.life.pantry[sku]=1
  for i in g.Life.MENU.size()-pos:press(JOY_BUTTON_DPAD_LEFT)
  check(g.local and g.special[0]==sku,"Select "+sku)
  press(JOY_BUTTON_B)
  for action in g.recipe.steps:cook_stage()
  check(g.step==g.Step.RESULT and not g.practice,"Local cooking steps "+sku)
  press(JOY_BUTTON_B)
  check(g.served and g.life.meals[sku]==1 and g.life.pantry[sku]==0,"Pack "+sku)
  g.close()
 g.life.meals.clear()
 # Use the shared inventory through the field binding and simulate the host
 # dropping the acknowledgement after the database has consumed the portion.
 for i in 12:await physics_frame
 c.supported=true;c.profile_id="pilot"
 var player:="158d67cc-53de-4261-a90f-2b7bff558937"
 var item:="fc3f73aa-5362-4b74-87b9-83e1b67da87e"
 var data={"player_id":player,"revision":"8","stock":[{"kind":"food","sku":"fried_rice","units":1}],
  "galley":{"portions":{"fried_rice":{"id":item,"effects":{"energy":35}}}}}
 button(JOY_BUTTON_DPAD_DOWN,true)
 check(home.foot.wheel,"Open the gear wheel")
 home.foot.selection=home.foot.choices.find("Rations")
 button(JOY_BUTTON_DPAD_DOWN,false);check(g.visible and g.field_only,"Open rations from the aisle")
 snapshot(data);check(g.recipe.id=="fried_rice","First refresh selects an owned portion");press(JOY_BUTTON_B)
 check(not c.busy and c.pending_order(player).is_empty(),"Full suit preserves portion")
 home.walker.vitals.try_spend(&"energy",80);await capture("rations")
 press(JOY_BUTTON_B)
 var ticket:Dictionary=c.pending_order(player)
 check(ticket.get("pilot")=="pilot" and ticket.args.item==item,"Exact portion and pilot in journal")
 var reply:={"player_id":player,"item_id":item,"effects":{"energy":35}}
 home.store.writable=false;receive(reply)
 check(home.walker.vitals.energy==20 and not c.pending_order(player).is_empty(),"Keep receipt until local effect is durable")
 data.stock=[];data.galley.portions={}
 snapshot(data);g.close();home.store.writable=true
 home._open_galley(true);receive(data)
 check(c.last_action=="eat" and c.pending_order(player)==ticket,"Replay original purchase after reopening")
 receive(reply);snapshot(data)
 check(home.walker.vitals.energy==55 and c.pending_order(player).is_empty(),"Apply one portion after retry")
 check(home._apply_meal(ticket,reply) and home.walker.vitals.energy==55,"Already-applied reply cannot restore again")
 g.close();home._load_profile("other")
 check(not home._apply_meal(ticket,reply) and home.walker.vitals.energy==100,"Other pilot cannot receive the effect")
 home._load_profile("pilot");check(home.walker.vitals.energy==55 and home.store.last_meal==ticket.args.operation_id,"Energy and receipt survive reload")
 home.queue_free();await process_frame;await process_frame
 print("COOKBOOK ","PASS" if problems.is_empty() else problems);quit(int(not problems.is_empty()))
