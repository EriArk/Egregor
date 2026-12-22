# SPDX-License-Identifier: GPL-3.0-or-later
extends "pier03_ferry.gd"
## The permanent map, including its water camera, outlives the detailed
## landing. A second visit must rebind the lights, seats, workers and hulls.
func run()->void:
 h=load("res://main.tscn").instantiate()
 h.staged_start=true
 h.hide()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.show()
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host()
 h.store.directory="user://echo-return-"+str(Time.get_ticks_usec())
 profile("visitor")
 var f=h.flight
 var sites=f.residency
 if not check(f.stream_on_jump and sites.places.has(1),"Echo staged on arrival"):h._finish_exit(1);return
 var original:Node3D=sites.places[1].root
 var seats:=0
 var lamps:=0
 var timber:=0
 var hulls:=0
 var trees:=0
 var baskets:=0
 for visit in 2:
  for i in 10:await physics_frame
  var shore:Node3D=sites.places[1].root
  var climate=f.climates[1]
  var weather=f.orchard_weather
  var wharf=shore.find_child("DistrictQuay",true,false)
  if not check(shore.is_visible_in_tree() and wharf!=null and weather.cedar!=null,"Ready before visitor steps off"):h._finish_exit(1);return
  check(wharf.get_node("Deck").layers & weather.MIRROR_LAYER != 0,"New wharf reflects in both directions")
  check(climate.habitat_ready and climate.trunks.size()>150,"Full grove")
  check(h._station()=="ferry_pier","Ticket prompt after unloading")
  h.harvest.nearby(h)
  check(h.harvest.generation==f.orchard_park.generation and h.harvest.sites.has("fruit/mother"),"Current fruit index")
  if visit==0:
   baskets=h.harvest.sites.size()
   lamps=climate.porches.size()
   seats=f.orchard_park.places.size()
   trees=climate.trunks.size()
   hulls=f.obstacles_by_berth[1].size()
   timber=weather.cedar.get_instance_id()
   check(lamps>=36 and seats==16,"Park lamps and seats")
   h._outside(false)
   f.reset(6)
   h.store.berth=6
   h.show_sector(f.avionics.sector)
   sites.forget(f,1,true)
   check(not original.visible and not climate.habitat_ready and climate.porches.is_empty(),"Unload old shore")
   check(f.orchard_park.places.is_empty() and weather.cedar==null and weather.village==null,"Release dependent references")
   # Return while the old site is still retiring to catch stale references.
   f.reset(1)
   h.store.berth=1
   h.step_onto_pier(1)
  else:
   check(weather.cedar.get_instance_id()!=timber,"Decor rebound")
   check(lamps==climate.porches.size() and seats==f.orchard_park.places.size(),"No light or seat duplication")
   check(baskets==h.harvest.sites.size(),"Same fruit after reload")
   check(trees==climate.trunks.size() and hulls==f.obstacles_by_berth[1].size(),"Same grove and obstacles")
   check(shore.is_ancestor_of(f.quay_workers[1]),"Current worker")
 if not errors:print("PASS: Echo revisit · ",trees," trees, ",baskets-trees," bushes, ",lamps," lamp positions, ",seats," seats, ",hulls," flight hulls")
 h._finish_exit(int(errors>0))
