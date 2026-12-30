# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Threshold is one planting plan. The same survey and drawing tools accept
## other settlement cuts, local door frames and island terrain recipes.
const Plan = preload("../nearshore/plan.gd")
const Site = Plan.Site
const Survey = preload("survey.gd")
const Terrace = preload("terrace.gd")
const Orchard = preload("orchard.gd")
const Borders = preload("borders.gd")
const Walls = preload("../nearshore_arch/walls.gd")

# XZ, canopy radius and the bearing of the heaviest, fruit-bearing spur.
# Old kitchen rows, two trees below the school and the western windbreak.
const TREES := [
	Vector4(-8.07,18.63,1.84,-1.96), Vector4(5.31,18.91,1.78,-2.73),
	Vector4(-21.26,-11.59,1.93,1.54), Vector4(-18.88,-16.22,1.80,2.48),
	Vector4(-23.46,-18.97,1.97,.82), Vector4(-1.12,-15.91,1.79,1.25),
	Vector4(3.43,-17.41,2.13,2.24), Vector4(-44.64,23.68,1.74,-2.09),
	Vector4(-42.36,27.17,1.48,.91)]
# The stone courses pair across a slope. Face the taller half downhill.
# Each composition is optional on steeper terrain or if a street moves.
const BEDS := [
	[Vector2(-8.81,15.27),Vector2.UP,Vector2(2.96,1.09),"academy",true],
	[Vector2(-21.64,-8.57),Vector2.DOWN,Vector2(4.72,1.31),"dorm",true],
	[Vector2(-30.0,1.04),Vector2.DOWN,Vector2(1.46,1.19),"clinic",false],
	[Vector2(7.32,21.94),Vector2.DOWN,Vector2(3.85,1.19),"smith",true],
	[Vector2(2.46,-12.73),Vector2.UP,Vector2(4.55,1.31),"cafe",false],
	[Vector2(7.41,-13.47),Vector2.LEFT,Vector2(3.22,1.08),"magic",true],
	[Vector2(-45.39,26.62),Vector2.LEFT,Vector2(1.96,1.08),"clinic",true],
	[Vector2(-38.66,20.04),Vector2.DOWN,Vector2(2.18,1.09),"council",false]]
# Low-growing companions at the ends of rows and beside the garden steps.
const HEDGES := [
	Vector3(-20.03,15.76,.57), Vector3(-21.02,16.91,.47), Vector3(-18.84,23.71,.56),
	Vector3(-9.78,20.97,.61), Vector3(-6.17,20.91,.68), Vector3(-5.99,17.43,.67),
	Vector3(-24.46,-10.42,.95), Vector3(-24.65,-12.36,.83), Vector3(-17.29,-11.74,.77),
	Vector3(-17.91,-9.79,.90), Vector3(-13.64,-21.42,.95),
	Vector3(-6.55,33.02,.87), Vector3(-8.39,32.67,.74), Vector3(-19.54,32.82,.87),
	Vector3(-21.49,33.14,.84), Vector3(-18.08,32.10,.47),
	Vector3(8.06,18.52,1.07), Vector3(9.96,19.24,.79), Vector3(10.41,21.1,.65),
	Vector3(7.34,-9.76,.74), Vector3(7.41,-11.06,.58), Vector3(20.77,-7.14,.86),
	Vector3(5.48,-14.53,.65), Vector3(-42.87,11.49,.74), Vector3(-42.77,13.09,.68),
	Vector3(-42.15,22.04,.73), Vector3(-38.71,21.84,.75), Vector3(-44.50,28.17,.42)]

func mount(origin: Node3D, art, layer: int, plan: Plan) -> Dictionary:
	if not is_instance_valid(origin) or not is_instance_valid(art) or layer <= 0 or not plan:
		push_error("Orchard requires a resident island, ShipInterior, walking layer and route")
		return {}
	var island: Dictionary = Site.Channel.SEED[0].islands[0]
	var land := Survey.new([island.contour[0],island.contour[1],island.form],plan.lanes,plan.gardens())
	# Include the swept volume for the approach from +Z, not just the pad.
	# The flight registry grows each raw envelope by another 3.1 metres.
	var deck := Survey.xz(Site.LAST_FLOOR)
	land.apron = Rect2(deck-Vector2.ONE*16.4,Vector2(32.8,2.*island.contour[0]))
	land.protect(Site.LANDING,Vector3(-46,0,40),2.3)
	for id: String in ["yard","academy","quay","deck","alder"]:
		land.protect(Site.LANDING,Site.at(id),1.95)
	var houses := {}
	for id: String in Site.BUILDINGS:
		houses[id] = Site.frame(id)
	return plant(origin,layer,land,houses,TREES,BEDS,HEDGES,Vector2(-8.24,22.91))

