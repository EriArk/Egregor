# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The Meridian optic looks west along -X. Its two rims cut the existing
## Reed route, not the cabin scene displaced by a fold in the ruin.
const Course=preload("../pier03/ferry/course.gd")
const Line=preload("../public_line.gd")
const Catalog=preload("../relic_catalog.gd")
const INDEX:=0
const RADIUS:=54.
const HALF:=Catalog.CORE.z
const CLEARANCE:=2.
const CONTROL:=5
const LINE:=Course.LINE
static var cove:=Course.cove_plate()
static var lab:=Course.lab_plate()
static var centre:=_intersection()
static var first:=centre-Vector3.BACK*HALF
static var last:=centre+Vector3.BACK*HALF

static func service(clock:float)->Dictionary:
 return Line.service(floori(clock),LINE)

static func _intersection()->Vector3:
 var depth:float=Catalog.SITES[INDEX].p.z
 var run:=service(0.)
 var p:=Course.point(cove,lab,run,_at_depth(run,depth))
 return Vector3(p.x,p.y,depth)

static func _at_depth(run:Dictionary,depth:float)->float:
 var lo:float=run.leave
 var hi:float=run.arrive
 var positive:bool=run.origin==Course.COVE
 for i in 21:
  var mid:=(lo+hi)*.5
  var p:=Course.point(cove,lab,run,mid)
  if (p.z<depth)==positive:lo=mid
  else:hi=mid
 return (lo+hi)*.5

static func on_axis(p:Vector3)->bool:
 var v:=p-centre
 return v.is_finite() and v.x*v.x+v.y*v.y<=RADIUS*RADIUS

static func inside(p:Vector3)->bool:
 return absf(p.z-centre.z)<=HALF and on_axis(p)

static func hull(run:Dictionary,clock:float)->Vector3:
 if run.riders<1 or clock<run.leave or clock>=run.arrive:return Vector3.INF
 return Course.point(cove,lab,run,clock)

# Forecasts are for planning and cross-checking receipts only. An observation
# must still sample a moving ship and both boundaries in the right order.
static func transit(run:Dictionary)->Vector2i:
 var outward:bool=run.origin==Course.COVE
 var start:float=_at_depth(run,first.z if outward else last.z)
 var stop:float=_at_depth(run,last.z if outward else first.z)
 # Milliseconds relative to the beginning of this service fit a Vector2i
 # even on a long-lived campaign.
 var epoch:int=run.number*Line.LEG
 return Vector2i(roundi((start-epoch)*1000.),roundi((stop-epoch)*1000.))

static func next(at:int)->Dictionary:
 var run:=service(at)
 var span:=transit(run)
 if run.number*Line.LEG+span.x*.001<float(at)+CLEARANCE:
  run=service(run.arrive)
  span=transit(run)
 return {"number":run.number,"origin":run.origin,"enter":run.number*Line.LEG*1000+span.x,
  "leave":run.number*Line.LEG*1000+span.y}

# Refine an observed switch, never an unobserved crossing. The host can be
# advancing by a large batch of seconds or sitting at the instrument.
static func edge(run:Dictionary,at:int,entering:bool)->int:
 var lo:=at-1.
 var hi:=float(at)
 for i in 14:
  var mid:=(lo+hi)*.5
  if inside(hull(run,mid))==entering:hi=mid
  else:lo=mid
 return roundi((hi+lo)*500.)
