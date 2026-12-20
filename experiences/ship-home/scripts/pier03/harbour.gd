# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One public Pier 03, with the nursery selling the island's real stock,
## the existing dispatch desk and a straight passage across to Reed.
const Plan=preload("plan.gd")
const Wharf=preload("wharf/wharf.gd")
const Lights=preload("park/art.gd")
const Shift=preload("res://scripts/shift_worker.gd")
const Work=preload("wharf/cooperative.gd")

static func build(f,shore:Node3D,center:Vector3,layout:Dictionary,district:Dictionary)->void:
 var wharf:=Wharf.new()
 wharf.name="DistrictQuay";wharf.transform=Plan.LOCAL;shore.add_child(wharf)
 var worker:=Shift.new()
 worker.place(wharf,Plan.FLORIST,.505,"Casual_Female",Color(district.color),1.,"orchard/florist","attendant")
 # Shift faces its parent's -Z. Her counter faces the lane, rotated by 14°.
 worker.rotation.y=PI+deg_to_rad(14.)
 # Match the opal bollards on the way down and the two front pendants.
 # They use the same local dusk clock and reflection budget as the park.
 for p:Vector3 in [Vector3(-5.34,1.08,-1.56),Vector3(-4.857,1.14,-6.32),Vector3(-5.35,1.12,-10.97),Vector3(-6.57,.97,-20.24)]:
  Lights.lantern(wharf,p,3.25,.71)
 var stall:=Transform3D(Basis(Vector3.UP,deg_to_rad(14.)),Vector3(-8.85,0.,-14.55))
 for p:Vector3 in [Vector3(1.886,2.32,.581),Vector3(-1.859,2.18,.451)]:
  Lights.lantern(wharf,stall*p,4.12,.95)
 f.orchard_weather.bind_quay(wharf)
 f.quay_workers[1]=worker
 f.quay_desks[1]=center+Plan.LOCAL*Plan.TILL
 f.fishing_spots[1]=center+Plan.LOCAL*Plan.FISH
 preload("res://scripts/scan_target.gd").attach(wharf,"orchard-pier",Plan.FISH+Vector3(-1.65,.56,-.4))
 f.solid(center+Plan.LOCAL*Vector3(-8.85,1.54,-14.55),Vector3(7.7,3.2,7.3))
 f.solid(center+Plan.LOCAL*Vector3(-1.,1.35,-18.85),Vector3(3.17,2.72,1.54))
 layout["waterfront"]=Plan.WATERFRONT.duplicate()
 if f.avionics.world.company.office(f.avionics.world,1):
  var path:=Node3D.new()
  path.name="Cooperative";path.position=Plan.WORKS;shore.add_child(path)
  var room:=Work.new()
  room.install(path,f.art,f.WALK_LAYER,1,district)
  f.workrooms[1]=room
  f.solid(center+Plan.WORKS+Work.OFFSET+Vector3(0,1.51,.2),Vector3(6.4,3.58,4.52))
  layout.waterfront.append(Plan.WORKSHOP)
