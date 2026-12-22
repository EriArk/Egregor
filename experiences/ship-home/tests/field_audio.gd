# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"

func keyboard(down:bool):
 var k=InputEventKey.new()
 k.pressed=down;k.keycode=KEY_F8;k.physical_keycode=KEY_F8
 root.push_input(k,true)

func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 var user="audio-test-"+str(Time.get_ticks_usec())
 h.store.directory="user://"+user;h._load_profile(user);h._pause(false)
 await frames(6)
 var p=h.comms
 var l=p.link
 var nav
 for child in h.get_children():
  if child.get_script()==preload("res://scripts/menu_pad.gd"):nav=child
 l.media.set_script(preload("radio_stub.gd"))
 l.account="2";l.state="linked";l.online=true;l.prefs.bind(user)
 l.roster([], [{"type":3,"id":"52","name":"Test","recipients":[{"id":"17","username":"Sky"},{"id":"33","username":"Blue"}]}])
 l.voice="52";l._audio({"event":"connected"})
 p.open(false)
 var mix=p.audio_panel
 mix.entry.grab_focus();tap(JOY_BUTTON_B);await frames(2)
 mix.devices.stop()
 var sources=mix.devices._pulse([{"name":"echo.monitor"},{"name":"mic","description":"USB mic"},{"name":"bad","description":"Monitor of speakers"}],"input")
 check(sources=={"mic":"USB mic"},"No monitor or desktop loopback in microphone choices")
 mix.devices.choices={"input":sources,"output":{"headphones":"Headphones"}}
 mix._routes()
 check(mix.visible and mix.mode.has_focus() and mix.levels.size()==2,"Pad opens audio settings")
 l.toggle_mic()
 mix.routes.output.grab_focus();tap(JOY_BUTTON_B)
 check(not l.muted and l.voice=="52" and l.media.packets[-1]=={"op":"audio-settings","input":"","output":"headphones"},"Change voice output independently")
 mix.routes.input.grab_focus();tap(JOY_BUTTON_B)
 check(l.muted and l.media.packets[-2]=={"op":"mute","value":true} and l.media.packets[-1].input=="mic","Change mic while muted")
 tap(JOY_BUTTON_B);check(l.prefs.routes.input=="" and l.prefs.routes.output=="headphones","Return just the input to system default")
 tap(JOY_BUTTON_B)
 mix.mode.grab_focus()
 tap(JOY_BUTTON_B);check(l.prefs.push and l.muted,"PTT mode never opens mic on its own")
 mix.noise.grab_focus();tap(JOY_BUTTON_B);check(not l.prefs.suppress,"Filter toggle")
 mix.levels["17"].grab_focus();tap(JOY_BUTTON_DPAD_LEFT)
 check(l.prefs.gain("17")==90 and l.prefs.gain("33")==100,"Only the focused person's volume changes")
 tap(JOY_BUTTON_B);check(l.prefs.gain("17")==100,"Controller reset")
 mix.levels["17"].value=50
 check(l.media.packets[-1].gains=={"17":50},"Only current room's custom levels reach the worker")
 l._audio({"event":"participants","people":["2","17","33"],"speakers":["17"],"count":3})
 mix.labels["17"].grab_focus();tap(JOY_BUTTON_B)
 check(l.media.packets[-1].gains=={"17":0} and l.speaker_names().is_empty(),"Mute only Sky locally")
 check(l.prefs.restore_level("17")==50 and l.prefs.gain("33")==100,"Keep original volume")
 tap(JOY_BUTTON_B)
 check(l.prefs.gain("17")==50 and not l.speaker_names().is_empty(),"Restore the same level and speaking indicator")
 tap(JOY_BUTTON_DPAD_RIGHT);await frames(2)
 check(mix.levels["17"].has_focus(),"Move directly from a pilot to their level")
 l.media.legacy=true;mix.sync()
 check(not mix.levels["17"].visible and not mix.labels["17"].disabled,"Old Armada offers mute only")
 mix.labels["17"].grab_focus();tap(JOY_BUTTON_B)
 check(l.media.packets[-1]=={"op":"local-mute","accounts":["17"]},"Standard Armada local mute")
 tap(JOY_BUTTON_B)
 check(l.media.packets[-1]=={"op":"local-mute","accounts":[]} and l.prefs.gain("17")==50,"Legacy restore keeps desktop level")
 l.media.legacy=false
 tap(JOY_BUTTON_A);check(not mix.visible and p.visible,"Back restores chats")
 p.close()
 var stored=l.prefs.path
 l.prefs.bind("other-"+user)
 check(l.prefs.routes=={"input":"","output":""},"Device choice is private to this pilot")
 check(not l.prefs.push and l.prefs.suppress and l.prefs.gain("17")==100,"Different user has no previous levels")
 l.prefs.bind(user)
 check(l.prefs.routes=={"input":"mic","output":"headphones"},"Both local routes restored")
 check(l.prefs.push and not l.prefs.suppress and l.prefs.gain("17")==50,"Per-pilot recall")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(stored))
 h.walker.sit();await frames(12);tap(JOY_BUTTON_B);await frames(100)
 var a=h.flight.avionics
 h.flight.location=Vector3(0,120,0)
 check(h.flight.mode==h.flight.Mode.FLYING,"Flying")
 keyboard(true);check(l.transmitting and not l.muted,"Hold F8")
 keyboard(false);check(not l.transmitting and l.muted,"Release F8")
 keyboard(true);nav.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(l.muted and not l.transmitting,"Focus loss closes mic");keyboard(false)
 a.cruise=true
 key(JOY_BUTTON_BACK,true)
 check(a.cruise and l.muted,"Select waits for hold")
 nav.talk_at-=400;nav._talk_tick()
 check(a.cruise and not l.muted,"PTT leaves cruise alone")
 key(JOY_BUTTON_BACK,false)
 check(a.cruise and l.muted,"Release does not toggle cruise")
 tap(JOY_BUTTON_BACK);check(not a.cruise and l.muted,"Select tap still toggles cruise")
 a.charge=0.5;key(JOY_BUTTON_LEFT_SHOULDER,true);tap(JOY_BUTTON_BACK)
 check(a.charge==0 and l.muted,"L1 + Select still reaches jump control")
 key(JOY_BUTTON_LEFT_SHOULDER,false)
 key(JOY_BUTTON_BACK,true);nav.talk_at-=400;nav._talk_tick()
 nav._connection(nav.talk_pad,false);check(l.muted,"Controller loss closes mic")
 key(JOY_BUTTON_BACK,false)
 keyboard(true);l.hang_up();keyboard(false)
 check(l.muted and not l.transmitting,"Switch clears speech latch")
 h.queue_free();await process_frame
 print("FIELD AUDIO: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
