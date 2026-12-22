# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Real skin transforms, not an estimate from the visible end of an arm.
const Model=preload("res://scripts/companion_model.gd")
const Play=preload("res://scripts/companion_play.gd")
const Chain=preload("res://scripts/companion_chain.gd")
var fox:=Model.new()
var wheel:=Play.new()
var faults:={}
var grips:=0
var taps:=0
var dt:=1./60.
var worst:=0.
var longest:=0.
var tight:=0.
var movement:=0.

func _init():
 call_deferred("start")

func check(ok:bool,msg:String):
 if not ok and not faults.has(msg):
  faults[msg]=true;printerr("FAIL ",msg)

func cap(i:int)->Vector3:
 var end:=fox.rig.get_bone_pose((i+1)*fox.rig.JOINTS-1)
 return end*(Vector3.BACK*Chain.REST)

func tick():
 var old:=fox.rig.tips.duplicate()
 fox.animate(dt)
 for i in 4:
  var chain:=fox.rig.chains[i]
  var pad:=cap(i)
  check(pad.is_finite() and pad.distance_to(fox.rig.tips[i])<.0002,"end pad follows chain")
  longest=maxf(longest,chain.extent)
  check(pad.distance_to(chain.points[0])<=Chain.REACH+.001,"bounded reach")
  movement=maxf(movement,pad.distance_to(old[i]))
  for j in range(1,Chain.N):
   var v:=chain.points[j]-chain.points[j-1]
   var b:=chain.points[j+1]-chain.points[j]
   tight=maxf(tight,v.angle_to(b))
   check(v.length()>.001 and v.length()<.154,"joint spacing")

func test_handles():
 var rig:=fox.rig
 rig.deck=rig.NEST;rig.started=false
 for i in 4:tick()
 movement=0.
 for n in ceili(5.44/dt):
  wheel.advance(dt,true)
  wheel.use(dt,fox,.0)
  tick()
  if wheel.pressed and wheel.cap.position.y<=wheel.BUTTON.y-.033:
   check(cap(0).distance_to(wheel.cap.position)<.0002,"button contact")
   taps+=1
  if wheel.held:
   for i in 2:
    var handle:=wheel.gyro.basis.x*(-1. if i==0 else 1.)
    var pin:=wheel.gyro.position+handle*wheel.Gyro.GRIP
    var diff:=cap(i).distance_to(pin)
    worst=maxf(diff,worst)
    check(diff<.0002 and rig.gestures[i]>.999,"both handles held")
    check(rig.chains[i].axis.dot(-handle)>.975,"contact plane")
    check(rig.gestures[i+2]==0. and absf(rig.tips[i+2].y)<.0002,"rear pair supports weight")
   grips+=1
 check(grips>0 and taps>0,"engage and grip")
 check(longest<=Chain.REACH+.04 and tight<deg_to_rad(55.),"smooth arm bends throughout the grip")
 check(wheel.gyro.position.distance_to(wheel.SOCKET)<.0001 and not wheel.held,"gyro returned")
 wheel.reset()
 for n in ceili(2.41/dt):
  wheel.use(dt,fox,.0);tick()
 check(wheel.held,"interrupted while holding")
 var before:=wheel.elapsed
 wheel.use(dt,fox,3.51)
 check(wheel.elapsed>before,"closing a local visit cannot freeze a grip in progress")
 tick();wheel.release()
 for n in ceili(.51/dt):
  wheel.advance(dt,false);tick()
 check(wheel.gyro.position.distance_to(wheel.SOCKET)<.001 and not wheel.held and is_zero_approx(wheel.gyro.opal.emission_energy_multiplier),"stow immediately when called")
 check(movement<.21,"smooth release even when interrupted")
 print("grip ",grips," clicks ",taps," error ",worst," max length ",longest," max angle ",rad_to_deg(tight)," tip shift ",movement)

func test_targets():
 var arm:=fox.rig
 arm.deck=arm.FREE;arm.started=false;fox.lift=1.;fox.focus=Vector2.ZERO
 for n in ceili(.54/dt):tick()
 for i in 4:
  var p:=Vector3(-1.525 if i%2==0 else 1.525,1.482,1.147 if i<2 else -1.774)
  arm.contact=p
  for j in 18:
   fox.reach=(j+1)/18.
   tick()
  check(arm.chosen==i and cap(i).distance_to(p)<.001,"choose quadrant "+str(i))
  for j in 18:
   fox.reach=1.-(j+1)/18.
   tick()
  check(arm.chosen==-1,"release")
 arm.pointing=true;arm.contact=Vector3(-12.,2.,48.);fox.reach=1.
 tick()
 check(arm.chosen==0 and arm.chains[0].axis.dot((arm.contact-cap(0)).normalized())>.94,"indicate a distant location")
 fox.reach=0.;tick()
 # The same forward target can be shown to either side of the aisle.
 arm.contact=Vector3(.0,2.,8.)
 for i in 2:
  arm.audience=-1. if i==0 else 1.
  fox.reach=.16;tick()
  check(arm.chosen==i,"prefer the visible arm for a central bearing")
  arm.audience=-arm.audience
  fox.reach=1.;tick()
  check(arm.chosen==i,"keep the arm through the gesture")
  fox.reach=.0;tick()
 arm.pointing=false

func test_motion():
 var rig:=fox.rig
 rig.started=false;fox.lift=1.
 fox.rotation=Vector3.ZERO;fox.position=Vector3.ZERO
 var start_pose:=PackedVector3Array()
 var peak:=0.
 for n in 45:
  fox.position.z+=15.*dt
  tick()
  if n==44:start_pose=rig.tips.duplicate()
 for n in 18:
  tick()
  peak=maxf(peak,rig.tips[1].z-start_pose[1].z)
 check(peak>.5,"front limb coasts forward when braking")
 rig.started=false
 fox.position=Vector3.ZERO
 fox.lift=.0
 rig.slope=Vector3(.102,1.,-.112).normalized()
 for n in 41:
  tick()
 for i in 4:
  check(absf(cap(i).dot(rig.slope))<.001,"ground on a slope")
  check(rig.chains[i].axis.dot(-rig.slope)>.99,"seat flush to slope")
 rig.slope=Vector3.UP
 rig.started=false
 for n in 64:
  fox.rotation.y+=.047
  tick()
 for i in 4:
  check(rig.chains[i].extent<Chain.REACH+.04,"turn without overstretch")

func test_clearance():
 var wall:=StaticBody3D.new()
 var shape:=CollisionShape3D.new()
 var box:=BoxShape3D.new()
 box.size=Vector3(.1,6.,6.)
 shape.shape=box;wall.add_child(shape)
 root.add_child(wall)
 wall.position=Vector3(1.535,1.,.0)
 fox.rotation=Vector3.ZERO
 fox.rig.started=false;fox.lift=1.
 fox.rig.feelers.bind(1,RID())
 await physics_frame
 await physics_frame
 var found:=false
 for n in 98:
  tick()
  if n<5:continue
  var arm:=fox.rig.chains[3]
  if arm.wall.normal==Vector3.ZERO:continue
  found=true
  for j in range(3,19):
   check(arm.points[j].x+fox.rig.Sleeve.radius(j)<1.518,"wall clearance")
 check(found,"real obstacle sensed")
 wall.queue_free()

func start():
 root.add_child(fox);fox.build()
 root.add_child(wheel);wheel.build(1.)
 test_handles()
 test_targets()
 test_motion()
 await test_clearance()
 print("COMPANION LIMBS: ", "PASS" if faults.is_empty() else "FAIL")
 quit(0 if faults.is_empty() else 1)
