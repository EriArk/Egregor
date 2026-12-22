# SPDX-License-Identifier: GPL-3.0-or-later
extends "region_stream.gd"
## Exercise the staged cabin. The physics driver is off, so fly the hull in
## flight coordinates and let the production render scheduler do all work.
func run() -> void:
 var h=await staged_ship()
 if not h:return
 var f=h.flight
 var cache=f.residency
 var baseline:=hash(f.obstacles_by_berth)
 var pier:Vector3=f.fishing_spots[9]
 var shell=f.chart_islands[f.Regions.BERTH_CONTACT[15]][0]
 # The meadow at berth 1 is intentionally preloaded during boarding.
 check(cache.places.keys()==[1] and cache.places[1].root.visible and not f.fishery and not f.lodge and not f.research,"Outer home islands start dormant")
 check(f.station_rooms.has(0) and f.station_rooms.has(f.lab.SITE) and f.harbor and f.quay_desks.has(1),"Home services remain available")
 print("Approach recipes ",cache.recipes.keys())
 f.reset(2)
 var gate=f.station_rooms[2]
 check(cache.places.size()==2 and cache.places.has(1) and cache.places[2].root.visible,"Restore arrival station beside the warm meadow")
 # Fly towards the canal in cruise. The survey starts ahead of the fixed
 # radius and all services must open well before communication range.
 await approach(f,15)
 check(f.atoll and not f.atoll.neighbours.is_empty() and f.quay_workers.has(15),"Canal residents ready on approach")
 check(not f.council and not f.station_rooms.has(7),"Unrelated places stay dormant")
 var town=f.atoll
 var hulls:=hash(f.obstacles_by_berth[15])
 f.location=f.BERTHS[15]+Vector3.UP*(cache.APPROACH+150.)
 f.velocity=Vector3.ZERO;f.sync_view()
 cache.update(f,cache.GRACE_SECONDS+1.)
 # Only one idle district retires per update. The meadow is first.
 check(not cache.places.has(1),"Release the preloaded meadow after leaving home")
 cache.update(f,0.)
 check(f.atoll==town and not f.station_rooms.has(2),"Keep the canal in the buffer and release the gate")
 f.location=f.BERTHS[15]+Vector3.UP*(cache.CLEAR+50.)
 f.sync_view()
 cache.update(f,cache.GRACE_SECONDS*.5)
 check(f.atoll==town,"A short detour keeps the same residents")
 f.reset(15)
 cache.update(f,cache.GRACE_SECONDS*.6)
 check(f.atoll==town,"Returning resets the idle period")
 f.reset(2)
 cache.update(f,cache.GRACE_SECONDS+1.)
 check(f.station_rooms[2]!=gate and not f.atoll and not f.quay_desks.has(15),"Retire districts independently of the region")
 check(shell==f.chart_islands[f.Regions.BERTH_CONTACT[15]][0],"No change to atlas relief")
 f.reset(15)
 check(f.atoll!=town and hash(f.obstacles_by_berth[15])==hulls,"Immediate arrival restores exact obstacles")
 # A transfer to a different berth must not flush a partially staged hall.
 cache.request(f,7)
 f.advance_region(1,true,7)
 check(not cache.places[7].root.visible and not f.station_rooms.has(7),"No partial station")
 h.store.shore_berth=10;h._outside(true)
 check(f.council and f.quay_desks.has(10) and not f.station_rooms.has(7),"Open the right shore without finishing another port")
 cache.update(f,cache.GRACE_SECONDS+1.)
 check(f.atoll and f.council,"Same-sector transport keeps ship and visitor")
 h.store.shore_berth=-1;h._outside(false)
 await approach(f,7)
 check(f.station_rooms.has(7),"Station hall opens on approach")
 f.reset(4)
 await approach(f,14)
 check(f.ranch and f.ranch.flocks.size()==2 and not f.kiln,"Ranch ready without the distant mine")
 f.reset(0)
 await settle(f)
 check(hash(f.obstacles_by_berth)==baseline,"No extra collision after a round trip")
 # Stop by every outer home port, including an abrupt return to the delta
 # from another berth. Check fishing and the research trail separately.
 for lap in 2:
  f.reset(9)
  check(f.fishery and f.fishing_spots[9].is_equal_approx(pier),"Delta fishing mark stays exact")
  f.reset(3)
  check(f.research and f.trails[3]==f.research.trail,"Research trail opens")
  f.reset(12)
  check(f.lodge and f.quay_workers.has(12),"Lodge opens")
  f.reset(0)
  await settle(f)
  check(not f.fishery and not f.lodge and not f.research and not f.trails.has(3),"No departed island references")
  check(hash(f.obstacles_by_berth)==baseline,"Home flight hulls restored")
 # Release a half-built home island even if its region will never be evicted.
 cache.request(f,9)
 f.advance_region(0,true,9)
 check(not cache.places[9].root.visible and f.fishery,"Delta is still hidden")
 f.reset(2)
 await settle(f)
 check(not cache.places.has(9) and not f.pending_regions.has(0) and not f.fishery,"Cancelled home build is reclaimable")
 f.reset(0)
 await settle(f)
 check(cache.places.keys()==[1] and cache.live.is_empty() and hash(f.obstacles_by_berth)==baseline,"Return to the initial home set")
 await transport(h)
 h.queue_free()
 await process_frame;await process_frame
 finish()

