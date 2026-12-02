# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Sticks:=preload("res://scripts/stick_travel.gd")
var failures:=PackedStringArray()
func check(ok:bool,why:String) -> void:
 if not ok:failures.append(why);push_error(why)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://test-stick-home-"+str(Time.get_ticks_usec());home._load_profile("test")
 var path:="user://test-stick-"+str(Time.get_ticks_usec())+".cfg"
 home.walker.sticks=Sticks.new(path)
 home._pause(true);home.menu.build("travel")
 var left:HSlider=home.menu.items[0];left.value=60
 var local:=Sticks.new(path)
 var held:=Vector2(.6,0)
 check(local.stable_left(held,0,false,0)==held,"Held sample")
 check(local.stable_left(Vector2.ZERO,0,true,16000)==held,"Single neutral report filtered")
 check(local.stable_left(Vector2.ZERO,0,true,32000)==Vector2.ZERO,"Genuine release takes effect")
 local.stable_left(held,0,false,40000)
 check(local.stable_left(-held,0,true,45000)==-held,"Immediate reversal")
 check(local.stable_left(Vector2.ZERO,-1,false,46000)==Vector2.ZERO,"Disconnect clears previous input")
 check(local.left==60 and local.right==100,"Left range persists independently of right")
 for v:Vector2 in [Vector2(.12,0),Vector2(.39,0),Vector2(.6,0),Vector2(.36,.48),Vector2(.9,0)]:
  Input.action_press("walk_right",v.x);Input.action_press("walk_back",v.y)
  var result:=local.calibrate(v,false,.18) if not Input.get_connected_joypads().is_empty() else local.move_stick()
  var expected:=clampf((v.length()-.18)/(.60-.18),0,1)
  check(result.is_equal_approx(v.normalized()*expected),"Physical stick "+str(v)+" -> "+str(result))
 Input.action_release("walk_right");Input.action_release("walk_back")
 home._pause(false);home.walker.sit();home.prompts.gamepad=true;home.instruments.update_legend(false)
 check(not home.instruments.legend.visible and "Launch" in home.instruments.next_action(),"Normal helm hints")
 home.instruments.update_legend(true)
 check("Reverse" in home.instruments.legend.text and "Lock" in home.instruments.legend.text,"Modifier hints")
 home.instruments.open("Chart");home.instruments.update_legend(false)
 check(not home.instruments.legend.visible,"Atlas owns its controls")
 home.instruments.open("");home.instruments.full_guide=true;home.prompts.gamepad=false;home.instruments.update_legend(false)
 check("Shift+M" in home.instruments.legend.text,"Keyboard hints")
 DirAccess.remove_absolute(path);home.queue_free();await process_frame
 print("STICK TRAVEL: ","PASS" if failures.is_empty() else str(failures));quit(int(not failures.is_empty()))
