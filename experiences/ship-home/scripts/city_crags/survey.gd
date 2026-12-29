# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Trace a bed on the triangulated ground. All coordinates are island metres.
## Along the strike, the exposed face is on the left in the XZ plane.
const Coast = preload("../island_coast.gd")
const Site = preload("../nearshore/site.gd")
const SEA := Coast.SEA_Y
enum { DIVIDE, BENCH, SPUR, FIN, TIDAL }

class Bed:
	var start: Vector2
	var stop: Vector2
	var strike: Vector2
	var face: Vector2
	var width: float
	var lift: float
	var kind: int
	var seed: int
	var bays: int
	var pieces: int

	func _init(a: Vector2, b: Vector2, radius: float, relief: float,
			style: int, key: int, count: int, blocks: int) -> void:
		start = a
		stop = b
		strike = a.direction_to(b)
		face = Vector2(-strike.y, strike.x)
		width = radius
		lift = relief
		kind = style
		seed = key
		bays = count
		pieces = blocks

class Station:
	var p: Vector2
	var width: float
	var bottom: float
	var foot: float
	var rear: float
	var datum: float
	var height: float
	var grade: float
	var cut: float
	var along: float
	var grain: float
	var joint: float

var coast := Coast.new(true)
var keep: Array[Rect2] = []

func _init(trail, layout: Dictionary) -> void:
	# Include the eventual aircraft margin in the protected approach. Even
	# a guest installation without a garden layout must respect the deeds.
	keep.append(Rect2(-60,44,72,Site.RADIUS*2.).grow(3.2))
	keep.append(Rect2(-61,-25,132,95).grow(14.))
	var plots := {}
	for row: Array in Site.District.LOTS.values():
		plots[row[0]] = true
	for zone: Rect2 in layout.get("waterfront", []):
		plots[zone] = true
	for road: Dictionary in trail.lanes:
		var a := Vector2(road.a.x, road.a.z)
		var b := Vector2(road.b.x, road.b.z)
		plots[Rect2(a, Vector2.ZERO).expand(b).grow(road.width*.5+.21)] = true
	for area: Rect2 in plots:
		keep.append(area.grow(14.))

func clear(zone: Rect2) -> bool:
	for parcel: Rect2 in keep:
		if parcel.intersects(zone, true):
			return false
	return true

func height(p: Vector2) -> float:
	return coast.shore_height(p, Site.RADIUS, Site.ANGLE, "ridge")

func _shore(sector: float) -> Vector2:
	var theta := TAU * sector / Coast.SEGMENTS
	return coast.polar(theta, Site.RADIUS * coast.headland(theta, Site.ANGLE) * .97)

func littoral(arc: Vector2, seed_id: int, width: float, height_m: float) -> Bed:
	return Bed.new(_shore(arc.x), _shore(arc.y), width, height_m, TIDAL, seed_id, 14, 2)

# Find the dry support on a bent headland. The last 3% of the coastal
# triangles are outside the domain of shore_height, including at low tide.
func _strand(p: Vector2, face: Vector2, reach: float) -> Vector2:
	var inland := p-face*reach
	var outer := p+face*reach
	if not is_finite(height(inland)) or is_finite(height(outer)):
		return Vector2.INF
	for i in 7:
		var mid := (inland+outer)*.5
		if is_finite(height(mid)):
			inland = mid
		else:
			outer = mid
	return inland-face*1.1

func _level(p: Vector2) -> float:
	var h := height(p)
	return h if is_finite(h) else SEA

# A number belongs to a fault station, never to a global random stream.
# Removing a protected spur cannot change any other face on the island.
static func grain(seed_id: int, i: int, salt: int) -> float:
	var x := (seed_id*374761393 + i*668265263 + salt*1274126177) & 0x7fffffff
	x = ((x ^ (x >> 13))*1274126177) & 0x7fffffff
	return float(x ^ (x >> 16))/1073741824. - 1.

