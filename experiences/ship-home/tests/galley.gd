# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:failures.append(why);push_error(why)
func press(id:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=id;event.pressed=down;root.push_input(event,true)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home);home._pause(false)
 var g=home.galley
 var c=home.avatar_client
 c.disconnect_host();c.supported=true
 home.store.directory="user://galley-test";home._load_profile("pilot");home._pause(false)
 for i in 10:await physics_frame
 check(home.approach_station("galley"),"Reach current galley position")
 check(home._station()=="galley","Physical approach selects the kitchen")
 press(JOY_BUTTON_X)
 check(g.visible and not home.walker.walking,"Controller enters kitchen")
 var player:="158d67cc-53de-4261-a90f-2b7bff558937"
 var data={"player_id":player,"galley":{"can_claim":true},"revision":"0","stock":[]}
 var receive=func(payload):c._packet({"id":str(c.serial),"result":payload})
 var refresh=func():receive.call(data);receive.call({"items":[],"next":null})
 refresh.call()
 press(JOY_BUTTON_B);check(c.last_action=="galley_provisions","Claim requires explicit input")
 receive.call({"player_id":player,"item_id":player})
 data.galley.can_claim=false;data.stock=[{"kind":"ingredient","sku":"egg","units":3},{"kind":"ingredient","sku":"salt","units":1}]
 refresh.call();press(JOY_BUTTON_B);check(not g.practice and g.step==g.Step.CRACK,"Start pantry recipe")
 for i in 6:press(JOY_BUTTON_B)
 check(g.step==g.Step.SALT,"Cracked three eggs")
 for i in 7:press(JOY_BUTTON_B)
 press(JOY_BUTTON_X)
 for i in 200:
  if g.step!=g.Step.STIR:break
  g.tick(0.04,Vector2.from_angle(i*0.24))
 check(g.step==g.Step.POUR,"Five stick rotations whisk the eggs")
 var e:=InputEventJoypadButton.new();e.button_index=JOY_BUTTON_B;e.pressed=true;root.push_input(e,true)
 for i in 158:g.tick(1.0/60,Vector2.ZERO)
 e.pressed=false;root.push_input(e,true)
 for j in 16:g.tick(1.0/60,Vector2.ZERO)
 check(g.step==g.Step.FRY,"Pour settles after release")
 for i in 2:
  for j in 210:g.tick(1.0/60,Vector2.ZERO)
  press(JOY_BUTTON_B)
 check(g.step==g.Step.CUT,"Pour and both cooked sides completed")
 for point in [-78,-26,26,78]:
  g.tick(absf(point-g.cursor.x)/130,Vector2(signf(point-g.cursor.x),0));press(JOY_BUTTON_B)
 check(g.step==g.Step.PLATE,"Four distinct gamepad cuts")
 for item in g.recipe.items:
  var target:=Vector2(item[1],item[2])
  var offset:Vector2=target-g.cursor
  g.tick(offset.length()/150,offset.normalized());press(JOY_BUTTON_B)
 check(g.step==g.Step.RESULT and g.score.size()==7 and g.average(g.score)>0.85,"All seven techniques scored")
 var shot:=OS.get_environment("SHIP_GALLEY_CAPTURE")
 if shot!="" and DisplayServer.get_name()!="headless":
  await process_frame;await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(shot)==OK,"Galley result screenshot")
 press(JOY_BUTTON_B)
 check(not g.served and c.pending_order(player).get("feedback")=="galley_serve","Wait for server before awarding")
 receive.call({"player_id":player,"item_id":player})
 data.stock=[];refresh.call()
 check(g.served and c.pending_order(player).is_empty(),"Server acknowledgement clears pending order")
 press(JOY_BUTTON_B);check(not g.visible and home.walker.walking,"Return to ship on controller")
 c.supported=false;press(JOY_BUTTON_X);press(JOY_BUTTON_B)
 check(g.practice and g.step==g.Step.CRACK,"Guest can practice")
 press(JOY_BUTTON_A);press(JOY_BUTTON_A);check(not g.visible,"Cancel practice without an inventory order")
 print("GALLEY ", "PASS" if failures.is_empty() else failures)
 home.queue_free();await process_frame;await process_frame
 quit(0 if failures.is_empty() else 1)
