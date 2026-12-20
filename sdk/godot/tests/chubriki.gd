# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## godot --headless --path sdk/godot --script tests/chubriki.gd
const Citizen=preload("../chubriki/citizen.gd")
const Id=Citizen.Identity
var failures:Array[String]=[]
var groups:={}
var samples:=0

func check(condition:bool,message:String) -> void:
 if not condition and message not in failures:failures.append(message)

func _initialize() -> void:run.call_deferred()

func record(name:String,value:Variant) -> void:
 if not groups.has(name):groups[name]={}
 groups[name][value]=true

func population() -> void:
 var pool:=[]
 var keys:=[]
 for i in 512:
  var id:="plaza/%04d"%i
  var model:String=Id.ROLES.keys()[i%Id.ROLES.size()]
  var role:String=["","resident","botany","scholar","fitter","courier","attendant","kitchen","traveller"][i%9]
  var person:=Id.describe(id,model,Color.TRANSPARENT,role)
  keys.append([id,model,role])
  pool.append(person)
  for part in ["face","hair","hat","coat","bottom","shoe","accessory","eyes","skin","beard","glasses","prop"]:
   record(part,person[part])
  record("hair/face/coat",[person.hair,person.face,person.coat])
  record("geometry",[person.hair,person.face,person.hat,person.coat,person.bottom,person.shoe,person.accessory,person.glasses])
  check(person.coat in Citizen.GARMENTS and person.bottom in Citizen.GARMENTS and "shoe_"+person.shoe in Citizen.GARMENTS,"Missing garment")
  check(person.accessory=="none" or person.accessory in Citizen.GARMENTS,"Missing personal item")
  check("hands_"+person.prop in Citizen.GARMENTS and person.prop in Citizen.MOTION,"Held object and motion must agree")
  check(person.hair in Citizen.Portrait.STYLES and person.face in Citizen.Portrait.FACES,"Missing head or hair")
  check(person.hat=="none" or person.hat in Citizen.Portrait.HATS,"Unknown headpiece")
 for i in range(pool.size()-1,-1,-1):
  var row:Array=keys[i]
  var person:=Id.describe(row[0],row[1],Color.TRANSPARENT,row[2])
  check(person==pool[i],"Spawn order or other citizens changed "+row[0])
  var shift:=Id.describe(row[0],row[1],Color.PURPLE,row[2])
  check(shift.main==Color.PURPLE,"Staff uniform lost")
  shift.main=person.main
  check(shift==person,"A uniform change must not alter the face or clothing pattern")
 var required:={"face":3,"hair":5,"hat":7,"coat":4,"bottom":3,"shoe":3,"accessory":5,
   "skin":8,"eyes":2,"beard":2,"glasses":2,"prop":3,"hair/face/coat":45,"geometry":400}
 for field in required:
  check(groups[field].size()>=required[field],"Insufficient combinations for "+field)
 var totals:={}
 for field:String in groups:totals[field]=groups[field].size()
 print("Generated ",pool.size()," residents. Distinct parts or combinations: ",totals)

func measure(body:Citizen,clip:String,phase:float) -> void:
 var player:=body.player
 player.play(clip)
 player.seek(player.current_animation_length*phase,true)
 var rig:=body.rig
 rig.force_update_all_bone_transforms()
 for j in rig.get_bone_count():
  var tr:=rig.get_bone_global_pose(j)
  check(tr.is_finite() and tr.origin.length()<1.1,"Rig out of bounds in "+clip)
  check(absf(tr.basis.determinant()-1.)<.001,"Rest scale changed in "+clip)
 if body.hold=="sprout" and clip in ["Idle","Walk","Wave"]:
  var chest:=rig.get_bone_global_pose(2).affine_inverse()
  for s in [-1.,1.]:
   var hand:Vector3=chest*rig.get_bone_global_pose(12 if s>0 else 15).origin
   check(hand.distance_to(Vector3(s*.101,-.061,.158))<.003,"Both hands on flowerpot in "+clip)
 if clip.ends_with("_Carry") and body.basket:
  for s in [-1.,1.]:
   var hand:Vector3=rig.get_bone_global_pose(2).affine_inverse()*rig.get_bone_global_pose(12 if s>0 else 15).origin
   check(hand.distance_to(Vector3(.177*s,-.064,.172))<.003,"Tray stays between hands in "+clip)
 samples+=1

func outfit(id:String,model:String,role:="",on_board:=false) -> Citizen:
 var actor:=Citizen.new()
 root.add_child(actor)
 actor.build(id,model,Color.TRANSPARENT,1.,role,on_board)
 actor.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 check(actor.rig.get_bone_count()==Citizen.Rig.JOINTS.size(),"Shared rig missing joints")
 for name in ["Idle","Walk","Wave","PickUp","SitDown","StandUp","Idle_Carry","Walk_Carry"]:
  check(actor.player.has_animation(name),"Missing "+name)
  for f in 19:measure(actor,name,f/18.)
 return actor

func run():
 population()
 for data in [[Id.FLORIST,"Casual_Female","sprout","straw","garden"],[Id.SELLA,"Kimono_Female","ticket","band","purser"],[Id.TRAVELLER,"OldClassy_Male","case","top","tweed"]]:
  var standing:=outfit(data[0],data[1])
  var seated:=outfit(data[0],data[1],"",true)
  check(standing.look==seated.look and standing.hold==data[2] and seated.hold=="none","Take a seat without losing identity")
  check(standing.look.hat==data[3] and standing.look.coat==data[4],"Lost an anchor silhouette")
  var coat=standing.rig.get_node(standing.look.coat)
  var other=seated.rig.get_node(seated.look.coat)
  check(coat.mesh==other.mesh and coat.material_override!=other.material_override,"Share immutable parts, never mutable dyes")
  standing.speak(1.5)
  standing._process(.1)
  check(standing.talking>1. and seated.talking==0.,"One speaker cannot move another face")
  standing.free();seated.free()
 var courier:=outfit("atoll/Nila","Casual_Female","courier")
 check(courier.basket!=null and not courier.basket.visible,"Only the courier gets the empty route attachment")
 courier.free()
 for message in failures:push_error(message)
 if failures.is_empty():print("PASS: stable appearance, variation, seated identity, grips and ",samples," sampled poses")
 quit(int(not failures.is_empty()))
