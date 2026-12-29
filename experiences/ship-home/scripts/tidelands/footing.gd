# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Determine what the pilot's boot actually touches. Use the collision
## position and floor normal, never the camera height or the planet label.
const Coast=preload("../atlas_coast.gd")
const Town=preload("../districts/survey.gd")
const Pad=preload("../frontier_pad.gd")
const QUAY:=Rect2(7.5,-4.5,11.,9.)
const FOAM:=Coast.SEA_Y-Coast.GAP

# Keep the material boundaries in field coordinates, including flights
# that land on the far side of an island. Service structures sit above
# the underlying soil even at high water.
static func shore(foot:Vector3,normal:Vector3,biome:String,village:bool,style:String="")->String:
 if not foot.is_finite() or not normal.is_finite():return "stone"
 var xz:=Vector2(foot.x,foot.z)
 if absf(foot.y)<.20:
  if xz.length_squared()<Pad.RADIUS*Pad.RADIUS:
   if xz.length_squared()>55.:return "copper"
   match biome:
    "prism":return "glass"
    "ember":return "copper"
   return "timber"
  if QUAY.has_point(xz):return "timber"
 if village and (Town.LANDING.has_point(xz) or Town.PARCEL.has_point(xz)):
  if Town.LANDING.has_point(xz) or style=="estuary":return "timber"
  return "stone"
 var height:=foot.y-FOAM
 if height<.015:return "water"
 if biome=="ember":return "basalt"
 # The same sand line as the terrain material. Sand tapers into the
 # ground cover above the wash. Rock stays audible on steep faces.
 if normal.y<.83:return "glass" if biome=="prism" else "stone"
 if height<.57 and xz.length_squared()>19.*19.:return "sand"
 match biome:
  "prism":return "glass"
  "fen","reed","autumn":return "leaves"
 return "grass"

static func surface(v,p:Vector3,up:Vector3)->String:
 if v.waterfront.on_deck():return "timber"
 if v.hydro.inside():
  match v.hydro.role:
   "mine":return "basalt"
   "garden":return "stone"
  return "copper"
 if v.garden.room:return "stone"
 if v.room:return "copper"
 if v.shop:return "timber"
 if v.hydro.network and v.hydro.on_lift(v,p):return "copper"
 if not v.shore.climate:
  if v.entry.kind=="station":return "copper"
  if v.entry.kind=="relic":return "stone"
  return "glass"
 var town=v.shore.town
 return shore(p,up,v.entry.habitat.biome,town!=null,town.plan.style if town else "")

static func material(home,soft:bool,up:Vector3)->String:
 var v=home.frontier
 if v.visiting and v.shore:return surface(v,v.local(),up)
 if not v.active and not home.outside:return "ship"
 if soft:return "grass"
 if home.outside and not v.active and home.passage_site()==1:return "timber"
 return "stone"

# Switching rooms or leaving the ground resets short-lived grit and water
# on the soles. A walk between two surfaces on one shore keeps the traces.
static func room_id(home)->int:
 var v=home.frontier
 if not v.active:
  return 1 if not home.outside else 10+int(home.passage_site())
 if not v.visiting or not v.shore:return 0
 if v.hydro.inside():return v.hydro.room.get_instance_id()
 if v.room:return v.room.get_instance_id()
 if v.shop:return v.shop.get_instance_id()
 if v.garden.room:return v.garden.room.get_instance_id()
 if v.under.room:return v.under.room.get_instance_id()
 if v.waterfront.on_deck():return v.waterfront.pier.get_instance_id()
 return v.shore.get_instance_id()
