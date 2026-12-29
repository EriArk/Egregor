# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One cutting survey per mount. Work in the island's XZ plane all the
## way to shore_height, which interpolates the actual terrain triangles.
const Plan = preload("../nearshore/plan.gd")
const Coast = preload("../island_coast.gd")
const Stops = preload("../city_transit/threshold.gd")
const Site = Plan.Site
const District = Plan.District
const PITCH := 3.65
const TURN := 7
const CUTS := [
	Rect2(-55,49,60,101), # flight and recovery
	Rect2(-154,0,92,10),  # power crossing
	Rect2(2,59,90,10),    # southern tram approach
	Rect2(83,56,8,16)     # park descent
]
var coast := Coast.new(true)
var _keep: Array[Rect2] = []
var _near: Array[Rect2] = []

class Section:
	var p: Vector2
	var normal: Vector2
	var width: float
	var opening: float
	var link: float
	var points := PackedVector3Array()

	func _init(at: Vector2, outward: Vector2, span: float, path: float, other_floor: float) -> void:
		p = at
		normal = outward
		width = span
		opening = path
		link = other_floor

func _init(plan: Plan) -> void:
	for bounds: Rect2 in CUTS:
		_keep.append(bounds.grow(.10))
	for id: String in District.LOTS:
		var deed: Rect2 = District.LOTS[id][0]
		# Only the last .9 m of this terrain pad sits outside the
		# protected strip. Its crossing and station are reserved below.
		if id == "promenade":
			deed.end = Vector2(5.1,deed.end.y)
		_keep.append(deed.grow(-.01))
	for stop: Dictionary in Stops.stops():
		_keep.append(Rect2(xz(stop.point),Vector2.ZERO).grow(4.65))
	for lane: Dictionary in plan.lanes:
		var box := Rect2(xz(lane.a),Vector2.ZERO).expand(xz(lane.b))
		_keep.append(box.grow(maxf(1.43,lane.width*.71)+.29))

func focus(plot: Rect2) -> void:
	var envelope := plot.grow(18.)
	_near.clear()
	for keep: Rect2 in _keep:
		if keep.intersects(envelope):
			_near.append(keep)

func open(box: Rect2) -> bool:
	for keep: Rect2 in _near:
		if keep.intersects(box):
			return false
	return true

static func xz(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)

func ground(p: Vector2) -> float:
	return coast.shore_height(p,Site.RADIUS,Site.ANGLE,"ridge")

# Smoothstep gives a horizontal tangent at each crest and at the quarter
# ellipse. An opening gradually trades planting width for paving, without
# changing the footprint of the water course or splitting the walking mesh.
static func side(lot: Rect2, outward: Vector2, keys: Array) -> Array[Section]:
	var rows: Array[Section] = []
	var along_x := outward.y != 0.
	var line := lot.get_center() + outward * lot.size * .5
	for i in range(1,keys.size()):
		var a: Array = keys[i-1]
		var b: Array = keys[i]
		var gate_a: int = a[2] if a.size()>2 else 0
		var gate_b: int = b[2] if b.size()>2 else 0
		# At two intervals smoothstep samples only 0, .5 and 1, leaving
		# a straight chord. Give short flares two interior stations.
		var n := maxi(3 if absf(b[1]-a[1])>1.5 else 2,ceili(absf(b[0]-a[0])/PITCH))
		for j in range(0 if i==1 else 1,n+1):
			var t := float(j)/n
			var mix := smoothstep(0.,1.,t)
			var p := line
			p[0 if along_x else 1] = lerpf(a[0],b[0],t)
			var width := lerpf(a[1],b[1],mix)
			var gate := lerpf(1. if gate_a else 0.,1. if gate_b else 0.,mix)
			var link := lerpf(1. if gate_a==2 else 0.,1. if gate_b==2 else 0.,mix)
			rows.append(Section.new(p,outward,width,gate,link))
	return rows

# A common vertex at the property corner, but different radii on its two
# sides. The narrow return along the cargo wall is a true quarter ellipse.
static func corner(a: Section, b: Section) -> Array[Section]:
	var rows: Array[Section] = [a]
	for j in range(1,TURN):
		var t := float(j)/TURN
		var ray := a.normal * (a.width*cos(t*PI*.5)) + b.normal * (b.width*sin(t*PI*.5))
		rows.append(Section.new(a.p,ray.normalized(),ray.length(),lerpf(a.opening,b.opening,t),0.))
	rows.append(b)
	return rows

func cut(row: Section, level: float) -> void:
	var run := row.width
	var gate := row.opening
	var strength := smoothstep(1.3,4.,run)
	var reach := row.normal*run
	var end := row.p+reach
	var t := lerpf(.46,.67,gate)
	var half := minf(.109,.236/run)
	var invert := row.p + reach*t
	var bank := row.p + reach*lerpf(t+half,1.,.50)
	var field := ground(end)
	var gravel := ground(bank)
	var channel := ground(invert)
	if not is_finite(field) or not is_finite(gravel) or not is_finite(channel):
		return
	# Submerge the last few centimetres in the real grass. At a cross
	# street the same profile instead rises to the neighbouring floor.
	var foot := lerpf(field-.044,level,row.link)
	var grade := lerpf(level,foot,t)
	var y := lerpf(grade,lerpf(channel+.115,level,row.link),strength)
	var crown := lerpf(y,foot,.5)
	crown = lerpf(crown,gravel+.174+.097*(1.-gate),strength*(1.-gate))
	var pitch := (foot-level)/run
	var half_drop := half*run*clampf(pitch,-.18,.18)
	# Six bands: flags, glaze, gutter, coping, planted shoulder and toe.
	row.points.append(Vector3(row.p.x,level,row.p.y))
	for delta: float in [-1.,-.55,.53,1.]:
		var xz_at := invert + reach*(half*delta)
		row.points.append(Vector3(xz_at.x,y+delta*half_drop,xz_at.y))
	row.points.append(Vector3(bank.x,crown,bank.y))
	row.points.append(Vector3(end.x,foot,end.y))
