# SPDX-License-Identifier: GPL-3.0-or-later
extends "companion.gd"
## Exercise the bundled path without a system voice or a network.
func run():
 L.choose(L.LANGS.find("ru"))
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://fox-recordings-"+str(Time.get_ticks_usec())
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;pc=home.computer
 link=home.companion;ui=link.panel
 await frames(6)
 home.flight.reset(0);home.message_time=0.
 link.set_process(false);step(.82)
 var voice=link.voice
 check(voice._worker.is_empty() and link.memory.option_for("voice")=="","Speech starts off")
 var count:=0
 for code in ["ru","en"]:
  check(code in voice.languages() and voice.clips.get(code,{}).size()>=47,"Bank available "+code)
  for path in voice.clips.get(code,{}).values():
   var clip:=load(path) as AudioStreamOggVorbis
   check(clip and not clip.loop and clip.get_length()>.45 and clip.get_length()<9.,"Short non-looping line "+path)
   count+=1
 if not failures.is_empty():quit(1);return
 check(not voice.say("ru",voice.KIT,"Missing 700"),"No impersonation of an unrecorded fact")
 visit();mapped("ui_accept");action("preferences");action("sound")
 check(ui.accent==voice.KIT and ui.spoken=="ru","Offer current language first")
 action("preview")
 voice._tick()
 check(voice._playing.get("preview",false) and voice._player is AudioStreamPlayer3D,"Real preview without a worker")
 if not failures.is_empty():quit(1);return
 var player=voice._player
 await frames(2)
 check(player.playing and player.panning_strength==0.,"Preview centred")
 check(link.memory.option_for("voice")=="","Listening is not consent")
 await take("fox-recorded")
 action("spoken")
 check(ui.spoken=="en" and L.current()=="ru" and ui.accent==voice.KIT,"Voice language independent of text")
 check(not player.playing and voice._jobs.is_empty(),"Changing voice stops previous sample")
 action("preview",true);voice._tick()
 check(voice._playing.get("code")=="en" and voice._player==player,"Touch playback replaces the previous sample")
 action("voice")
 check(link.memory.option_for("voice")==voice.KIT and link.memory.option_for("spoken")=="en","Stored only on confirm")
 mapped("ui_cancel");mapped("ui_cancel");mapped("ui_cancel")
 check(not ui.visible and not player.playing,"Leave quietly")
 var source:="Hello, Captain. Can you hear me?"
 var ears=home.sound.spatial.ears
 var before:Vector3=ears.global_position
 ears.global_position=link.fox.global_position+Vector3.UP*.33
 link.speak(source);voice._tick()
 check(voice._playing.get("code")=="en" and player.panning_strength>.55 and player.global_position.distance_to(link.fox.global_position)<.36,"One localized speaker beside the fox")
 ears.global_position.y-=4.
 voice._place(true)
 check(player.panning_strength==0. and player.playing and player==voice._player,"Other deck uses the earpiece without restarting")
 ears.global_position=before
 link.quiet()
 check(not player.playing and voice._jobs.is_empty(),"Immediate silence")
 home._load_profile("other")
 check(link.memory.option_for("voice")=="" and link.memory.option_for("spoken")=="","Private to one pilot")
 home._load_profile("captain")
 check(link.memory.option_for("voice")==voice.KIT and link.memory.option_for("spoken")=="en" and voice._worker.is_empty(),"Restore without a speech process")
 home._pause(false);home.training.dismiss_intro();step(.85)
 visit();action("preferences");action("sound");action("silent")
 check(link.memory.option_for("voice")=="" and not voice._playing,"Opt out")
 mapped("ui_cancel")
 check(ui.screen=="preferences","Return to modes")
 ui.act("presence",1)
 check(link.memory.option_for("presence")==1,"Gestures before choosing headset")
 ui.act("presence",1)
 check(ui.screen=="sound" and ui.fitting_headset and not link.memory.headset(),"Headset is discoverable even without a prior voice")
 action("preview");mapped("ui_cancel")
 check(ui.screen=="preferences" and not ui.fitting_headset and link.memory.option_for("voice")=="" and link.memory.visible(),"Cancel is non-destructive")
 ui.act("presence",1)
 action("voice")
 check(ui.screen=="preferences" and link.memory.headset() and not link.fox.visible and link.pad.call_sign.visible,"Confirm both settings together")
 mapped("ui_cancel")
 check(ui.screen=="main" and ui.entries.all(func(item):return item.id in ["ask","hush","preferences"]),"Only reachable actions while listening")
 action("ask")
 check(ui.entries.size()>0,"Questions in headset mode")
 if ui.entries.size()>0:
  var topic:String=ui.entries[0].id
  action(topic);action(topic)
  check(ui.screen=="ask" and link.guide=="","No invisible physical guide")
 mapped("ui_cancel");mapped("ui_cancel")
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro();step(.87)
 visit();step(.26)
 check(ui.screen=="main" and link.memory.headset() and link.pad.call_sign.visible,"Cradle reopens after a reload")
 await take("fox-headset")
 action("preferences");action("sound");action("silent")
 check(link.memory.visible() and link.fox.visible and not link.pad.call_sign.visible,"Restore the physical mode when switching speech off")
 print("RECORDINGS ",count," clips")
 print("COMPANION_RECORDINGS: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
