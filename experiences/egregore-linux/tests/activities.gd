# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise actual keyboard and pointer events through the ship, not control().
var errors:Array[String]=[]
var h
var g

func check(ok:bool,label:String) -> void:
 if not ok:errors.append(label);push_error(label)

func send(e:InputEvent) -> void:
 Input.parse_input_event(e)
 Input.flush_buffered_events()

func key(code:int,pressed:bool) -> void:
 var e:=InputEventKey.new()
 e.keycode=code;e.physical_keycode=code;e.pressed=pressed
 send(e)

func tap(code:int) -> void:
 key(code,true);key(code,false)

func canvas(point:Vector2) -> Vector2:
 var fit:float=minf(g.size.x/960,g.size.y/540)
 return g.get_global_transform()*(g.size*.5+(point-Vector2(480,270))*fit)

func click(button:int,point:Vector2,pressed:=true) -> void:
 var e:=InputEventMouseButton.new()
 e.position=canvas(point);e.global_position=e.position
 e.button_index=button;e.pressed=pressed
 root.push_input(e,true)

func use(point:=Vector2(313,266),button:=MOUSE_BUTTON_LEFT) -> void:
 click(button,point);click(button,point,false)

func move(point:Vector2) -> void:
 var e:=InputEventMouseMotion.new()
 e.position=canvas(point);e.global_position=e.position
 root.push_input(e,true)

func _initialize():run.call_deferred()

func run():
 if OS.get_environment("EGREGORE_TEST_DIR").is_empty() or OS.get_environment("EGREGORE_TEST_DIR")!=OS.get_environment("XDG_DATA_HOME"):
  push_error("Select an isolated test directory");quit(1);return
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.disconnect_host();h.avatar_client.supported=false
 h.store.directory="user://activities";h._load_profile("pc");h._pause(false)
 for i in 10:await physics_frame
 g=h.galley
 check(h.approach_station("galley"),"Reach galley")
 tap(KEY_E)
 check(g.visible and not h.walker.walking,"Interact with E")
 use(g.CENTER,MOUSE_BUTTON_WHEEL_DOWN);check(g.selected==1,"Wheel advances one recipe")
 tap(KEY_A);check(g.selected==0,"A goes back")
 use(g.CENTER,MOUSE_BUTTON_RIGHT);check(g.rations,"RMB opens food inventory")
 tap(KEY_R);check(not g.rations,"R returns to cookbook")
 g.selected=0
 use()
 check(g.practice and g.step==g.Step.CRACK,"Start practice with mouse")
 if g.step!=g.Step.CRACK:quit(1);return
 for i in 6:tap(KEY_SPACE)
 for i in 7:use()
 use(g.CENTER,MOUSE_BUTTON_RIGHT)
 check(g.step==g.Step.STIR,"Crack and season")
 var shot:=OS.get_environment("EGREGORE_ACTIVITY_SHOT")
 if shot!="" and DisplayServer.get_name()!="headless":
  await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_jpg(shot,.95)
 click(MOUSE_BUTTON_LEFT,g.CENTER+Vector2.RIGHT*66)
 for i in 100:
  move(g.CENTER+Vector2.from_angle(i*.10)*66)
  g._process(1./60)
 click(MOUSE_BUTTON_LEFT,g.CENTER,false)
 check(g.level>8 and g.step==g.Step.STIR,"Mouse circles stir continuously")
 key(KEY_D,true)
 for i in 400:
  if g.step!=g.Step.STIR:break
  g._process(1./60)
 key(KEY_D,false)
 check(g.step==g.Step.POUR,"Hold D to finish stirring")
 click(MOUSE_BUTTON_LEFT,g.CENTER)
 for i in 158:g._process(1./60)
 click(MOUSE_BUTTON_LEFT,g.CENTER,false)
 for i in 16:g._process(1./60)
 tap(KEY_A);check(g.heat==0,"Lower heat")
 use(g.CENTER,MOUSE_BUTTON_WHEEL_DOWN);check(g.heat==1,"Raise heat")
 for side in 2:
  for i in 210:g._process(1./60)
  use()
 check(g.step==g.Step.CUT,"Pour and turn")
 for x in [-78,-26,26,78]:use(g.CENTER+Vector2(x,0))
 check(g.step==g.Step.PLATE,"Cut at pointer position")
 if g.step==g.Step.PLATE:
  for item in g.recipe.items:use(g.CENTER+g.garnish_target())
 check(g.step==g.Step.RESULT and g.score.size()==7,"Complete all seven steps")
 use()
 check(not g.visible and h.walker.walking,"Back on deck")
 var map=h.desktop_input
 for group in 2:
  var keys:Array=map.defaults(group)
  for code in keys:check(keys.count(code)==1,"No duplicate defaults in group "+str(group))
 check(map.caption(0,6)=="E" and map.caption(0,18)=="F","Interaction and melee defaults")
 check(map.caption(1,12)=="W" and map.caption(1,13)=="S","Accessible flight keys")
 # Route real movement keys in both seats, then use the same keys in a panel.
 key(KEY_W,true);key(KEY_A,true);key(KEY_SPACE,true)
 var flight:Dictionary=h.helm_sample(.4,false)
 var wing:Array=h.fighter.controls(.4)
 check(flight.thrust>0 and flight.translate.x<0 and flight.translate.y>0 and flight.axes.is_zero_approx(),"W thrusts, A strafes, Space lifts")
 check(wing[0]<0 and wing[1]>0 and wing[5]>0,"Fighter uses the same flight keys")
 key(KEY_W,false);key(KEY_A,false);key(KEY_SPACE,false)
 key(KEY_S,true)
 check(h.helm_sample(.1,false).brake and h.fighter.controls(.1)[6]==1,"S brakes in both seats")
 key(KEY_S,false)
 h.walker.sit()
 h.instruments.open("Power")
 tap(KEY_S)
 check(h.instruments.cursor==1,"S moves down one row in the power panel")
 tap(KEY_W)
 check(h.instruments.cursor==0,"W returns to the first row")
 h.instruments.clear();h.walker.stand(Vector3.ZERO)
 var old:=ConfigFile.new()
 old.set_value("bindings","0",map.OLD_KEYS[0]);old.set_value("bindings","1",map.OLD_KEYS[1])
 old.save(map.FILE)
 var migrated=load("res://title/bindings.gd").new()
 check(migrated.slots==map.slots,"Untouched keys migrate")
 var custom:Array=map.OLD_KEYS[0].duplicate()
 custom[6]=KEY_U;old.set_value("bindings","0",custom);old.save(map.FILE)
 check(load("res://title/bindings.gd").new().slots[0]==custom,"Custom bindings survive migration")
 print("PC ACTIVITIES ", "PASS" if errors.is_empty() else errors)
 h.queue_free();await process_frame;await process_frame
 quit(0 if errors.is_empty() else 1)