# Centre, half span and relative height of the resistant masses. The
# long, low shoulder behind the college has a different horizon from the
# high divided saddle in the north, even at the coarsest distance.
const MASSES := {
	3:  [Vector3(.31,.36,.55), Vector3(.64,.32,.38)],
	7:  [Vector3(.26,.29,.39), Vector3(.58,.36,.81), Vector3(.81,.21,.47)],
	12: [Vector3(.23,.33,.54), Vector3(.48,.33,.83), Vector3(.79,.23,.42)],
	14: [Vector3(.26,.28,.57), Vector3(.61,.42,.46)],
	17: [Vector3(.29,.33,.64), Vector3(.52,.27,.48), Vector3(.75,.31,.32)],
	20: [Vector3(.44,.46,.42), Vector3(.73,.23,.57)],
	22: [Vector3(.22,.24,.38), Vector3(.57,.42,.58)],
	25: [Vector3(.41,.4,.48), Vector3(.78,.25,.29)],
	31: [Vector3(.28,.26,.32), Vector3(.62,.39,.59)],
	36: [Vector3(.34,.39,.74), Vector3(.76,.27,.43)],
	38: [Vector3(.31,.35,.45), Vector3(.58,.32,.65), Vector3(.83,.20,.27)],
	41: [Vector3(.26,.25,.54), Vector3(.58,.37,.32)]
}

static func _profile(bed: Bed, u: float) -> float:
	if bed.kind in [SPUR,FIN]:
		var t := (u-.5-.12*grain(bed.seed,1,7))/.51
		return .76*maxf(0.,1.-t*t)
	if bed.kind == TIDAL:
		return .39+.22*sin(PI*u)+.11*sin(7.8*u+bed.seed)
	var height_ratio := .08
	for dome: Vector3 in MASSES.get(bed.seed,[Vector3(.49,.45,.58)]):
		var t := (u-dome.x)/dome.y
		var cap := dome.z*smoothstep(0.,1.,1.-t*t)
		# A soft union leaves a saddle where two rounded shoulders meet.
		var overlap := maxf(0.,.15-absf(height_ratio-cap))
		height_ratio = maxf(height_ratio,cap)+overlap*overlap/.6
	return height_ratio

func _station(bed: Bed, i: int) -> Station:
	var row := Station.new()
	row.grain = grain(bed.seed,i,1)
	row.joint = grain(bed.seed,i,2)
	var jitter := 0. if i == 0 or i == bed.bays else .125*row.grain
	var u := (i+jitter)/bed.bays
	row.along = u
	var joint := .5+.23*grain(bed.seed,0,7)
	row.cut = 1.-smoothstep(.013,.103,absf(u-joint))
	var nose := smoothstep(0.,.19,u)*smoothstep(0.,.23,1.-u)
	var phase := float(bed.seed)
	var fold := .16*sin(5.3*u+phase)+.105*cos(10.7*u-phase*.5)
	var across := bed.face
	var axis := bed.start.lerp(bed.stop,u)
	var p := axis
	if bed.kind == TIDAL:
		p = _strand(p,across,bed.width*2.4)
		if not p.is_finite():
			return null
	else:
		# Keep the spine slow even where an individual ground triangle
		# is steep. The apron and back have separate ground contacts.
		p += across*bed.width*(fold+.035*row.grain-.082*row.cut)
	var ground := height(p)
	if bed.kind != TIDAL and (not is_finite(ground) or ground <= SEA+.08):
		var nearest := INF
		for side: float in [0.,-.48,.48,-.91,.91]:
			var q := axis+across*(bed.width*side)
			var h := height(q)
			var gap := q.distance_squared_to(p)
			if is_finite(h) and h > SEA+.08 and gap < nearest:
				nearest = gap
				ground = h
				row.p = q
		if not is_finite(nearest):
			return null
		p = row.p
	if not is_finite(ground):
		return null
	row.p = p
	var swell := .955+.078*sin(10.3*u+phase)+.045*row.joint-.072*row.cut
	row.width = bed.width*(.29+.71*nose)*swell
	var front := _level(p+across*row.width*1.06)
	var back := _level(p-across*row.width*.98)
	row.grade = clampf((back-front)/(2.*row.width),-1.,1.)
	row.foot = minf(front,ground)-.43
	row.rear = minf(back,ground)-.43
	row.datum = ground*.68+.16*(front+back)
	if bed.kind == TIDAL:
		row.foot = SEA-.64
		row.datum = SEA
	if i == 0 or i == bed.bays:
		row.foot = minf(row.foot,row.rear)
		row.rear = row.foot
	row.bottom = minf(row.foot,row.rear)-1.47
	if bed.kind == TIDAL:
		row.bottom = minf(row.bottom,SEA-6.4)
	row.height = bed.lift*_profile(bed,u)*nose
	return row

