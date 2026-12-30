# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Route 03. The physical ferry and an instrument left in another sector
## must agree down to the two loading plates. No dependency on a live hull.
const Plan=preload("../plan.gd")
const Regions=preload("../../egregore_regions.gd")
const LINE:=1
const COVE:=1
const LAB:=15
const DOOR:=-5.65
const LAB_QUAY:=Vector3(-5.92,.027,DOOR)
const LAB_LIP:=Vector3(-1.50,.027,-.23)

static func cove_plate()->Vector3:
 var frame:=Plan.LOCAL.translated(Regions.AUTHORED_CONTACTS[COVE].p+Regions.ISLAND_OFFSET)
 return frame*Plan.BERTH

static func lab_plate()->Vector3:
 var gate:=Regions.PIER_OFFSET
 gate.x=-gate.x
 var berth:Vector3=Regions.AUTHORED_CONTACTS[LAB].p+Vector3.UP*Regions.GROUND_Y+gate
 return berth+LAB_LIP-(Plan.LOCAL.basis*Basis(Vector3.UP,Plan.YAW))*LAB_QUAY

static func point(echo:Vector3,lab:Vector3,run:Dictionary,clock:float)->Vector3:
 var elapsed:float=clock-run.leave
 var remaining:float=run.arrive-clock
 var lift:=smoothstep(2.45,8.0,minf(elapsed,remaining))
 var t:=smoothstep(run.leave+8.,run.arrive-8.,clock)
 var start:=echo if run.origin==COVE else lab
 var end:=echo if run.dest==COVE else lab
 var arc:=sin(t*PI)
 return start.lerp(end,t)+Vector3(-22.*arc,18.*lift+35.*arc,0.)
