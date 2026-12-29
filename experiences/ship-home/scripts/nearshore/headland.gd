# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Threshold in island metres. The town keeps its original sampling pitch.
## Only the outer slopes spread towards the larger, unaltered shoreline.
const Site = preload("site.gd")
const District = Site.District
const RINGS := 64
const INNER := 40
const OLD_RADIUS := 130.
const PITCH := OLD_RADIUS / RINGS
const SPREAD := (Site.RADIUS - OLD_RADIUS) / ((RINGS - INNER) * (RINGS - INNER))

static func fraction(row: int) -> float:
	var outer := maxi(0, row - INNER)
	return (row * PITCH + SPREAD * outer * outer) / Site.RADIUS

# Invert the quadratic only to find the two bounding rings. Interpolation
# inside the cell must still be linear in actual metres on the triangle.
static func cell(f: float) -> int:
	var d := f * Site.RADIUS
	var outer := d - INNER * PITCH
	if outer <= 0.:
		return floori(d / PITCH)
	return INNER + floori(2. * outer / (PITCH + sqrt(PITCH * PITCH + 4. * SPREAD * outer)))

# A resistant bed or a washout. Both the displacement and its derivative
# vanish at the rim. The axes below follow the local strike of each ridge.
static func _lens(across: float, along: float) -> float:
	var falloff := maxf(0., 1. - across * across - along * along)
	return falloff * falloff

# The long northern divide bends around the residential terraces. Two
# unequal shoulders, a low pass and a spur dropping towards the college.
static func _divide(x: float, z: float) -> float:
	var run := z + 180. + .12 * x - .0027 * x * x + 7. * sin(.041 * x + .018 * z)
	var back := 24. * _lens((x - 13.) / 167., run / 78.)
	back += 25. * _lens((x - 56. - .43 * run) / 56., (run + 11.) / 58.)
	back += 29. * _lens((x + 40. + .32 * run) / 53., (run - 11.) / 53.)
	back -= 17. * _lens((x - 2. + .46 * run) / 30., (run + 6.) / 53.)
	back += 12. * _lens((x - 103. + .25 * run) / 34., (run - 33.) / 59.)
	return back

# A fault line carries an offset shoulder, then channels cut into its
# hanging slope. Frequencies stay well below the outer spoke spacing. No
# quantised terraces, and no extra centimetres under pavement.
static func _seams(p: Vector2, h: float, f: float) -> float:
	var lift := smoothstep(3.6,17.,h)*(1.-smoothstep(.82,.955,f))
	if lift<=.0001:
		return h
	var wind := Vector2(.872,.49)
	var along := p.dot(wind)
	var across := p.dot(wind.orthogonal())
	var bend := along+6.6*sin(across*.061+along*.019)+3.7*cos(across*.089)
	var rib := sin(.062*bend-.018*across)
	var tooth := cos(.084*across+.039*bend+.58*rib*rib)
	var gorge := 1.-smoothstep(.05,.88,absf(rib-.195*tooth))
	var fall := 1.1+.86*smoothstep(-.68,.71,tooth)
	var fin := smoothstep(.36,.93,rib)*smoothstep(-.7,.19,tooth)
	return h+lift*(1.65*rib+2.12*tooth+2.8*fin-2.74*fall*gorge)

# Keep the old erosion, faults and west inlet. Let the original folds
# reappear between the projecting noses rather than building a ring wall.
static func _upland(p: Vector2, eroded: float, f: float) -> float:
	var x := p.x
	var z := p.y
	var rise := 0.
	if z < -60.:
		rise = _divide(x, z) * smoothstep(60., 103., -z)
	if x > 130.:
		rise += 16. * _lens((x - 204. + .27 * z) / 58., (z - 26.) / 77.)
		rise -= 9. * _lens((x - 191. - .61 * z) / 32., (z + 3.) / 47.)
	elif x < -134.:
		var head := _lens((x + 221. + .36 * (z - 94.)) / 64., (z - 94.) / 62.)
		rise += 15. * head * smoothstep(0., 9., eroded)
	if z > 113.:
		rise += 11. * _lens((x - 102. - .45 * (z - 163.)) / 58., (z - 163.) / 47.)
	return _seams(p,eroded+rise*(1.-smoothstep(.73,.96,f)),f)

# The margin is measured from the actual deeds. Twenty metres also
# protects the corners of a 14 m square expansion. Site grades last.
static func _setback(p: Vector2) -> float:
	var nearest := INF
	for id: String in District.LOTS:
		var lot: Rect2 = District.LOTS[id][0]
		var d2 := p.distance_squared_to(p.clamp(lot.position, lot.end))
		if d2 <= 400.:
			return 0.
		nearest = minf(nearest, d2)
	return sqrt(nearest)

# Protect every approach and cadastral elevation. The softer ground
# above them can weather towards its neighbours without moving the seam,
# submerging a strand or raising the river bed.
static func weathering(point: Vector3, row: int) -> float:
	if row <= INNER or row >= RINGS or point.y <= 1.:
		return 0.
	var f := fraction(row)
	var shore := 1.-smoothstep(.85,.96,f)
	var weight := shore * smoothstep(1.,10.,point.y) * smoothstep(.315,.51,f)
	if weight <= .001:
		return 0.
	var gap := _setback(Vector2(point.x,point.z))
	return weight * smoothstep(22.,49.,gap)

