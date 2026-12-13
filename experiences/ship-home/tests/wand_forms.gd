# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const Garden=preload("res://scripts/crown_bloom.gd")
const E=Spell.Element
const F=Spell.Form

func patterns() -> void:
 var start:=Vector3.UP
 var aim:=Vector3.FORWARD*6.
 var front:=start+aim
 var actors:={1:front,2:front+Vector3.RIGHT*2.4,3:front+Vector3.BACK*3.}
 var clear:=func(_a,_b):return true
 for kind in Spell.Fields.NAMES.size():
  for form in Spell.FORMS.size():
   var cast:=Spell.new(form,kind,100,start,aim,1)
   var events:=[]
   var hits:=[]
   for i in cast.duration()+1:
    var got:=cast.advance(actors,clear)
    hits.append_array(got)
    if got:events.append(cast.age)
   var expected:Array=[[3,1],[1],[1,2,3]][form]
   check(hits==expected and cast.done,"Line, lock and disc must have distinct contacts %d/%d "%[kind,form]+str(hits))
   if form==F.RING:check(events==[Spell.SEAL],"One simultaneous pulse")
 var snare:=Spell.new(F.LINK,E.GROWTH,100,start,aim-Vector3.UP)
 for i in snare.arrival+Spell.ARM:snare.advance({},clear)
 check(snare.advance(actors,clear)==[1] and snare.binds(1),"Ground snare catches a single passerby")
 check(not snare.maintains(start+Vector3.BACK*13.,clear),"Break at range")
 snare.advance({1:front+Vector3.RIGHT*1.3,2:front},clear)
 check(snare.done and not snare.binds(1) and not snare.binds(2),"Escaping the ground snare releases the only target")
 var seal:=Spell.new(F.RING,E.GROWTH,100,start,aim)
 for i in Spell.SEAL-1:seal.advance(actors,clear)
 check(seal.advance({1:front+Vector3.LEFT*5.},clear).is_empty() and seal.advance(actors,clear).is_empty(),"Step clear during warning, then safely re-enter")
 var field:=Spell.Fields.new()
 var floor_at:=func(p):return Vector3(p.x,0.,p.z)
 field.settle(E.GROWTH,front,floor_at,clear,Spell.new(F.FLOW,E.GROWTH,100,start,aim).footprint())
 check(field.stride(front+Vector3.RIGHT*1.2)==1. and field.stride(front+Vector3.BACK*1.2)<1.,"Flow furrow follows aim")
 field.settle(E.GROWTH,front,floor_at,clear,seal.footprint())
 check(field.stride(front+Vector3.RIGHT*3.8)<1.,"Charged roots fill the disc")

func relay_shapes() -> void:
 var host:=Garden.new()
 var foot:=host.floor_point(Vector2(-30,46))
 for i in 3:
  check(host.spawn(foot,false),"Host actor")
  host.entities[i+1].p=foot+Vector3.UP+Vector3.RIGHT*i
 host.pilots={"first":foot}
 host.commands("first",foot,[1,[1,Garden.CAST,F.RING,E.GROWTH,100,0,0,-80,0]])
 var next:=Garden.new()
 for i in Spell.SEAL+2:
  host.tick+=1;host._step_spells()
  var state:Dictionary=JSON.parse_string(JSON.stringify(host.snapshot()))
  check(next.restore(state),"AoE handoff on tick "+str(i))
 check(next.spells.first.hits.size()==3 and next.fields.stride(foot+Vector3.UP+Vector3.RIGHT*3.4)<1.,"Three arrivals and a wide field survive handoff")
 var bad:=host.snapshot()
 bad.beds[0][5]=401
 check(not next.restore(bad),"Reject oversized field")
 next.pilots=host.pilots
 next._step_spells()
 check(next.entities[1].hp==40,"No replay after pulse")

func run() -> void:
 patterns();relay_shapes()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://forms-test-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false)
 w=h.walker;r=h.echoes
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 await frames(10)
 h.flight.reset(1);h._outside(true);await frames(6)
 w.global_position=r.global_position+Vector3(3.,.33,2.25)
 w.pitch=-.39;w.yaw=-1.36;h.message_time=0
 h.kit.select_slot(h.kit.WAND)
 await frames(20)
 for kind in Spell.ELEMENTS.size():
  if kind!=0:tap(JOY_BUTTON_RIGHT_STICK)
  check(h.kit.element==kind,"School switch")
  for form in Spell.FORMS.size():
   if form>0 or kind>0:tap(JOY_BUTTON_DPAD_RIGHT)
   check(h.kit.form==form,"Form switch")
   r.clear_wave();r.moves.reset();w.vitals.refill()
   trigger(JOY_AXIS_TRIGGER_RIGHT,1.)
   await frames(40)
   check(is_instance_valid(r.guide)==(form==F.RING),"Only AoE previews the floor")
   trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
   if not r.local_spell:check(false,"No cast");break
   check(r.local_spell.form==form and not r.guide,"Release selected form and clear preview")
   var ticks:int=r.local_spell.arrival
   await frames([maxi(6,ticks*3-2),ticks*3+32,37][form])
   var label:String=Spell.ELEMENTS[kind].to_lower()+"-"+Spell.FORMS[form].to_lower()
   await shot(label)
   print("SHOT ",label," ",ticks)
 h._outside(false);await frames(2)
 print("WAND FORMS ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
