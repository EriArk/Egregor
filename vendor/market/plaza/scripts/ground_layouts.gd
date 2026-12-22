# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A layout is a brush for ordinary plan rows. One save, one undo. It creates
## no permanent group, unlock, alternate layout format or local-only objects.
const Plan=preload("ground_plan.gd")
const TITLES:=[
	["Workshop village","Production hub"],
	["Lagoon lodge","Habitat court"],
	["Seaside market","Trade concourse"]
]
const BLUEPRINTS:=[
	[["hall",0,0,0,0],["gallery",0,6,1,0],["shop",-6,0,1,1],
	 ["lab",6,0,3,2],["quarters",0,-5,0,0],["receiver",4,5,0,0],
	 ["tree",-5,6,0,1],["bed",7,5,0,1],["lamp",-3,8,0,0],["lamp",3,8,0,0]],
	[["hall",0,-1,0,0],["quarters",-6,-1,1,1],["quarters",6,-1,3,0],
	 ["pool",0,5,0,0],["bench",-4,5,1,0],["bench",4,5,3,0],
	 ["pine",-6,7,0,2],["tree",6,7,0,3],["lamp",0,-5,0,0]],
	[["gallery",0,0,0,0],["food",0,-4,0,4],["cloth",-5,0,1,1],
	 ["games",5,0,3,3],["gate",0,6,0,0],["tree",-4,5,0,0],["pine",4,5,0,0],
	 ["table",0,-7,0,0],["bench",0,-9,0,0]]
]

static func layout(index:int,origin:Vector2i,turn:int,tint:int) -> Array:
	var rows:=[]
	for spec in BLUEPRINTS[index]:
		var p:=Vector2i(spec[1],spec[2])
		for i in turn:p=Vector2i(p.y,-p.x)
		rows.append([spec[0],origin.x+p.x,origin.y+p.y,(spec[3]+turn)%4,(spec[4]+tint)%Plan.TINTS.size()])
	return rows

static func issue(plan:Plan,items:Array) -> String:
	if plan.rows.size()+items.size()>Plan.LIMIT:return "Not enough space in plan"
	# Add quarters first for the staffing check even if the drawing lists
	# the workshop first. Never mutate the active grid for a preview.
	var trial:=Plan.new()
	trial.sites=plan.sites;trial.spawn=plan.spawn;trial.reach=plan.reach
	trial.rows=plan.rows.duplicate()
	for workplaces in [false,true]:
		for row in items:
			if (row[0] in Plan.JOBS)!=workplaces:continue
			var blocked:=trial.conflict(row)
			if not blocked.is_empty():return blocked
			trial.rows.append(row)
	return ""
