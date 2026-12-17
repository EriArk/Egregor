# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
var menu
var coach
func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://academy-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false)
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="" and out!="":h.fitting.live_descriptor=JSON.parse_string(FileAccess.get_file_as_string(descriptor))
 w=h.walker;menu=h.menu;coach=h.training
 await frames(9)
 h._pause(true);menu.open_training()
 menu.begin_voyage()
 check(coach.voyage and coach.lesson=="walk" and not paused,"Start guided trip")
 w.yaw+=.5;coach._process(.1)
 coach._switch_pilot();coach.begin_voyage()
 check(coach.lesson=="walk" and coach.step==1,"Resume the actual step after a profile reload")
 coach.stop()
 for id in ["walk","deck","flight","local"]:coach.certify(id)
 coach._switch_pilot()
 check(coach.trip.progress.decision=="started","Legacy badges do not finish the new trip")
 coach.begin_voyage()
 check(coach.lesson=="walk" and coach.step==1,"Legacy badges do not change the checkpoint")
 coach.stop()
 h.store.writable=false
 check(h.keep_sample("bauxite",1)!="" and h.finds.waiting.is_empty(),"No receipt on storage failure")
 h.store.writable=true
 check(h.keep_sample("bauxite",1)=="","Store first sample")
 h._pause(true);h.finds._process(.1)
 check(h.finds.known.is_empty(),"Paused receipt not marked seen")
 h._pause(false);h.finds._process(.1)
 check(h.finds.visible and h.finds.current.get("fresh",false) and h.finds.current.get("why","").contains("refinery"),"First receipt explains use")
 coach._switch_pilot()
 check(h.keep_sample("bauxite",1)!="" and h.finds.waiting.is_empty(),"Duplicate ignored")
 check(h.keep_sample("bauxite",2)=="","Second sample")
 h.finds._process(.1)
 check(h.finds.visible and not h.finds.current.get("fresh",true),"Later receipts are compact")
 h._load_profile("other");coach._switch_pilot()
 check(coach.trip.progress.decision=="unset" and h.finds.known.is_empty() and h.finds.current.is_empty() and coach.done.is_empty(),"Pilot isolation")
 print("FIRST VOYAGE: ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
