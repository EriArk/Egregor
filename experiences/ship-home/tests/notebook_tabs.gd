# SPDX-License-Identifier: GPL-3.0-or-later
extends "seeker_book.gd"

func run():
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://tabs-"+str(Time.get_ticks_usec())
 h._load_profile("tabs-test");h._pause(false)
 var m=h.menu
 hit(JOY_BUTTON_START)
 await shot("tabs-start")
 for label in ["Inventory","Journal","Field link","Encyclopedia","Start"]:
  hit(JOY_BUTTON_RIGHT_SHOULDER)
  check(paused and m.section_name()==label,"Single press to "+label+" got "+m.section_name())
  if label=="Field link":
   for frame in 14:await process_frame
  await shot("tabs-"+label.to_lower().replace(" ","-"))
 for label in ["Encyclopedia","Field link","Journal","Inventory","Start"]:
  hit(JOY_BUTTON_LEFT_SHOULDER)
  check(paused and m.section_name()==label,"Reverse to "+label)
 if errors.is_empty():print("NOTEBOOK TABS: PASS")
 quit(errors.size())
