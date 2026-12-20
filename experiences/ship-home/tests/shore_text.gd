# SPDX-License-Identifier: GPL-3.0-or-later
extends "fishing.gd"
## Run against a standalone stage with an isolated user directory.
const L=preload("res://scripts/game_language.gd")

func translated(source:String)->String:
 return L.t(source,"shore") if home.desktop_input else source

func scan_and_pick():
 var w=home.walker
 var garden=home.garden
 var kit=home.kit
 var path:=Vector3(garden.global_position.x,0,garden.global_position.z).normalized()
 w.yaw=atan2(-path.x,-path.z);w.pitch=-.26
 w.position=garden.global_position-path*1.73+Vector3.UP*.05
 w.reset_physics_interpolation()
 await frames(12)
 check(home._station()=="garden","Reach flower bed")
 if home._station()!="garden":return
 var name_text:String=home.training.trip.good("sunbell")
 var dye:=translated("saffron")
 check(home.prompts.bubble.text.contains(name_text) and home.prompts.bubble.text.contains(dye),"Pickup label identifies plant and dye")
 kit.select_slot(1);w.field_aiming=true
 await frames(18)
 var rhythm=kit.FieldRhythm.new()
 rhythm.hour=4.5;rhythm.day=0.;rhythm.rain=.2
 check(kit.conditions(rhythm,23,home)=="04:30   ·   "+translated("Night")+"   ·   "+translated("Dry in %d s")%23,"Local rain forecast")
 check(kit.conditions(rhythm,23).ends_with("Dry in 23 s"),"Shell keeps the English forecast")
 var mark=kit.local_sample("sunbell")
 if not is_instance_valid(mark):check(false,"Sunbell has a scan marker");return
 home.set_physics_process(false);w.set_physics_process(false)
 var old:Transform3D=w.camera.transform
 w.camera.look_at(mark.global_position)
 w.camera.global_position-=w.camera.global_basis.x*w.camera.h_offset
 kit.tick(.1)
 check(kit.scan_target()=="sunbell" and kit.locked=="sunbell","Aim at Sunbell")
 var button:=InputEventAction.new();button.action="field_use";button.pressed=true
 var scanner:InputEvent=button
 var keys:Array=[]
 if home.desktop_input:
  keys=home.desktop_input.slots[0].duplicate()
  home.desktop_input.slots[0][10]=KEY_K;home.desktop_input.apply()
  home.prompts.gamepad=false
  kit.present_action("garden")
  check(home.prompts.mark.text=="K" and home.prompts.bubble.text==translated("Hold to scan"),"Scan label follows a rebound key")
  var event:=InputEventKey.new();event.physical_keycode=KEY_K;event.pressed=true
  scanner=event
 kit.input_event(scanner);kit.tick(.52)
 check(kit.held and kit.readout.text==translated("Scanning   %d%%")%roundi(kit.progress*100/(1.1 if "scanner" in home.flight.avionics.installed else kit.SCAN_SECONDS)),"Real scan progress")
 home._process(.016);await shot("shore-scan")
 # Rendering allows the shoulder camera to recenter. Resume on the physics
 # tick and point at the same live marker before sampling the next rays.
 if out!="":
  await physics_frame
  w.camera.transform=old;w.camera.look_at(mark.global_position)
  w.camera.global_position-=w.camera.global_basis.x*w.camera.h_offset
 for i in 20:kit.tick(.1)
 scanner.pressed=false;kit.input_event(scanner)
 if home.desktop_input:
  home.desktop_input.slots[0]=keys;home.desktop_input.apply()
 check(kit.known("sunbell") and home.store.botany.is_empty(),"Scanning records a reading but grants no harvest")
 check(kit.readout.text.contains(name_text) and home.message.contains(name_text),"Scan receipt names the flower")
 print("SCAN ",home.message," / ",kit.readout.text)
 home._process(.016);await shot("shore-record")
 w.camera.transform=old;home.set_physics_process(true);w.set_physics_process(true)
 home._interact()
 check(garden.active and garden.help.text.contains(translated("Pick two open flowers with pollen")),"Pick the open blooms")
 if not garden.active:return
 button.action="interact";button.pressed=true
 for i in 2:
  garden.selected=garden.ripe[i];garden.control(button)
  if i==0:
   check(garden.active and garden.help.text.contains(translated("Find the other open flower")) and home.store.botany.is_empty(),"First bloom is not a complete sample")
   await frames(3);await shot("shore-flower")
 check(not garden.active and home.store.botany.get("sunbell",{}).get("days",[]).size()==1,"Exactly one persisted sample")
 check(home.message==translated("%s sample gathered")%name_text,"Localized harvest result")
 await frames(9)
 check(home.finds.current.get("title","")==name_text and home.finds.current.get("why","").to_lower().contains(dye.to_lower()),"Receipt includes actual saved plant and dye")
 print("PICK ",home.message," / ",home.finds.current.get("why",""))
 await shot("shore-sample")

