# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const Garden=preload("res://scripts/crown_bloom.gd")
const AIM:=Vector3(0,1,-6)
const START:=Vector3.UP

func open_path(_a:Vector3,_b:Vector3) -> bool:return true

func link(hold:=100) -> Spell:
 return Spell.new(Spell.Form.LINK,Spell.Element.FROST,hold,START,AIM-START,1)

func test_shapes() -> void:
 for hold in [0,100]:
  var bolt:=link(hold)
  for i in bolt.arrival-1:bolt.advance({1:AIM},open_path)
  check(bolt.advance({1:AIM+Vector3.RIGHT*1.4,2:AIM},open_path).is_empty() and bolt.done,"Dodge before contact")
  check(bolt.advance({1:AIM},open_path).is_empty(),"No second lock")
  bolt=link(hold)
  for i in bolt.arrival+Spell.ARM-1:
   check(bolt.advance({1:AIM},open_path).is_empty(),"Visible windup")
  check(bolt.advance({1:AIM+Vector3.RIGHT*1.1},open_path).is_empty() and bolt.done,"Dash on the last tick")
  bolt=link(hold)
  for i in bolt.arrival:bolt.advance({1:AIM},open_path)
  bolt.advance({1:AIM},func(_a,_b):return false)
  check(bolt.done,"Cover breaks a live thread")
  bolt=link(hold)
  for i in bolt.arrival:bolt.advance({1:AIM},open_path)
  bolt.advance({},open_path)
  check(bolt.done,"Lost target or evade")
  bolt=link(hold)
  var seen:=[]
  for i in bolt.duration()+2:seen.append_array(bolt.advance({1:AIM+Vector3.RIGHT*.2},open_path))
  check(seen==[1] and bolt.done,"One contact per creature")
  bolt=link(hold)
  for i in bolt.arrival:bolt.advance({1:AIM},open_path)
  for i in 20:bolt.advance({1:AIM+Vector3.RIGHT*.14*(i+1)},open_path)
  check(bolt.done and bolt.point.distance_to(AIM)<=Spell.LEASH,"Slow escape from original anchor")
 for form in Spell.FORMS.size():
  for kind in Spell.Fields.NAMES.size():
   var cast:=Spell.new(form,kind,100,START,AIM-START)
   var seen:=[]
   for i in cast.duration()+1:
    seen.append_array(cast.advance({1:AIM,2:AIM+Vector3.LEFT*.2,3:AIM+Vector3.RIGHT*.2,4:AIM},open_path))
   check(seen==([1] if form==Spell.Form.LINK else [1,2,3]) and cast.done,"Bounded contacts in "+Spell.FORMS[form])
   check(Spell.extent(form,100)>Spell.extent(form,0),"Hold changes geometry or time")
   check(cast.effect()==Spell.new(form,kind,0,START,AIM).effect(),"Power unchanged")

func test_room() -> void:
 var garden:=Garden.new()
 var p:=garden.floor_point(Vector2(-30,46))
 var at:=p+Vector3.UP
 check(garden.spawn(p,false),"Spawn peer target")
 var e:Dictionary=garden.entities[1]
 e.p=at
 var bolt:=Spell.new(Spell.Form.LINK,0,80,at,Vector3.ZERO,1)
 garden.request_spell(bolt)
 var data:Array=JSON.parse_string(JSON.stringify(garden.input(true)))
 check(Garden.valid_input(data),"Wire roundtrip")
 var bad:=data.duplicate(true)
 bad[1][6]=50000
 check(not Garden.valid_input(bad),"Invalid range")
 garden.pilots={"a":p}
 garden.commands("a",p,data)
 for i in 7:garden._step_spells()
 check(e.hp==48 and garden.spells.has("a"),"Link warms up on host")
 var peer:=Garden.new()
 var frame:Dictionary=JSON.parse_string(JSON.stringify(garden.snapshot()))
 check(peer.restore(frame) and peer.spells.has("a"),"Handoff during arm")
 var broken:=frame.duplicate(true)
 broken.w.a[4]=10000
 check(not peer.restore(broken) and peer.spells.a.age==7,"Reject invalid cast without mutation")
 peer.pilots={"a":p}
 peer.entities[1].p+=Vector3.RIGHT*1.3
 peer._step_spells()
 check(peer.spells.is_empty() and peer.entities[1].hp==48,"Dodge after handoff")
 for i in 10:garden._step_spells()
 garden.tick+=18
 garden.commands("a",p,data)
 check(e.hp==39 and e.frost==1.25,"Single mild hit despite retransmit")
 check(peer.restore(JSON.parse_string(JSON.stringify(garden.snapshot()))),"Restore after hit")
 for i in 10:peer._step_spells()
 check(peer.entities[1].hp==39,"Restored hits not replayed")

