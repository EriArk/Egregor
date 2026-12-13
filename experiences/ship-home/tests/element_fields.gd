# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Garden=preload("res://scripts/crown_bloom.gd")
const Spell=Garden.Spell
const Fields=Spell.Fields
const E=Spell.Element

func flat(p:Vector3) -> Vector3:return Vector3(p.x,0.,p.z)
func free_path(_a:Vector3,_b:Vector3) -> bool:return true

func recipes() -> void:
 var ids:={}
 var fields:=Fields.new()
 for a in Fields.BASE.size():
  check(Fields.blend(a,a)==a,"Identical elements stay pure")
  for b in range(a+1,Fields.BASE.size()):
   var kind:=Fields.blend(a,b)
   check(kind>=5 and not ids.has(kind) and Fields.blend(b,a)==kind,"Unique symmetric recipe")
   ids[kind]=true
   check(Fields.parts(kind)==Vector2i(a,b) and Fields.EFFECTS[kind].power<=17.,"Bounded recipe")
   fields.beds.clear()
   fields.settle(b,Vector3.UP,flat,free_path)
   check(fields.settle(a,Vector3.UP+Vector3.RIGHT,flat,free_path)==kind,"Surface combination")
   check(fields.settle(a,Vector3.UP,flat,free_path)==a,"No three-way amplification")
 check(ids.size()==10,"All ten pairs")
 fields.beds.clear()
 fields.settle(E.GROWTH,Vector3.UP,flat,free_path)
 check(fields.stride(Vector3.UP)<.5 and fields.stride(Vector3.UP*5)==1.,"Root area is height limited")
 fields.settle(E.WIND,Vector3.UP,flat,free_path)
 check(fields.stride(Vector3.UP+Vector3.RIGHT*3)<1.,"Pollen spreads beyond vines")
 for i in Fields.LIFE:fields.step()
 check(fields.beds.is_empty() and fields.stride(Vector3.UP)==1.,"Roots expire in empty scenes")
 fields.settle(E.FIRE,Vector3.UP*4,flat,free_path)
 check(fields.beds.is_empty(),"No footprint from high casts")
 fields.settle(E.WIND,Vector3.UP,flat,free_path)
 var wall:=func(a:Vector3,b:Vector3):return absf(a.x-b.x)<.01
 check(fields.settle(E.ARC,Vector3.UP+Vector3.RIGHT,flat,wall)==E.ARC and fields.beds.size()==2,"No mixing through cover")
 for i in 33:fields.settle(E.WIND,Vector3.UP+Vector3.LEFT*i*3,flat,free_path)
 check(fields.beds.size()==Fields.CAP,"Bounded footprint count")
 var gust:=Spell.new(Spell.Form.FLOW,E.WIND,100,Vector3.UP,Vector3.RIGHT*5)
 var edge:=func(p:Vector3):return Vector3.INF if p.x>1 else flat(p)
 check(is_equal_approx(gust.displace(Vector3.UP,flat,free_path).x,2.4),"Gust is finite")
 check(gust.displace(Vector3.UP,flat,wall)==Vector3.UP and gust.displace(Vector3.UP,edge,free_path).x<1.,"Gust stops at a wall or ledge")
 var fire:=Spell.new(Spell.Form.FLOW,E.FIRE,0,Vector3.UP,Vector3.RIGHT)
 check(fire.resolve(1.).power==19 and fire.resolve(0.).power==14,"Thaw bonus cannot mutate base stats")

func cast(model:Garden,peer:String,kind:int,p:Vector3) -> void:
 var cmd:=[1,[1,Garden.CAST,Spell.Form.FLOW,kind,100,0,0,0,0]]
 check(Garden.valid_input(cmd),"Valid cast")
 model.pilots[peer]=p
 model.commands(peer,p,cmd)
 for i in 4:
  model.tick+=1
  model._step_spells()

func shared_garden() -> void:
 var host:=Garden.new()
 var p:=host.floor_point(Vector2(-30,46))
 check(host.spawn(p,false),"Crown creature")
 host.entities[1].p=p+Vector3.UP
 cast(host,"first",E.FROST,p)
 check(host.entities[1].frost>0 and host.fields.beds.size()==1,"Frost on Crown")
 if host.fields.beds.is_empty():return
 var relay:=Garden.new()
 var frame:Dictionary=JSON.parse_string(JSON.stringify(host.snapshot()))
 check(relay.restore(frame) and relay.fields.beds[0].left==host.fields.beds[0].left,"Resume the first pilot's trace")
 relay.entities[1].warning=.3
 cast(relay,"second",E.FIRE,p)
 check(relay.fields.beds.size()==1 and relay.fields.beds[0].kind==E.STEAM,"Second pilot made steam")
 check(relay.entities[1].hp==29 and relay.entities[1].warning==0. and relay.entities[1].delay==1.8,"Steam interrupted the attack once")
 check(not Garden.valid_input([1,[1,Garden.CAST,0,15,0,0,0,0,0]]),"Unknown affinity rejected")
 for col in 5:
  var bad:=frame.duplicate(true)
  bad.beds[0][col]=[-1,201,99999,90000,88888][col]
  check(not relay.restore(bad) and relay.fields.beds[0].kind==E.STEAM,"Bad trace rejected atomically")
 frame.erase("beds")
 check(relay.restore(frame) and relay.fields.beds.is_empty(),"Pre-trace checkpoint")
 for i in Fields.NAMES.size():
  var model:=Garden.new()
  check(model.spawn(p,false),"Shared actor")
  model.entities[1].p=p+Vector3.UP
  cast(model,"one",i,p)
  var expected:float=48.-Fields.EFFECTS[i].power
  check(model.entities[1].hp==expected and model.fields.beds[0].kind==i,"Direct recipe on Crown")
  check(relay.restore(JSON.parse_string(JSON.stringify(model.snapshot()))),"All affinities migrate")
 print("ELEMENTS ",Fields.NAMES.size()," affinities, ",Fields.PAIRS.size()," pairs, two simulated pilots")


func run() -> void:
 recipes();shared_garden()
 print("ELEMENT FIELDS ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