func fish():
 var rod=home.fishing
 var f=home.flight
 var w=home.walker
 w.position=f.to_global(f.fishing_spots[1])+Vector3.UP*.045;w.velocity=Vector3.ZERO;w.reset_physics_interpolation()
 await frames(10)
 check(home._station()=="fish" and home.prompts.bubble.text==translated("Fish from pier"),"Fishing prompt")
 home._interact();await frames(3)
 if rod.phase!=rod.Phase.READY:check(false,"Equip real rod");return
 home.training.begin("fishing");home.training._process(.1)
 check(rod.caption.text=="Echo Orchard" and rod.hints()[1]==["fish_reel",translated("Hold to cast")],"Local action with unchanged place name")
 check(home.training.cue[1]==translated("Wind up your cast"),"Fishing lesson")
 trigger(JOY_AXIS_TRIGGER_RIGHT,1.)
 check(rod.phase==rod.Phase.WINDUP and rod.hints()[1][1]==translated("Release to cast"),"Hold right trigger")
 rod.tick(.14);home.training._process(.1)
 print("CAST ",rod.caption.text," / ",home.training.cue.slice(0,4))
 await shot("shore-cast")
 trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
 check(rod.phase==rod.Phase.CAST,"Release right trigger")
 rod.tick(.7)
 check(rod.phase==rod.Phase.WAIT and rod.caption.text==translated("Watch the float") and rod.detail.text==translated("Set the hook when it dips"),"Wait for the float")
 for i in 300:
  if rod.phase==rod.Phase.BITE:break
  rod.tick(1./60)
 check(rod.phase==rod.Phase.BITE and rod.hints()[0]==["fish_hook",translated("Set hook")],"Float under water")
 trigger(JOY_AXIS_TRIGGER_LEFT,1.);trigger(JOY_AXIS_TRIGGER_LEFT,0.)
 for i in 1800:
  if rod.phase!=rod.Phase.FIGHT:break
  Input.action_press("fish_reel",0. if rod.fight.tension>.75 else .86)
  rod.tick(1./60)
 Input.action_release("fish_reel")
 if rod.phase!=rod.Phase.LANDED:check(false,"Land a fish");return
 var caught:String=rod.caption.text
 var species:String=Catch.SPECIES[rod.specimen.species][0]
 check(caught==translated("%s · %d cm")%[L.t(species,"goods") if home.desktop_input else species,Catch.length_cm(rod.specimen)],"Species and measured length")
 await frames(3);await shot("shore-catch")
 var primary:=InputEventAction.new();primary.action="interact";primary.pressed=true
 rod.control(primary)
 check(rod.phase==rod.Phase.READY and home.store.fish.size()==1 and rod.caption.text==translated(rod.outcome),"Keep one fish")
 check(home.training.cue[1]==translated("Training complete") and home.training.cue[2].contains(translated("Fishing")),"Local lesson result")
 print("CATCH ",caught," / ",rod.caption.text)
 rod.close()

func run():
 var shots:=out
 out=""
 await prepare_angler()
 if DisplayServer.get_name()!="headless":out=shots
 home.training.dismiss_intro()
 home.flight.reset(1);home._outside(true);home.message_time=0.
 await frames(5)
 await scan_and_pick()
 if errors.is_empty():await fish()
 print("SHORE ",L.current()," desktop=",home.desktop_input!=null," ", "PASS" if errors.is_empty() else errors)
 quit(0 if errors.is_empty() else 1)