# Independent of the atlas and player. Only the caller owns exclusions for
# landing, activities, platforms and existing buildings. +Z porch, +X gallery.
func plant(origin: Node3D, layer: int, land: Survey, houses: Dictionary, trees: Array,
		beds: Array, hedges: Array, pool := Vector2.INF) -> Dictionary:
	var kit := Terrace.new(land,layer)
	var flowers := Borders.new(kit)
	var orchard := Orchard.new(kit)
	for frame: Transform3D in houses.values():
		land.door(frame,Vector3.BACK,3.78)
		land.door(frame,Vector3.RIGHT,3.54)
	for id: String in houses:
		# A wide frontage can occupy the whole street-side buffer. Attach
		# to an existing side box when the porch is reserved for traffic.
		for side: float in [-1.,1.]:
			for wall: int in [0,3]:
				if not Walls.planter(id,wall,side):
					continue
				var face := Transform3D(Basis(Vector3.UP,wall*PI*.5),Vector3.ZERO)
				var middle := (Walls.DEPTH + Walls.opening(wall))*.5
				if flowers.sill(houses[id]*face,id,side,middle):
					break
		_frontage(flowers,houses[id],id)
	if pool.is_finite():
		if not flowers.terrace(pool,Vector2.UP,Vector2(3.39,1.56),"magic",false,true):
			flowers.terrace(pool+Vector2(.32,.35),Vector2.UP,Vector2(2.73,1.31),"magic",false,true)
	var missed := PackedInt32Array()
	for i in trees.size():
		var row: Vector4 = trees[i]
		var p := Vector2(row.x,row.y)
		if not orchard.tree(p,row.z,i%3,row.w) and not orchard.tree(p,row.z*.84,i%3,row.w):
			missed.append(i)
	var walls: Array = []
	for bed: Array in beds:
		if flowers.terrace(bed[0],bed[1],bed[2],bed[3],bed[4]):
			walls.append(bed)
	for i in missed:
		if not kit.has_room(5700) or kit.hulls.size()>=Terrace.MAX_HULLS:
			break
		var row:Vector4=trees[i]
		orchard.gap(Vector2(row.x,row.y),row.z,i%3,row.w)
	for h: Vector3 in hedges:
		if not kit.has_room(3300):
			break
		var p := Vector2(h.x,h.y)
		orchard.shrub(p,h.z,_nearest(houses,p),h.x*.28+h.y)
	_verges(land,flowers,houses,walls)
	return kit.publish(origin)

# Prefer the two front corners. On a busy intersection move the planting
# round to the open jamb or the shared strip between the next two houses.
func _frontage(flowers: Borders, frame: Transform3D, id: String) -> void:
	var role := id if Borders.SPECIES.has(id) else "dorm"
	var front := Survey.xz(frame.basis.z)
	var found := false
	for side: float in [-1.,1.]:
		var p := Survey.xz(frame*Vector3(4.48*side,0.,5.94))
		if flowers.border(p,front,role,1.56):
			found = true
	if found:
		return
	for z: float in [3.02,-3.04]:
		for side: float in [-1.,1.]:
			var p := Survey.xz(frame*Vector3(6.*side,0.,z))
			if flowers.border(p,front,role,1.42):
				return
	for side: float in [-1.,1.]:
		var p := Survey.xz(frame*Vector3(3.89*side,0.,-5.97))
		if flowers.border(p,-front,role,1.76):
			return

func _nearest(houses: Dictionary, p: Vector2) -> String:
	var nearest := INF
	var role := "dorm"
	for id: String in houses:
		var frame: Transform3D = houses[id]
		var d := Survey.xz(frame.origin).distance_squared_to(p)
		if d < nearest and Borders.SPECIES.has(id):
			nearest = d
			role = id
	return role

func _in_town(houses: Dictionary, p: Vector2) -> bool:
	for frame: Transform3D in houses.values():
		if p.distance_squared_to(Survey.xz(frame.origin)) < 19.*19.:
			return true
	return false

func _verges(land: Survey, flowers: Borders, houses: Dictionary, walls: Array) -> void:
	# Carry the planting past the squared end of a retaining course. Leave
	# room for the long strips on the pedestrian route through the square.
	var remaining := 26
	for row: Array in walls:
		var outward: Vector2 = row[1]
		var across := outward.orthogonal()
		for direction: float in [-1.,1.]:
			if remaining <= 20 or not flowers.k.has_room(1650):
				break
			var at: Vector2 = row[0] + outward*.29 + across*direction*(row[2].x*.5+1.07)
			if flowers.border(at,outward,row[3],1.67,true):
				remaining -= 1
	# Two neighbouring drifts, a gap, then the opposite bank. Cadence depends
	# on the lane, not traversal order or random state. Leave long views open.
	# Prioritize the long descents if the near-field budget is tight.
	var runs := land.streets.duplicate()
	runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return absf(a.a.y-a.b.y) > absf(b.a.y-b.b.y))
	for lane: Dictionary in runs:
		var a: Vector2 = lane.a
		var b: Vector2 = lane.b
		var length := a.distance_to(b)
		if length < 6.:
			continue
		var normal := (b-a).normalized().orthogonal()
		var side := -1. if sin(a.x*.53+b.y*.35)<0. else 1.
		for i in 3:
			if not flowers.k.has_room(324):
				return
			var face := normal * (side if i<2 else -side)
			var p := a.lerp(b,[.32,.68,.50][i])-face*(float(lane.edge)+.65+.17*i)
			if not _in_town(houses,p):
				continue
			var size := clampf(.29*length,1.65,3.12)
			if flowers.border(p,face,_nearest(houses,p),size,true):
				remaining -= 1
				if remaining <= 0:
					return
