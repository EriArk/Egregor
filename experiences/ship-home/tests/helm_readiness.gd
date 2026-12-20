# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run in an isolated profile, both with and without standalone bindings.
const Orders=preload("res://scripts/helm_orders.gd")
const L=preload("res://scripts/game_language.gd")
var h
var f
var a
var hud
var errors:Array[String]=[]
var count:=0

func check(ok:bool,reason:String)->void:
 count+=1
 if not ok:errors.append(reason);push_error(reason)

func key(code:int,shift:=false)->void:
 for down in [true,false]:
  var e:=InputEventKey.new()
  e.keycode=code;e.physical_keycode=code;e.shift_pressed=shift;e.pressed=down
  root.push_input(e,true)

func pad(code:int,pressed:bool)->void:
 var e:=InputEventJoypadButton.new()
 e.button_index=code;e.pressed=pressed;root.push_input(e,true)

func gamepad_jump()->void:
 pad(JOY_BUTTON_LEFT_SHOULDER,true)
 pad(JOY_BUTTON_BACK,true);pad(JOY_BUTTON_BACK,false)
 pad(JOY_BUTTON_LEFT_SHOULDER,false)

func drive_row(action:String)->int:
 var rows:Array=hud.rows()
 for i in rows.size():
  if rows[i][2]==action:return i
 return -1

func refused(action:String,reason:String)->void:
 var label:=action+" · "+reason
 var fuel:float=a.fuel
 check(a.blocker(action)==reason,"Authoritative blocker "+label)
 var row:=drive_row(action)
 check(row>=0 and hud.rows()[row][1]==reason,"Checklist "+label)
 if action!="boost":check(Orders.drive(hud,action=="jump").contains(reason),"Glass "+label)
 hud.cursor=row;hud.activate()
 check(a.reply==reason and a.fuel==fuel and a.charge==0 and not a.cruise and a.boost==0,"Execution "+label)

func _initialize()->void:run.call_deferred()