# Extend the swale to the southern lagoon. The narrow inner reach clears
# the promenade and the foundry. The banks open at different distances.
static func _haven(p: Vector2, land: float, sea: float) -> float:
	if p.y <= 50.:
		return land
	var corridor := 1. - smoothstep(25., 45., absf(p.x + 30.))
	var bed := lerpf(land, minf(land, 0.), corridor * smoothstep(50., 65., p.y))
	if p.y <= 70.:
		return bed
	var west := 29. * smoothstep(100., 159., p.y)
	var east := 43. * smoothstep(122., 180., p.y)
	var inlet := smoothstep(-45. - west, -39. - .62 * west, p.x)
	inlet *= 1. - smoothstep(-30. + .53 * east, -24. + east, p.x)
	return lerpf(bed, minf(bed, sea - 2.1), inlet * smoothstep(70., 90., p.y))

# Called once per ground sample, before Site.terrace and District.pad_height.
# The berth, narrow paths and finished floors retain their own datums.
static func sculpt(p: Vector2, eroded: float, f: float, sea: float) -> float:
	if f >= .96:
		return _haven(p, eroded, sea)
	var west := 6. * (1. - smoothstep(-15., 2., p.y))
	var east := 6. - 3. * smoothstep(6., 19., p.y) - 3. * smoothstep(33., 50., p.y)
	var floor_y := lerpf(west, east, smoothstep(-60., -39., p.x)) - District.DATUM
	var gap := _setback(p)
	var land := floor_y
	if gap > 0.:
		var run := 72. + 11. * sin(.038 * p.x + .027 * p.y) + 6. * cos(.065 * p.y - .018 * p.x)
		land = lerpf(floor_y, _upland(p, eroded, f), smoothstep(20., run, gap))
	# The thin strip east of the college still falls to its original beach.
	land = lerpf(land, eroded, smoothstep(.90, .96, f))
	return _haven(p, land, sea)

# Final water grading comes AFTER the street survey. The two pens meet just
# past the slipway. A boarded finger at the passenger stop reaches the water,
# but the boarding plate, the low square and the keel pad stay on dry ground.
static func soundings(p: Vector2, level: float, f: float, sea: float) -> float:
	if p.y > 49. and p.y < 211. and p.x > -88. and p.x < 23.:
		var z := p.y
		var x := p.x
		var flare := smoothstep(68.,153.,z)
		var river := x+28.-4.4*sin(z*.047+.27)
		var ship := smoothstep(55.,65.,z)*(1.-smoothstep(8.+flare*21.,17.+flare*29.,absf(river)))
		var elbow := smoothstep(60.,87.,z)
		var side := 1.-smoothstep(3.+elbow*4.,8.+elbow*6.,absf(x+12.+elbow*18.))
		side *= smoothstep(50.5,57.8,z)*(1.-smoothstep(102.,151.,z))
		var pool := maxf(side,ship)*(1.-smoothstep(137.,197.,z))
		# Keep the heavy apron landward of its retaining wall. The east
		# side is a public esplanade with the passenger pier to its west.
		pool *= smoothstep(-41.-34.*smoothstep(104.,156.,z),-36.,x)
		pool *= 1.-smoothstep(-12.-6.*elbow,-9.7-4.8*elbow+18.*smoothstep(131.,181.,z),x)
		level = lerpf(level,minf(level,sea-2.22-.38*sin(x*.19+z*.051)),pool)
	if f < .77:
		return level
	# The strand recedes on the shady side of each headland. End the
	# beach *on* the water line. Foreshore triangles continue below it.
	var lee := .51+.21*sin(.037*p.x+.042*p.y)+.28*cos(.028*p.y-.017*p.x)
	var toe := smoothstep(.83+.103*lee,.997,f)
	var shingle := sea-.14+(.54+.83*lee)*(1.-smoothstep(.87,1.,f))
	var shore := lerpf(level, minf(shingle,level), toe)
	return lerpf(shore,minf(sea-.14,shore),smoothstep(.978,1.,f))

# Offshore stacks are worn down on the sheltered shelf. The shelf lattice
# cannot carry jagged, 60-metre offshore peaks without looking like pyramids.
static func reef(p: Vector2, bed: float, sea: float) -> float:
	if bed < sea-8.:
		return bed
	var bars := .72*sin(.18*p.x+.07*p.y)+.38*cos(.11*p.y-.09*p.x)
	return lerpf(bed, sea-2.4+bars, smoothstep(sea-8.,sea-.8,bed))

# Replace the height bands with sun-warmed rock and cooler recessed beds.
# Alpha is the weight of the old bedding in island_terrain. Keep it
# constant across the land, otherwise changing the tilt of the side UV
# over a short bank stretches joints at the foot of a cliff.
static func pigment(point: Vector3, normal: Vector3, base: Color) -> Color:
	var upland := smoothstep(.1, 4., point.y)
	if upland <= 0.:
		return Color(base, 0.)
	var exposure := .5 + .35 * normal.x - .24 * normal.z
	var stone := Color(.155, .139, .164).lerp(Color(.59, .425, .254), exposure)
	var grass := Color(.145, .31, .087).lerp(Color(.385, .474, .167), exposure)
	var bare := 1. - smoothstep(.59, .92, normal.y)
	return Color(base.lerp(grass.lerp(stone, bare), upland), 0.)
