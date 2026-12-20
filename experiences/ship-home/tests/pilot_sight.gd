# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"

func toggle(alt:=false):
 for down in [true,false]:
  var event:=InputEventKey.new()
  event.alt_pressed=alt
  event.physical_keycode=KEY_F2;event.keycode=KEY_F2;event.pressed=down
  root.push_input(event,true)
 await frames(4)
 await process_frame;await process_frame

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 var user:="eyes-"+str(Time.get_ticks_usec())
 ship.store.directory="user://"+user
 ship._load_profile(user);await frames(8);ship._pause(false)
 ship.training.dismiss_intro()
 var w:ShipWalker=ship.walker
 var gear=w.equipment
 var s=w.sight
 var kit=ship.kit
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 await frames(8)
 check(not s.active,"Keep third person as the default")
 if ship.desktop_input:
  var keys:Array=ship.desktop_input.slots[0]
  var original:int=keys[0]
  keys[0]=KEY_F2
  await toggle()
  check(not s.active,"Honour a custom F2 binding")
  keys[0]=original
 await toggle(true)
 check(not s.active,"Leave modified F2 shortcuts alone")
 await toggle()
 check(s.active and not w.visual.visible,"First person hides our head")
 var saved=load("res://scripts/ship_preferences.gd").new()
 saved.read(ship.store.owner.sha256_text())
 check(saved.values["On-foot view"]=="First person","Saved for this pilot")
 w.position=Vector3(1.1,.08,2.48);w.yaw=.22;w.pitch=-.06
 await frames(10);await frame("cabin")
 check(absf(w.camera.global_position.y-w.global_position.y-w.AVATAR_EYE_HEIGHT)<.03,"Stable eye level")
 Input.action_press("suit_crouch");await frames(22)
 check(w.motor.crouched and s.height<.82,"Eyes track crouch")
 Input.action_release("suit_crouch");await frames(18)
 check(not w.motor.crouched and s.height>1.1,"Eyes recover")
 ship._edit(true);await frame("decorate")
 check(not s.active,"Keep decoration camera")
 ship._edit(false);await frames(4)
 check(ship.approach_station("pilot"),"Reach helm");press(JOY_BUTTON_X);await frames(5)
 await preload("helm_wait.gd").settle(w)
 check(w.seated and not s.active and w.pilot_camera.current,"Keep cockpit optics")
 ship._leave_pilot();await preload("helm_wait.gd").settle(w)
 ship.training.dismiss_intro();await frames(10);await process_frame
 check(s.active,"Return to pilot eyes")
 var a=ship.flight.avionics
 a.plant.health[a.plant.PORT]=39.
 check(ship.approach_station(a.plant.PORT),"Approach port")
 await frames(6);ship.computer.open_engineering(a.plant.PORT);press(JOY_BUTTON_RIGHT_SHOULDER)
 await frames(16);Input.action_press("field_use");await frames(33);await frame("welding")
 check(s.active and s.visible and ship.eva.progress>0 and ship.eva.contact.visible,"Repair in first person")
 Input.action_release("field_use");await frames(4)
 check(not ship.eva.contact.visible,"Release extinguishes contact")
 ship.eva.finish()
 ship.flight.reset(1);ship._outside(true);await frames(6)
 var climate=ship.flight.climates[ship.flight.Regions.BERTH_CONTACT[1]]
 a.orbit_time=fposmod(14.-climate.phase,24.)*climate.period/24.
 w.global_position=Vector3(7.8,ship.flight.GROUND_Y+.08,6.)
 w.reset_physics_interpolation()
 w.velocity=Vector3.ZERO;w.yaw=.77;w.pitch=.185
 await frames(16)
 check(w.is_on_floor() and w.vitals.shield==50,"Start at ground level in the landing zone")
 for i in [1,2,3,4,5]:
  kit.select_slot(i)
  await frames(23);await frame(kit.NAMES[i].to_lower())
  check(s.active and s.item==kit.ITEMS[i] and s.visible,"Present "+kit.NAMES[i])
  check(w.camera.h_offset==0. and w.camera.v_offset==0.,"Aim without shoulder bias")
  if i==4:
   w.field_aiming=true
   await frames(18);await process_frame
   check(s.hand.scale.x<.9 and is_equal_approx(s.model.scale.x,.8*s.hand.scale.x),"Prism and grip stay together during zoom")
   w.field_aiming=false
  if i==3:
   var before:int=kit.pulses
   kit.fire_pulse()
   check(kit.pulses==before-1,"One trigger, one shot")
   await process_frame;await process_frame
   check(s.trim.last==kit.pulses,"Power meter follows the live cell")
  if i==5:
   var source=gear.equipped_model()
   kit.tune(0)
   check(gear.use_item(),"Charge wand")
   await frames(26);await frame("focus")
   check(s.model and s.model.crystal.material_override==source.crystal.material_override and kit.charging,"Keep live wand colour and charge")
   kit.cancel_cast()
 await toggle()
 check(not s.active and not s.visible and kit.slot==5 and w.camera.h_offset>1. and is_equal_approx(w.arm.spring_length,w.chase_distance),"Return to wand shoulder, same item and distance")
 var pad:=InputEventJoypadButton.new()
 pad.button_index=JOY_BUTTON_DPAD_DOWN;pad.pressed=true
 root.push_input(pad,true)
 var diagonal:=["walk_key_forward","walk_key_left","walk_forward","walk_left"]
 for action in diagonal:Input.action_press(action)
 await frames(3)
 for action in diagonal:Input.action_release(action)
 check(ship.foot.wheel and ship.foot.selection==ship.foot.choices.find("View"),"Stick diagonal selects view")
 await frame("wheel")
 pad.pressed=false;root.push_input(pad,true)
 await frames(8);await process_frame
 check(s.active and kit.slot==5,"Wheel changes view without changing gear")
 kit.select_slot(0);await frames(28);await process_frame
 check(not s.visible and not w.visual.visible,"Hands clear")
 ship.foot.toggle_view();await frames(5)
 check(not s.active and w.camera.h_offset==0. and w.camera.v_offset==0.,"Return to hands")
 ship._pause(true);ship.menu.select_entry(1)
 if ship.desktop_input:
  var options=ship.menu.desktop_settings
  options._page(2)
  var index:int=options.fields[2].find("On-foot view")
  options.lines[index].grab_focus()
  await frame("controls")
  check(options.lines[index].get_rect().end.y<=options.help.position.y,"Camera control clears help")
  options._step(index,1)
  check(s.enabled,"Standalone setting")
  options._step(index,-1)
  options._step(5,1)
  check(not options.lines[index].visible,"New row stays out of key bindings")
 else:
  check(ship.menu.setting_buttons.has("On-foot view"),"Ship Home settings")
  await frame("controls")
 print("PILOT SIGHT: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
