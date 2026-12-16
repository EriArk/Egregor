# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const Ranch=preload("res://scripts/ranch_plan.gd")

func cross(start:Vector3) -> Array:
 w.stop_maneuvers();place(start);w.yaw=0.
 await frames(10)
 Input.action_press("walk_right");Input.action_press("walk_key_right")
 await frames(14)
 key(h.prompts.JUMP_BUTTON,true)
 var seen:=[]
 for i in 26:
  await physics_frame
  if not seen.has(w.motor.gait):seen.append(w.motor.gait)
 key(h.prompts.JUMP_BUTTON,false)
 Input.action_release("walk_right");Input.action_release("walk_key_right")
 print(start," -> ",formation.frame.to_local(w.global_position)," ",seen)
 return seen

func run() -> void:
 await prepare_islands()
 h.set_physics_process(true)
 f.reset(14);h.store.berth=14;h._outside(true);formation=f.trails[14]
 var rail:=Ranch.LANE+Ranch.FENCE
 var seen:=await cross(Ranch.foot(rail-1.20,39.))
 await frames(18)
 check(seen.has("vault") and formation.frame.to_local(w.global_position).x>rail and w.is_on_floor(),"Clear the actual Ember feeding fence")
 # Tall fixture on the open lane. Exercise the full action routing,
 # including the two-button hint and a bumper tap between physics ticks.
 var body:=StaticBody3D.new()
 var shape:=CollisionShape3D.new()
 var box:=BoxShape3D.new();box.size=Vector3(1.5,1.48,1.1);shape.shape=box
 body.add_child(shape);body.collision_layer=f.WALK_LAYER
 formation.frame.add_child(body);body.position=Vector3(Ranch.LANE+.75,.74,45.)
 seen=await cross(Vector3(Ranch.LANE-1.20,0.,45.))
 await frames(3)
 check(seen.has("hang") and w.parkour.mode=="hang","South button catches ledge")
 var hints:Array=h._action_hints()
 check(hints.size()==3 and hints[0][0]=="field_jump" and hints[1][0]=="field_crouch" and hints[2][0]==["field_crouch","field_jump"],"Mapped ledge actions")
 h.prompts.actions(hints)
 check(h.prompts.commands.get_child_count()==3 and h.prompts.commands.get_child(2).get_child_count()==4,"Separate badges for held button and jump")
 check(h.prompts.glyph("field_jump")!="" and h.prompts.glyph("field_crouch")!="","Jump and drop glyphs")
 var pad=h.prompts.gamepad
 var family=h.prompts.family
 var bindings=h.prompts.bindings
 h.prompts.gamepad=true;h.prompts.bindings=null
 for pair in [["xbox","A","LB"],["nintendo","B","L"],["playstation","×","L1"]]:
  h.prompts.family=pair[0]
  check(h.prompts.glyph("field_jump")==pair[1] and h.prompts.glyph("field_crouch")==pair[2],"Ledge hints for "+pair[0])
 if ResourceLoader.exists("res://title/bindings.gd"):
  var table=load("res://title/bindings.gd").new()
  table.slots[2][0]=JOY_BUTTON_X;table.slots[0][5]=KEY_R;table.slots[0][7]=KEY_C
  h.prompts.bindings=table
  check(h.prompts.glyph("field_jump")=="□","Remapped pad jump")
  h.prompts.gamepad=false
  check(h.prompts.glyph("field_jump")=="R" and h.prompts.glyph("field_crouch")=="C","Remapped keyboard hints")
 h.prompts.family=family;h.prompts.bindings=bindings;h.prompts.gamepad=pad
 tap(JOY_BUTTON_LEFT_SHOULDER)
 await frames(24)
 check(w.parkour.mode=="" and w.is_on_floor() and not w.motor.crouched and w.motor.gait!="roll","Short bumper drops cleanly")
 check(not h.paused and h._action_hints().is_empty(),"Return to exploration")
 await cross(Vector3(Ranch.LANE-1.20,0.,45.))
 await frames(3)
 var energy:float=w.vitals.energy
 key(JOY_BUTTON_LEFT_SHOULDER,true);await frames(3);key(h.prompts.JUMP_BUTTON,true)
 await frames(3)
 check(w.motor.gait=="bullet_jump" and w.velocity.x< -15 and w.vitals.energy==energy-18,"Bumper then jump launches away from grip")
 key(h.prompts.JUMP_BUTTON,false);key(JOY_BUTTON_LEFT_SHOULDER,false)
 await frames(2)
 check(w.motor.gait=="bullet_jump" and not w.pad_roll,"Bumper release cannot queue a roll")
 w.stop_maneuvers();place(Vector3(Ranch.LANE,0.,46.));await frames(12)
 Input.action_press("walk_left");Input.action_press("walk_key_left")
 key(h.prompts.JUMP_BUTTON,true);await frames(9);key(h.prompts.JUMP_BUTTON,false)
 tap(JOY_BUTTON_LEFT_STICK);await frames(3)
 check(w.motor.gait=="air_dash" and not w.field_sprinting,"L3 in air dashes without toggling sprint")
 key(JOY_BUTTON_LEFT_SHOULDER,true);await frames(23)
 check(w.motor.gait=="slide","Bumper through landing selects slide")
 key(JOY_BUTTON_LEFT_SHOULDER,false);await frames(3)
 check(w.motor.gait=="slide" and not w.pad_roll,"No roll on slide release")
 Input.action_release("walk_left");Input.action_release("walk_key_left")
 print("FIELD PARKOUR: ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