func transport(h) -> void:
 var f=h.flight
 var cache=f.residency
 f.reset(2)
 var station=f.station_rooms[2]
 h.fighter.crew_remote=true
 check(h.fighter.deploy().is_empty(),"Launch fighter")
 if h.bay.active:h.bay.skip=true;h.bay.advance(1./60.)
 check(not h.bay.active,"Clear the pressure lock before changing regions")
 h.fighter.position=f.BERTHS[10]+Vector3.UP*1500.
 for i in 300:
  await process_frame
  if cache.places.has(10) and cache.places[10].root.visible:break
 cache.update(f,cache.GRACE_SECONDS+1.)
 check(f.council and f.station_rooms[2]==station,"Separate fighter and carrier positions")
 h.fighter.finish(false)
 h.fighter.crew_remote=false
 # Move the Iris cabin while the ship stays at the station. The passenger
 # does not have a shore berth until disembarkation.
 var passage:Dictionary=f.avionics.world.passage
 passage.merge({"home":19,"dest":14,"phase":"outbound","leg":0,"step":0},true)
 h.show_sector(1,-1,true)
 var boat=h.ferry
 var from:Vector3=boat.position
 boat.position=boat.gate(14)+Vector3.UP*1200.
 for i in 300:
  await process_frame
  if cache.places.has(15) and cache.places[15].root.visible:break
 cache.update(f,cache.GRACE_SECONDS+1.)
 check(f.atoll and not f.council and f.station_rooms[2]==station,"Ferry replaces the fighter as the second viewpoint")
 boat.position=from
 passage.clear()
 h.show_sector(1)
 f.reset(0)
 await settle(f)
 check(cache.places.keys()==[1],"No stray transport pins")

func approach(f,site:int) -> void:
 var cache=f.residency
 f.mode=f.Mode.FLYING
 f.velocity=Vector3.FORWARD*f.Regions.CRUISE_SPEED
 f.location=f.BERTHS[site]+Vector3.BACK*(cache.APPROACH+500.)
 f.sync_view()
 for draw in 240:
  f.location+=f.velocity/30.
  f.sync_view()
  await process_frame
  if draw==2:check(cache.places.has(site),"Course predicts berth "+str(site))
  if cache.places.has(site) and cache.places[site].root.visible:
   var distance:float=f.location.distance_to(f.BERTHS[site])
   print("Ready ",f.NAMES[site]," · ",draw+1," frames · ",roundi(distance)," m")
   check(draw>=3 and distance>850.,"Distributed work before hail")
   return
 check(false,"Approach timeout "+str(site))

func settle(f) -> void:
 f.residency.update(f,f.residency.GRACE_SECONDS+1.)
 for i in 500:
  await process_frame
  if f.residency.retiring.is_empty() and f.residency.places.size()<=1 and f.residency.live.size()<=1 and not f.pending_regions.has(0):return
 check(false,"Cleanup timeout")