func wheel_axis(axis:Vector2) -> void:
 var pads:=Input.get_connected_joypads()
 if pads.is_empty():
  if axis==Vector2.ZERO:
   Input.action_release("walk_left");Input.action_release("walk_back")
  else:
   Input.action_press("walk_left",-axis.x);Input.action_press("walk_back",axis.y)
  return
 # When a real pad is present the game polls its axes, bypassing action strengths.
 for i in 2:
  var event:=InputEventJoypadMotion.new()
  event.device=pads[0];event.axis=JOY_AXIS_LEFT_X if i==0 else JOY_AXIS_LEFT_Y
  event.axis_value=axis[i]
  Input.parse_input_event(event)
 Input.flush_buffered_events()

func run() -> void:
 test_shapes()
 test_room()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://wand-test-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false)
 w=h.walker;r=h.echoes
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 await frames(10)
 var f=h.flight
 f.reset(1);h._outside(true);await frames(5)
 w.global_position=r.global_position+Vector3(.1,.27,2.25);w.velocity=Vector3.ZERO;w.yaw=0;w.pitch=-.12
 await frames(22)
 key(JOY_BUTTON_DPAD_DOWN,true);await frames(2)
 var index:int=h.foot.choices.find("Wand")
 check(index==h.kit.WAND,"Gear wheel offers Wand")
 var axis:=Vector2.UP.rotated(TAU*index/h.foot.choices.size())
 for i in 3:
  wheel_axis(axis)
  await frames(1)
 print("Wand wheel selection ",h.foot.selection," on ",Input.get_connected_joypads().size()," pads, left ",w.sticks.move_stick()," right ",w.sticks.look_stick())
 await shot("wand-gear")
 key(JOY_BUTTON_DPAD_DOWN,false)
 wheel_axis(Vector2.ZERO)
 await frames(24)
 check(h.kit.slot==index and w.equipment.equipped_model()!=null,"Wand held")
 if h.kit.slot!=index:quit(1);return
 tap(JOY_BUTTON_X);await frames(5)
 check(h.kit.slot==index and r.started,"Keep wand on enter")
 var foe=r.foes[0]
 face(foe.visual.global_position);await frames(9)
 tap(JOY_BUTTON_DPAD_RIGHT)
 check(h.kit.form==Spell.Form.LINK,"Right picks Link")
 var mana:=w.vitals.mana
 trigger(JOY_AXIS_TRIGGER_RIGHT,.23)
 check(not h.kit.charging,"Trigger noise ignored")
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.)
 trigger(JOY_AXIS_TRIGGER_RIGHT,.19)
 await frames(76)
 check(h.kit.charging and w.vitals.mana==mana,"No cost until release")
 await shot("wand-hold")
 trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
 check(not h.kit.charging and r.local_spell!=null and r.local_spell.charge==100 and w.vitals.mana==mana-8,"One paid full cast")
 await frames(41)
 await shot("wand-link")
 tap(JOY_BUTTON_RIGHT_STICK);tap(JOY_BUTTON_DPAD_RIGHT)
 check(h.kit.element==Spell.Element.ARC and h.kit.form==Spell.Form.RING,"Tune school and shape")
 r.moves.reset()
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(7)
 var before_swap:=w.vitals.mana
 check(h.kit.charging,"Second hold armed")
 tap(JOY_BUTTON_RIGHT_STICK)
 check(h.kit.affinity()==Spell.Element.FLASH and h.kit.element==Spell.Element.ARC,"R3 adds Fire to Arc only during this hold")
 h.kit.select_slot(1);trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
 check(not h.kit.charging and h.kit.mix_offset==0 and w.vitals.mana==before_swap,"Switch cancels hold")
 h.kit.select_slot(index);await frames(17)
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
 check(r.local_spell!=null and r.local_spell.charge==0,"Tap casts instantly")
 await frames(28)
 await shot("wand-ring")
 r.clear_wave();r.moves.reset();w.vitals.refill()
 w.global_position=r.global_position+Vector3(3.,.33,2.25)
 w.pitch=-.50;w.yaw=-1.36
 # Cycle past Fire and Wind to Growth, then mix in Frost on the fly.
 for i in 3:tap(JOY_BUTTON_RIGHT_STICK)
 await frames(12)
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.)
 tap(JOY_BUTTON_RIGHT_STICK)
 check(h.kit.affinity()==Spell.Element.RIME and h.kit.form==Spell.Form.RING,"Mix without changing the form")
 tap(JOY_BUTTON_DPAD_LEFT)
 check(h.kit.affinity()==Spell.Element.RIME and h.kit.form==Spell.Form.LINK,"D-pad always changes form even during windup")
 tap(JOY_BUTTON_DPAD_RIGHT)
 for i in 4:tap(JOY_BUTTON_RIGHT_STICK)
 check(h.kit.affinity()==Spell.Element.GROWTH,"Return to pure Growth")
 tap(JOY_BUTTON_RIGHT_STICK)
 await frames(55)
 await shot("rime-mix")
 var paid:=w.vitals.mana
 trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
 check(r.local_spell!=null and r.local_spell.element==Spell.Element.RIME and h.kit.mix_offset==0 and w.vitals.mana==paid-8,"One paid blend, retain primary")
 await frames(43)
 check(r.fields.beds.size()==1 and r.fields.beds[0].kind==Spell.Element.RIME,"Mixed ring actually took root")
 await shot("rime-garden")
 await frames(34)
 await shot("rime-flower")
 r.moves.reset()
 tap(JOY_BUTTON_DPAD_RIGHT)
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
 await frames(45)
 check(r.fields.beds.size()==1 and r.fields.beds[0].kind==Spell.Element.GROWTH,"Flow strikes ground and replaces a spent blend")
 r.moves.reset()
 for i in 4:tap(JOY_BUTTON_RIGHT_STICK)
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);await frames(21)
 check(h.kit.forecast==Spell.Element.POLLEN and r.fields.beds[0].kind==Spell.Element.GROWTH,"Ground preview never consumes the trace")
 await shot("ground-mix")
 trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
 await frames(38)
 check(r.fields.beds.size()==1 and r.fields.beds[0].kind==Spell.Element.POLLEN,"Wind across sprouts makes pollen")
 await shot("pollen")
 r.moves.reset()
 for i in 4:tap(JOY_BUTTON_RIGHT_STICK)
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.);tap(JOY_BUTTON_RIGHT_STICK)
 await frames(22)
 trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
 await frames(39)
 check(r.fields.beds.size()==1 and r.fields.beds[0].kind==Spell.Element.CINDERS,"Direct blend takes precedence over an old field")
 await shot("cinders")
 h._outside(false);await frames(2)
 check(not r.local_spell and r.spell_views.is_empty() and r.fields.beds.is_empty() and r.traces.visible.is_empty() and not w.equipment.definition,"Stow and clear")
 print("TIDE WAND ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