func run()->void:
 if OS.has_environment("TRAINEROS_SDK_ENDPOINT"):
  push_error("Use an isolated profile without a host");quit(1);return
 L._code="en";L._catalogs.clear()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://helm-readiness-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 f=h.flight;a=f.avionics;hud=h.instruments
 f.reset(0);h.walker.sit()
 for i in 6:await physics_frame
 h.training.dismiss_intro()
 var keys=h.desktop_input
 var original:Array=[]
 if keys:
  original=keys.slots.duplicate(true)
  keys.slots[1][15]=KEY_L;keys.slots[1][16]=KEY_K;keys.slots[1][17]=KEY_U
  keys.slots[3][1]=JOY_BUTTON_Y;keys.slots[3][3]=JOY_BUTTON_B
  keys.apply()
 h.prompts.gamepad=true
 for profile in ["xbox","playstation","steam","nintendo","generic"]:
  h.prompts.family=profile
  var chord:String=h.prompts.button_name(JOY_BUTTON_LEFT_SHOULDER)+" + "+h.prompts.button_name(JOY_BUTTON_BACK)
  check(hud.shortcut("jump")==chord and hud.shortcut("land")==h.prompts.button_name(JOY_BUTTON_Y if keys else JOY_BUTTON_B),profile+" physical buttons")
  check(hud.next_action().contains(Orders.stand(hud)),profile+" hold to stand")
 h.prompts.gamepad=false;h.prompts.touch=true
 check(hud.shortcut("jump").begins_with("Left dial") and not hud.next_action().contains("Esc"),"Touch actions")
 h.prompts.touch=false
 var devices=a.world.devices
 var board:String=devices.fitted["shift-core"]
 devices.fitted["shift-core"]=""
 check(hud.next_action().contains(devices.launch_blocker()),"Launch interlock")
 f.interact()
 check(f.mode==f.Mode.BERTH and a.reply==devices.launch_blocker(),"Missing core prevents launch")
 devices.fitted["shift-core"]=board
 check(hud.next_action().contains("L  Launch" if keys else "Enter  Launch"),"Launch shortcut")
 key(KEY_L if keys else KEY_ENTER)
 check(f.mode==f.Mode.DEPARTING and hud.next_action()=="Launching","Configured pilot action")
 f.mode=f.Mode.FLYING;f.location=a.ORIGINS[a.sector]+Vector3(0,300,2500)
 f.local_air=0.;f.guidance.simple=false;a.clear_course();a.reply_time=0
 check(hud.next_action().begins_with("K  " if keys else "M  "),"Cruise shortcut")
 key(KEY_K if keys else KEY_M)
 check(a.cruise and hud.next_action().ends_with("Exit cruise"),"Cruise on")
 a.airlock_busy=true
 key(KEY_K if keys else KEY_M)
 check(not a.cruise,"Exit even with a new interlock")
 hud.open("Drive")
 for action in ["cruise","jump","boost"]:refused(action,"Recover the spacewalker first")
 a.airlock_busy=false;a.plant.deployed=true
 refused("jump","Recover the fighter first")
 a.plant.deployed=false
 refused("jump","Plot a route first")
 a.plot();a.reply_time=0
 var course:=Basis.looking_at(a.jump_axis(),Vector3.UP)
 f.attitude=course*Basis(Vector3.UP,.6)
 refused("jump","Align with the course diamond")
 f.attitude=course;f.local_air=.2
 refused("jump","Clear the local mass shadow")
 f.local_air=0.;a.raid.cooldown=1.2
 refused("jump","Drive cooling  ·  2 s")
 a.raid.cooldown=0.;devices.fitted["shift-core"]=""
 refused("jump",devices.launch_blocker());devices.fitted["shift-core"]=board
 a.engine=0.;refused("boost","Recharge engines");a.engine=100.
 a.enabled[0]=false;refused("cruise","Power thrusters");a.enabled[0]=true
 a.enabled[4]=false;a.deployed=true;a.fuel=.5
 refused("cruise","Power shift drive")
 check(a.drive_blockers("jump")==PackedStringArray(["Power shift drive","Stow hardpoints","Refuel · need 22"]),"All active causes")
 a.enabled[4]=true;refused("jump","Stow hardpoints");a.deployed=false
 refused("cruise","Refuel · need 1")
 a.fuel=a.JUMP_COST-.01;refused("jump","Refuel · need 22")
 hud.cursor=drive_row("jump");hud.shown_drive_rows=hud.rows()
 a.fuel=a.JUMP_COST
 hud.activate()
 check(a.charge==0 and a.boost==0,"Stale action refused")
 hud.shown_drive_rows=hud.rows();hud.activate()
 check(a.charge>0 and a.fuel==a.JUMP_COST,"Authorized jump at exact cost")
 hud.shown_drive_rows=hud.rows();hud.cursor=drive_row("jump")
 a.airlock_busy=true
 check(hud.rows()[drive_row("jump")][0]=="Cancel charge" and a.blocker("jump")=="","Active charge remains cancellable")
 check(hud.cursor!=drive_row("jump"),"A new interlock moved the cancellation row")
 hud.activate()
 check(a.charge==0 and a.fuel==a.JUMP_COST,"Checklist cancels without burning")
 a.airlock_busy=false;hud.open("")
 var jump_key:=KEY_U if keys else KEY_M
 check(hud.next_action().begins_with("U  Jump" if keys else "Shift+M  Jump"),"Jump shortcut")
 key(jump_key,not keys)
 check(a.charge>0 and hud.next_action().contains("Cancel charge"),"Configured jump")
 a.advance(.1)
 check(a.charge>0 and a.fuel==a.JUMP_COST,"No early burn")
 gamepad_jump()
 check(a.charge==0 and a.fuel==a.JUMP_COST,"Controller chord cancels")
 gamepad_jump()
 check(a.charge>0,"Controller chord starts")
 f.attitude=course*Basis(Vector3.UP,.6);a.advance(.05)
 check(a.charge==0 and a.reply=="Alignment lost" and a.fuel==a.JUMP_COST,"Lost alignment cancels")
 f.attitude=course
 for locale in L.LANGS:
  L._code=locale;L._catalogs.clear()
  var region:String=a.SECTORS[a.route]
  check(hud.next_action().ends_with(" · "+region) and hud.next_action().contains(Orders.t("Jump")),locale+" route")
  check(Orders.feedback("Arrived · "+region)==Orders.t("Arrived")+" · "+region,locale+" arrival")
  check(locale=="en" or Orders.feedback("Refuel · need 22")!="Refuel · need 22",locale+" fuel")
  check(a.blocker("jump")=="" and f.guidance.action(f)=="",locale+" simulation state unchanged")
 a.jump()
 for i in 120:
  if a.transit>0:break
  a.advance(.05)
 check(a.transit>0 and a.charge==0 and a.fuel==0,"Burn once on ignition")
 a.jump()
 check(a.reply=="Shift in transit" and a.fuel==0 and hud.next_action().contains(Orders.t(a.shift_phase())),"Transit locks further ignition")
 if keys:keys.slots=original;keys.apply()
 h.queue_free();await process_frame
 print("HELM READINESS ",count," checks: ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
