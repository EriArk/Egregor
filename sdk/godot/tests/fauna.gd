# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Web=preload("../fauna/food_web.gd")
const Gene=preload("../fauna/genome.gd")
const Habitat=preload("../fauna/habitat.gd")
var failures:=0
func check(ok:bool,why:String)->void:
 if not ok:
  failures+=1
  push_error(why)

func species(key:String)->Dictionary:
 return {"key":key,"rig":key,"pigment":Color.PURPLE,"light":Color.CYAN,
  "diet":"seed","basal":.5,"motion":.3,"cap":2}

func _initialize()->void:
 call_deferred("test")

# Compare poses WITHIN each action. Two static clips with different first
# frames can still pass a check that only looks at a change of state.
const CONTACTS:={
 "fox":["fpawL","fpawR","hpawL","hpawR"],"crow":["tarsusL","tarsusR"],
 "spider":["tarsus1L","tarsus1R","tarsus4L","tarsus4R"],
 "snake":["spine30"],"fish":["caudal2"]
}

func check_clips(kind:String,player:AnimationPlayer)->void:
 var actions:=["rest","move"]
 if kind in ["fox","crow"]:actions.append("feed")
 for action in actions:
  check(player.has_animation(action),kind+" missing "+action)
  if not player.has_animation(action):continue
  var clip:=player.get_animation(action)
  var motion:={}
  for track in clip.get_track_count():
   if clip.track_get_type(track)!=Animation.TYPE_POSITION_3D:continue
   var first:=clip.position_track_interpolate(track,0.)
   var span:=0.
   for j in range(1,32):
    span=maxf(span,first.distance_to(clip.position_track_interpolate(track,clip.length*j/32.)))
   if span>.002:motion[clip.track_get_path(track).get_subname(0)]=span
  check(not motion.is_empty(),kind+" is static during "+action)
  if action=="move":
   for part in CONTACTS[kind]:
    check(motion.get(part,0.)>.035,kind+" frozen "+part)
  if action=="feed":check(motion.get("head",0.)>.08,kind+" head stays still during feeding")

func test()->void:
 var lhs:={"arm":{"length":.8},"fin":true}
 var rhs:={"arm":{"length":1.2},"ears":2}
 check(Gene.inherit(lhs,rhs,.25).has("fin") and Gene.inherit(lhs,rhs,.75).has("ears"),"Matched parts")
 check(is_equal_approx(Gene.inherit(lhs,rhs,.25).arm.length,.9),"Continuous trait")
 var fox:=species("fox")
 var bird:=species("crow")
 check(Gene.create(fox,"a",0)==Gene.create(fox,"a",0),"Stable traits")
 check(Gene.create(fox,"a",0)!=Gene.create(fox,"a",1),"Individual variation")
 check(Web.population("a",[bird,fox],{"insects":50.},8).is_empty(),"Unsuitable food")
 for i in 128:
  var key:=str(i)
  var food:={"seed":float(i)/28.}
  var a:=Web.population(key,[fox,bird],food,3)
  check(a==Web.population(key,[bird,fox],food,3),"Order independent "+key)
  var sum:=0.
  for g in a:sum+=g.demand
  check(sum<=food.seed+.0001 and a.size()<=3,"No repeated energy "+key)
 var sites:Array[Vector3]=[Vector3.ZERO,Vector3.RIGHT*2.,Vector3.BACK*2.,Vector3.LEFT*2.]
 var web:=Web.new()
 for p in sites:web.add_food(p,"seed",.09)
 web.seed_population("d",[bird,fox],{"seed":4.},3)
 var meal:=web.choose(0,sites[1])
 check(meal!=web.choose(1,sites[1]),"One visitor per food")
 check(not web.feed(0,sites[3]),"No remote consumption")
 check(web.feed(0,sites[1]) and not web.feed(0,sites[1]),"Reserve and eat once")
 var depleted:float=web.patches[meal].stock
 var data:=web.sample(10.,0)
 web.grow(100.)
 web.resume(data,10.,0.)
 check(is_equal_approx(depleted,web.patches[meal].stock),"No free refresh")
 web.resume(data,1000.,0.)
 check(web.patches[meal].stock<=1. and web.patches[meal].stock>=depleted,"Coarse regeneration")
 for kind in Habitat.Animal.BODIES:
  var area:=Habitat.new()
  root.add_child(area)
  area.populate("test",[species(kind)],"seed",2.,sites,2,.16)
  var actor=area.animals[0]
  var rig:Skeleton3D=actor.rig
  check_clips(kind,actor.gait)
  var before:=rig.get_bone_pose(1)
  var surface:MeshInstance3D=rig.get_node("Surface")
  check(surface.mesh==area.animals[1].rig.get_node("Surface").mesh,"Shared geometry")
  check(rig.get_bone_count()==surface.skin.get_bind_count() and rig.get_bone_count()>=20,"Bind count")
  for j in 420:
   area.step(1./30.,Vector3.ONE*14.,false)
   if j==28:check(not before.is_equal_approx(rig.get_bone_pose(1)),"Pose changes "+kind)
   for k in rig.get_bone_count():
    if not rig.get_bone_pose(k).is_finite():check(false,"Invalid pose "+kind);break
  check(area.food.meals>0,"Feeding "+kind)
  area.step(.1,actor.position,true)
  check(actor.behavior=="Fleeing","Flee "+kind)
  area.free()
 print("SDK WILDLIFE ", "PASS" if failures==0 else str(failures))
 quit(int(failures!=0))
