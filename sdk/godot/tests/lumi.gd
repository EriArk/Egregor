# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Lumi=preload("../lumi/citizen.gd")
var failures:Array[String]=[]
var worst:=0.
var mesh_count:=0

func _initialize()->void:run.call_deferred()

func check(ok:bool,why:String)->void:
 if not ok and not failures.has(why):failures.append(why)

func actor(lineage:int,work:int,key:String)->Lumi:
 var l:=Lumi.new()
 root.add_child(l)
 check(l.configure(lineage,work,key),"Configure actor")
 return l

func fit(l:Lumi,work:int)->void:
 var skin:=l.head.skin
 var before:=l.get_child_count()
 check(l.dress(work) and l.instrument.work==work,"Replace complete uniform")
 check(l.head.skin==skin and l.get_child_count()<=before+1,"Keep individual and replace tool")
 var mesh:=l.outfit.mesh
 check(mesh.get_surface_count()==1,"Single skin surface")
 var arrays:=mesh.surface_get_arrays(0)
 var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
 var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
 check(vertices.size()*4==weights.size() and weights.size()==bones.size(),"Skin attributes")
 for i in vertices.size():
  var k:=i*4
  if not vertices[i].is_finite() or bones[k]>=l.rig.get_bone_count() or bones[k+1]>=l.rig.get_bone_count() or absf(weights[k]+weights[k+1]-1.)>.0001:
   check(false,"Invalid vertex or weights")
   break
 mesh_count+=1
 l.position=Vector3(7.,.18,-4.)
 l.rotation.y=2.03
 l.attend(l.to_global(Vector3(.8,1.,1.3)))
 l.equip(true)
 for frame in 60:
  l.step(1./60.,1.35 if frame>=28 else 0.)
  if frame<23:continue
  for i in 2:
   var hand:int=l.ik.bones["hand.L" if i else "hand.R"]
   var pose:=l.rig.get_bone_global_pose(hand)
   var distance:float=(pose*(Vector3.UP*.047)).distance_to(l.instrument.transform*l.instrument.handles[i])
   worst=maxf(worst,distance)
   check(distance<.035,"Hand off grip on job %d"%work)
 check(l.focus.x>.4 and l.focus.y>0.,"Look toward visitor in local space")
 check(l.instrument.visible and l.head.transform.is_finite(),"Hold tool while walking")
 if work==0:
  var towards:=l.instrument.to_local(l.watch)
  check(absf(l.instrument.aim-atan2(towards.x,towards.z))<.01,"Compass bearing")
 l.react("welcome")
 for j in 16:l.step(1./60.)
 if work==0:
  check(l.wave_weight>.99 and l.instrument.position.x<-.05,"Navigator can greet with free hand")
 else:
  check(l.nod>0. and l.wave_weight==0.,"Do not drop a parcel or beacon")
 l.react("neutral")
 if work==2:check(l.instrument.lamp.light_energy>0. and not l.instrument.lamp.shadow_enabled,"Local light")
 for i in l.rig.get_bone_count():check(l.rig.get_bone_global_pose(i).is_finite(),"Finite joints")
 l.equip(false);l.attend()
 for i in 35:l.step(1./60.)
 check(not l.instrument.visible and l.focus.length()<.025,"Stow and release attention")
 var twin:=actor(l.branch,work,"neighbour")
 check(twin.outfit.mesh==l.outfit.mesh and l.head.skin!=twin.head.skin,"Share geometry, isolate expression")
 check(l.head.moving[0].mesh==twin.head.moving[0].mesh and l.instrument.case.mesh==twin.instrument.case.mesh,"Reuse crest and instrument")
 twin.free()

func run()->void:
 var bad:=Lumi.new()
 root.add_child(bad)
 check(not bad.configure(3,0) and not bad.configure(0,-1),"Reject bad lineage and job")
 bad.free()
 for i in 3:
  var l:=actor(i,i,"local")
  check(not l.configure(0,0) and not l.dress(3),"Reject rebinding and invalid clothing")
  check(l.rig.get_bone_count()==22 and l.motion.ready_to_animate,"SDK motion")
  var start:=l.head.moving[0].transform
  for work in 3:fit(l,work)
  check(not start.is_equal_approx(l.head.moving[0].transform),"Mobile ornament")
  l.react("welcome");l.say(.7)
  for j in 19:l.step(1./60.)
  check(l.wave_weight>.95 and l.mood.x>.9 and l.speech>0.,"Free hand greeting")
  l.equip(true);l.react("discover")
  for j in 26:l.step(1./60.)
  check(l.mood.y>.9 and l.wave_weight==0.,"Discover and keep a two-hand grip")
  l.react("startled")
  l.next_blink=.005
  for j in 5:l.step(1./60.)
  check(l.eyelids>.95 and l.mood.z>.5,"Blink and caution")
  l.floor_contact(Vector3.ZERO)
  check(not l.ground.visible,"Hide contact off the ground")
  l.free()
 var caller:=actor(2,2,"bell")
 var reply:=actor(2,2,"echo")
 caller.signal_light(Lumi.Phrase.CALL)
 reply.signal_light(Lumi.Phrase.REPLY)
 for i in 80:
  caller.step(1./60.);reply.step(1./60.)
  if i==15:check(caller.pulse==0. and reply.pulse>.9,"Short and sustained marks")
  if i==50:check(caller.pulse>.9 and reply.pulse==0.,"Answer reverses rhythm")
 check(caller.phrase==-1 and reply.phrase==-1 and caller.pulse==0.,"Pulses end")
 check(Lumi.wardrobe.size()==9 and mesh_count==9,"Bounded wardrobe cache")
 caller.free();reply.free()
 print("Lumi: ",mesh_count," looks, maximum palm drift ",snappedf(worst*1000.,.1)," mm")
 for failure in failures:push_error(failure)
 if failures.is_empty():print("Lumi: PASS")
 quit(0 if failures.is_empty() else 1)
