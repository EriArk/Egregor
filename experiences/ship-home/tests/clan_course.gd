# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://clan-qa-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false)
 w=h.walker
 await frames(5)
 var terminal=h.computer
 terminal.open(terminal.CLAN)
 var slot:int=terminal.items.find_custom(func(row):return row.id=="clan-course")
 check(slot>=0,"Bridge offers private transit")
 if slot>=0:
  var origin:int=h.flight.berth
  var destination:int=h.flight.avionics.target
  terminal.index=slot;terminal.draw_selection()
  check(terminal.action.visible,"Course action")
  if FileAccess.file_exists(h.ClanVisit.SOURCE):
   terminal.activate();await frames(12)
   check(h.clan_course>0 and h.crossing_panel.visible,"Engaged autopilot")
   tap(JOY_BUTTON_A);await frames(3)
   check(h.clan_course==0 and not h.crossing_panel.visible and not h.clan_visit,"Cancel autopilot")
   check(h.flight.berth==origin and h.flight.avionics.target==destination,"Unchanged public route")
   h.flight.avionics.charge=1
   check(h.clan_interlock()!="","Shift lock")
   h.flight.avionics.charge=0
  else:check(terminal.action.disabled,"Missing content explained")
 terminal.close()
 if errors.is_empty():print("CLAN COURSE: PASS")
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
