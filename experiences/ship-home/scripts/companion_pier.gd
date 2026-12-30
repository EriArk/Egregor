# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A pier bookmark belongs to the pilot. It cannot steer the ship, replace
## a tracked job or reveal another island. Advice reads the same depth
## bands as the rod, without creating a specimen or writing the library.
const Catch=preload("shore_catch.gd")
const TIP:="There’s a fish by the pier we haven’t studied yet. Want a tip on where to cast?"
const TOPIC:="Any fishing here?"
const LEAD:="Try a cast of %d m. There’s a fish out there you’re missing from the guide. I want a look too!"
const KNOWN:="You know all the fish here. My pick? A glassfin. Try %d m."
const FULL:="The fish bag’s full. If the next one’s coming home with us, it’ll need a bit of room."
const MARK:="Mark pier"
const MOVE:="Move pin here"
const REMOVE:="Unmark pier"
const SET:="Pier marked. If you’ve got a route or a job to follow ashore, that comes first."
const CLEARED:="Pier marker removed."
const CAST:="%d m"
const AIM:=[6,12,16]

static func suggestion(site:int,known:Dictionary)->Dictionary:
 if not Catch.WATERS.has(site):return {}
 for reach in AIM:
  var id:=Catch.species_at(site,reach)
  if not known.has("sample/"+id):return {"fresh":true,"reach":reach}
 return {"fresh":false,"reach":AIM.front()}

# Mention a familiar hobby only after a real landing. A first-time
# angler can always ask, and a new keeper never unlocks an entry here.
static func timely(h,mem)->bool:
 var site:int=h.visit_berth()
 if not Catch.WATERS.has(site) or h.store.companion.get("last_port",-1)!=site:return false
 if mem.option_for("pier")==site or mem.option_for("suggested_pier")==site:return false
 if h.training.voyage or h.store.tracked_job!="" or h.companion.guide!="" or h.finds.visible:return false
 var a=h.flight.avionics
 if a.route>=0 or a.arrival_target>=0 or a.itinerary.active() or not a.world.devices.missing_power().is_empty():return false
 var caught:=0
 for key in Catch.SPECIES:
  if h.store.field_memory.has("sample/"+key):caught+=1
 if caught<2 and h.store.fish.size()<2:return false
 var detail:=topic(h,mem)
 return not detail.is_empty() and detail.fresh and detail.reach>0

static func topic(h,mem)->Dictionary:
 var f=h.flight
 if f.mode!=f.Mode.BERTH or f.expedition.away() or h.fold_space:return {}
 var site:int=h.visit_berth()
 if not f.fishing_spots.has(site) or not Catch.WATERS.has(site):return {}
 var occupied:=0
 var known:Dictionary=h.store.field_memory.duplicate()
 for sample in h.store.fish:
  known["sample/"+str(sample.species)]=true
  if sample.place!="tank":occupied+=1
 var state:=suggestion(site,known)
 var pin:int=mem.option_for("pier")
 var room:=occupied<Catch.BAG_LIMIT
 var answer:=LEAD if state.fresh else KNOWN
 return {"title":TOPIC,"icon":"fish","line":answer if room else FULL,
  "args":[state.reach] if room else [],"target":"","site":site,
  "reach":state.reach if room else 0,"fresh":state.fresh,
  "mark":REMOVE if pin==site else (MOVE if pin>=0 else MARK)}
