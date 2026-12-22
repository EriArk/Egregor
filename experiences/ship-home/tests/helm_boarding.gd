# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise a physical approach, the reversible handoff and a late crew packet.
## SHIP_TEST_DESCRIPTOR adds checks on the actual skinned pilot and hands.
const Wait=preload("helm_wait.gd")
var errors:Array[String]=[]
var home
var walker:ShipWalker
var path
var descriptor:Dictionary={}

func check(condition:bool,message:String)->void:
 if not condition:errors.append(message);push_error(message)

func _initialize()->void:run.call_deferred()

func frames(count:int)->void:
 for i in count:await physics_frame

func at(t:float)->void:
 for i in 170:
  if not path.active or (path.t>=t if path.boarding else path.t<=t):return
  await physics_frame
 check(false,"Missed boarding phase "+str(t))

func palm(side:String)->Vector3:
 var pose=walker.pose
 var wrist:=pose.point(pose.bones["hand."+side])
 return walker.skeleton.to_global(wrist.lerp(pose.point(pose.bones["middle.01."+side]),.76))

func run()->void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.appearance_changed.disconnect(home._appearance)
 home.avatar_client.disconnect_host()
 home.store.directory="user://boarding-"+str(Time.get_ticks_usec())
 home._load_profile("test");home._pause(false)
 walker=home.walker;path=walker.helm_transfer
 var file:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if file:
  descriptor=JSON.parse_string(FileAccess.get_file_as_string(file))
  check(walker.install_avatar(descriptor,"test"),"Bind the SDK pilot")
 var art=home.art
 var f=home.flight
 var chair=art.chair
 var deck:Transform3D=art.helm_root.global_transform
 var approach:=Vector3(0,.06,-2.4)
 walker.position=approach;await frames(12)
 # Both crew stations can be present without being swept by the chair.
 var stations:=[home.crew._build(0),home.crew._build(1)]
 for station in stations:station.position.y=0.
 await frames(3)
 home._interact();check(path.active,"Take a step towards the handle")
 home._interact();check(path.active and path.boarding,"A repeated action is inert")
 await at(.20)
 if walker.skeleton:
  check(palm("L" if path.side>0 else "R").distance_to(chair.handle.to_global(Vector3(path.side*.094,0,0)))<.025,"Palm follows the moving rear handle")
 var paused_at:float=path.t
 home._pause(true);await frames(5)
 check(path.t==paused_at,"Pause freezes seat and pilot")
 home._pause(false);path.cancel();await Wait.settle(walker)
 check(not walker.seated and walker.camera.current and walker.collision_mask==3 and walker.can_explore(),"Back before commitment returns control on deck")
 check(chair.rail.position.is_zero_approx() and chair.pivot.rotation.is_zero_approx(),"Empty chair returns to both stops")
 home.arrival_menu=f.berth
 home._interact();await at(.54)
 check(not home.dock.visible and not walker.seated and not walker.can_explore(),"No dock or accidental helm action before lock")
 check(absf(chair.pivot.rotation.y)>deg_to_rad(60.) and chair.rail.position.z>.30,"Seat slides and turns")
 check(chair.hinges[path.side].rotation.x>1. and chair.hinges[-path.side].rotation.x==0.,"Only the entry arm lifts")
 check(art.helm_root.global_transform.is_equal_approx(deck),"No motion of the flight deck")
 var b=home.crew.bridge
 var packet=b.activity.capture(home,0.)
 check(b.Activity.valid(packet) and b.Activity.helm_move(packet),"A mid-turn packet fits the shared activity record")
 await at(.648)
 check(chair.pivot.position.y<-.012,"Spring takes the weight")
 if walker.skeleton:
  var hip:=walker.skeleton.to_global(walker.pose.point(walker.pose.bones.pelvis))
  check(hip.distance_to(chair.pivot.to_global(chair.HIP))<.012,"Pelvis settles against the cushion")
 await Wait.settle(walker)
 check(walker.seated and home.dock.visible and walker.pilot_camera.current,"Pending dock opens after handoff")
 if walker.skeleton:
  check(palm("L").distance_to(art.left_grip.global_position)<.016 and palm("R").distance_to(art.right_grip.global_position)<.016,"Both hands take the controls")
 home._dock_action("back")
 await frames(12)
 var dim:float=home.instruments.pilot_dim
 check(home._leave_pilot(),"Start to stand")
 await at(.78)
 check(home.instruments.pilot_dim<dim,"Helm lighting recovers while rising")
 var blocker=art.box(home,Vector3(path.side*.36,.64,-2.52),Vector3(.3,1.18,.26),art.TRIM,true)
 await Wait.settle(walker)
 check(walker.seated and walker.pilot_camera.current and walker.collision_layer==0,"An occupied step reverses to the helm")
 check(home._leave_pilot() and path.side==-1,"Use the other side")
 await Wait.settle(walker)
 check(walker.position.x<-.1 and walker.collision_layer==4 and walker.can_explore(),"Feet and collision return together on the open side")
 blocker.queue_free()
 for station in stations:station.queue_free()
 await frames(3)
 walker.position=approach;await frames(12)
 f.mode=f.Mode.FLYING
 f.location=f.landing_point(0)+Vector3(0,100,260)
 f.velocity=Vector3.ZERO;f.throttle=0.
 home._interact()
 for action in ["pilot_fire","pilot_thrust","pilot_pitch_down"]:Input.action_press(action)
 await Wait.settle(walker);await frames(6)
 check(walker.seated and walker.last_axes.is_zero_approx() and f.throttle==0. and home.wait_neutral,"Held walk, fire and drive inputs cannot command the helm")
 for action in ["pilot_fire","pilot_thrust","pilot_pitch_down"]:Input.action_release(action)
 await frames(4)
 check(not home.wait_neutral and not home.boarding_keys,"Releasing the controls ends the neutral gate")
 f.reset(0)
 home._leave_pilot();await Wait.settle(walker)
 await remote(packet)
 # The physical path is the same in reverse. Run twenty accelerated cycles
 # at coarse timesteps as well, to exercise skipped thresholds on a slow frame.
 for i in 20:
  if i==10:walker.anonymous()
  var side:=1 if i%2==0 else -1
  walker.position=Vector3(side*.52,.03,-2.8)
  for boarding in [true,false]:
   check(path.begin(walker) and path.side==side,"Choose nearest clear side in cycle "+str(i))
   for tick in 16:
    if path.active:path.advance(walker,.17)
   check(not path.active and walker.seated==boarding,"Complete cycle "+str(i))
 check(walker.guest_forearms.is_empty() and walker.guest_shins.is_empty(),"Guest limbs do not accumulate")
 walker.position=approach;home._interact();await at(.4)
 home._load_profile("replacement")
 check(not path.active and not walker.stationary and not walker.seated and walker.camera.current and walker.collision_mask==3,"Profile replacement releases the seat and camera")
 home.queue_free();await process_frame
 print("HELM BOARDING: ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))

func remote(packet:Array)->void:
 var visitors=home.crew.bridge.visitors
 var peer:="test-captain"
 visitors._spawn(peer,false)
 var actor=visitors.actors[peer]
 if descriptor.has("recipe"):
  visitors.details[peer]={"recipe":descriptor.recipe}
  visitors.pending=peer;visitors.tag="test-helm"
  visitors._resolved("test-helm",descriptor)
  check(actor.body!=null,"Resolve crew test model")
 visitors._move_helm(actor,packet,.05)
 visitors._animate(actor,0,0.,.05,false,packet)
 check(absf(home.art.chair.pivot.rotation.y)>1. and not walker.stationary,"The guest sees a moving chair without losing control")
 if actor.body:
  var hip:Vector3=actor.rig.to_global(actor.helm.point(actor.helm.bones.pelvis))
  check(hip.distance_to(home.art.chair.pivot.global_position)<1.,"The captain's remote skeleton follows the moving mount")
 visitors._drop(peer)
 check(home.art.chair.pivot.rotation.is_zero_approx() and home.art.chair.rail.position.is_zero_approx(),"Interrupted guest presentation releases both stops")
 await process_frame