func trace(bed: Bed) -> Array[Station]:
	var rows: Array[Station] = []
	for i in bed.bays+1:
		var row := _station(bed,i)
		if row == null:
			rows.clear()
			return rows
		rows.append(row)
	# Filter the ground under the crown only. Copying every fold of
	# the terrain into all the ledges produced the old accordion edges.
	var skyline := PackedFloat32Array()
	for i in rows.size():
		var row := rows[i]
		var base := 0.
		for j in range(-2,3):
			base += rows[clampi(i+j,0,bed.bays)].datum*(3-absi(j))/9.
		var exposure := smoothstep(.24,.73,row.width/bed.width)
		var top := base+row.height*(1.-.088*row.cut)+row.grain*.26*exposure
		var lowest := minf(row.foot,row.rear)
		var limit := row.width*(2.02 if bed.kind == DIVIDE else 1.76)
		top = clampf(top,lowest+1.04,lowest+limit)
		skyline.append(lerpf(lowest+1.04,top,exposure))
	# A sharp hollow on just one side can truncate one station. Ease
	# that change into both neighbours without lifting the buried rim.
	for i in rows.size():
		var row := rows[i]
		var top := skyline[i]
		if i > 0 and i < bed.bays:
			top = .62*top+.19*(skyline[i-1]+skyline[i+1])
		row.foot = minf(row.foot,top-1.04)
		row.rear = minf(row.rear,top-1.04)
		row.height = top-row.foot
		row.bottom = minf(row.bottom,minf(row.foot,row.rear)-1.47)
	return rows

# The entire lower rim runs below the local slope. Check the centre of
# the bed and both edges, including the spans between measured stations.
func embed(bed: Bed, rows: Array[Station], lean: Vector2) -> void:
	var previous: Array[Vector2] = []
	for i in rows.size():
		var row := rows[i]
		var root := row.p+lean*(row.bottom-row.foot)
		var bounds: Array[Vector2] = [root+bed.face*row.width,root,root-bed.face*row.width*.96]
		var low := row.bottom
		for k in bounds.size():
			low = minf(low,_level(bounds[k])-1.42)
			if i > 0:
				var below := _level((previous[k]+bounds[k])*.5)-1.48
				rows[i-1].bottom = minf(rows[i-1].bottom,below)
				low = minf(low,below)
		row.bottom = low
		previous = bounds

# Short ribs overlap the parent inside its shoulders. Both are squat
# wedges, including the reverse buttress formerly cut as a narrow fin.
static func branch(main: Bed, rows: Array[Station], reverse: bool) -> Bed:
	var pick := roundi(main.bays*(.29+.07*grain(main.seed,2,8)))
	var other := roundi(main.bays*(.68+.065*grain(main.seed,2,9)))
	var first := rows[pick]
	var last := rows[other]
	var right := first.grade+.028*first.height >= last.grade+.028*last.height
	if reverse:
		right = not right
	var base := first if right else last
	var sign_x := 1. if right else -1.
	var run := main.start.distance_to(main.stop)
	var toe := base.p+main.face*base.width*(-.38 if reverse else .32)
	var end := toe+main.strike*sign_x*run*(.29 if reverse else .36)
	end += main.face*main.width*(-.86 if reverse else 1.04+.24*base.grade)
	var radius := main.width*(.54 if reverse else .61)
	var lift := minf(main.lift*.52,radius*1.36)
	return Bed.new(toe if right else end,end if right else toe,radius,lift,
			FIN if reverse else SPUR,main.seed+(52 if reverse else 23),5 if reverse else 7,1)
