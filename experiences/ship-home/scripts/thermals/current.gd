# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A windward climb with a long glide down the shoulder. The horizontal
## stations are metres of arc, shared by all ages and sizes in one family.
const Ridge := preload("ridge.gd")
const UP := Vector3.UP
const XZ := Vector2.ONE
const REACH := 7.5
const GRADE := .52
var track := PackedVector3Array()
var lift := PackedFloat32Array()
var curvature := PackedFloat32Array()
var length: float
var spacing: float
var high: bool
var species: String
var _age := .0
var phase: float
var distance: float
var speed: float
var cruise: float
var size: float
var count: int
var gap: float

func _init(chart: Ridge, rng: RandomNumberGenerator, id: String, size_m: float,
		pace: float, members: int, upper: bool) -> void:
	species = id
	high = upper
	phase = rng.randf()*TAU
	size = size_m * (1.17 if high else 1.)
	count = members
	cruise = pace*rng.randf_range(.94,1.06) * (1.22 if high else 1.)
	speed = cruise
	gap = 3.2+size*1.85
	var knots := _crest(chart,rng) if high else _pass(chart,rng)
	var plan := Curve2D.new()
	plan.bake_interval = 1.
	for j in knots.size()+1:
		var k := j%knots.size()
		var enter := knots[k]-knots[k-1]
		var leave := knots[(k+1)%knots.size()]-knots[k]
		var tangent := (enter.normalized()+leave.normalized()).normalized()
		tangent *= .36*minf(enter.length(),leave.length())
		plan.add_point(knots[k],-tangent,tangent)
	length = plan.get_baked_length()
	var n := clampi(ceili(length/2.45),48,288)
	spacing = length/n
	# A short train of siblings crosses the inland view during touchdown.
	# The high group is already cruising the actual ridge in the distance.
	distance = rng.randf()*length if high else -cruise*rng.randf_range(2.9,4.7)
	_profile(chart,plan,n)

# Sweep across the inland sightline, then return on the open side of
# the approach. Expand into a wide arc only where the real shelf permits.
func _pass(chart: Ridge, rng: RandomNumberGenerator) -> PackedVector2Array:
	var bow := rng.randf_range(.0,2.)
	var sway := rng.randf_range(-1.,1.)
	var close := PackedVector2Array([Vector2(-2.,-11.9),Vector2(6.,-8.6),Vector2(8.4,.1),
			Vector2(4.,9.8),Vector2(-6.,11.6),Vector2(-11.8,5.6),Vector2(-11.1,-6.6)])
	var open := PackedVector2Array([Vector2(-3.,-20.-bow),Vector2(6.6,-13.),Vector2(8.,6.),
			Vector2(-2.,29.),Vector2(-21.,30.),Vector2(-35.,11.),Vector2(-28.,-15.)])
	var knots := close.duplicate()
	var best := INF
	for f: float in [1.,.65,.35,.14,.0,-.23]:
		var line := close.duplicate()
		var cost := .0
		for j in line.size():
			var wind := chart.axis*(1.-cos(j*.9))*f*1.37
			line[j] = close[j].lerp(open[j],f)-wind+Vector2(sway*.33,sway*.46)
			if f<.0: line[j] = close[j]*(1.+f)
		for j in line.size():
			var p := line[j]
			var mid := p.lerp(line[j-1],.5)
			var h := maxf(chart.local_top(p,7.3),chart.local_top(mid,7.3))
			cost = maxf(cost,h-.4*p.distance_to(line[0]))
		# Keep a view from the deck. A slightly broader turn is worth a
		# short climb but never a whole additional terrace at the crossing.
		cost += maxf(.0,chart.local_top(line[0],7.3)-8.)*2.
		cost -= f*4.
		if cost < best:
			best = cost
			knots = line
	if chart.axis.x > .0:
		knots.append(knots[0])
		knots.reverse()
		knots.resize(knots.size()-1)
	return knots

func _crest(chart: Ridge, rng: RandomNumberGenerator) -> PackedVector2Array:
	var peak := Vector2(chart.peak.x,chart.peak.z)
	peak = chart.centre+(peak-chart.centre).limit_length(.76*chart.radius)
	var side := chart.axis.orthogonal()*minf(108.,chart.radius*rng.randf_range(.29,.43))
	if rng.randf()<.5: side = -side
	var wind := chart.axis*side.length()
	var shoulder := peak+(chart.centre-peak).limit_length(.12*side.length())-wind*.17
	return PackedVector2Array([peak+wind*.17,peak+side*.71+wind*.32,
			shoulder+side,shoulder+side*.61-wind*.62,shoulder-side*.38-wind*.9,
			shoulder-side*1.08-wind*.18,peak-side*.78+wind*.42])

func _profile(chart: Ridge, plan: Curve2D, n: int) -> void:
	var heights := PackedFloat32Array()
	if high: chart.include_horizon()
	var span := XZ*((REACH if high else 5.65)+spacing*.75)
	for i in n:
		var p := plan.sample_baked(i*spacing,true)
		# Height under both lanes, drift, wings, and the interval between
		# consecutive samples. A rising upwind face carries the group higher.
		var ground := chart.above(p,span) if high else chart.local_top(p,span.x)
		var face: float
		if high:
			face = chart.above(p+chart.axis*8.,XZ*4.)-chart.above(p-chart.axis*8.,XZ*4.)
		else:
			face = chart.local_top(p+chart.axis*6.,3.)-chart.local_top(p-chart.axis*6.,3.)
		var rise := smoothstep(.15,10.,face)
		var swell := .5+.5*cos(TAU*i/n*2.+phase)
		var margin := 11. + 3.*swell if high else 5.35 + 1.14*swell
		var h := maxf(ground+margin,16. if high else 11.45) + rise*(5. if high else 1.24)
		if not high:
			# High enough for a parked hull even on the inside of a turn.
			h = maxf(h,18.5-7.*smoothstep(6.,14.,p.length()))
		if high and absf(p.x)<20. and p.y>-20. and p.y<35.:
			h = maxf(h,43.)
		heights.append(h)
		track.append(Vector3(p.x,.0,p.y))
		lift.append(rise)
	# Two passes in each direction carry the climb past the closed seam.
	# A small amount of headroom pays for rounding the top of a sharp ridge.
	for signum: int in [-1,1]:
		for j in 2*n:
			var i := posmod(j*signum,n)
			var k := posmod(i-signum,n)
			heights[i] = maxf(heights[i],heights[k]-GRADE*spacing)
	# Estimate bank over a few metres on either side of each station.
	# Smoothing the curvature here lets the group roll into a turn, with
	# no instantaneous changes in roll rate at a Bezier knot.
	for i in n:
		var a := track[i]-track[i-1]
		var b := track[(i+1)%n]-track[i]
		curvature.append(Vector2(a.x,a.z).angle_to(Vector2(b.x,b.z))/spacing)
	for step in 4:
		var src := heights.duplicate()
		var windward := lift.duplicate()
		var arc := curvature.duplicate()
		for i in n:
			curvature[i] = .25*(arc[i-1]+arc[(i+1)%n])+.5*arc[i]
			lift[i] = .25*(windward[i-1]+windward[(i+1)%n])+.5*windward[i]
			heights[i] = .25*(src[i-1]+src[(i+1)%n])+.5*src[i]
	for i in n:
		track[i].y = heights[i]+.51*spacing
		if not high:
			chart.reserve(track[i],span.x,8.)

func point(s: float) -> Vector3:
	var u := fposmod(s,length)/spacing
	var k := floori(u)%track.size()
	return track[k].cubic_interpolate(track[(k+1)%track.size()],track[k-1],
			track[(k+2)%track.size()],u-floorf(u))

func advance(dt: float, wind: Vector2, rain: float) -> void:
	var head := point(distance+3.)-point(distance-3.)
	var following := wind.dot(Vector2(head.x,head.z).normalized())
	_age += dt
	var beat := _age+phase
	var pace := cruise*(1.+.17*following-.12*rain-.11*head.normalized().y)
	# Darners check their advance between darts, while the reef shoal
	# travels in surges. The bell pulses through a much slower current.
	var response := 1.6
	match species:
		"reed":
			pace *= .58+.76*smoothstep(-.66,.26,sin(beat*1.78))
			response = 3.4
		"prism": pace *= .98+.22*sin(1.28*beat)
		"fen": pace *= .89+.17*sin(beat*2.59)
		"ember": pace *= 1.-.34*head.normalized().y
	speed = lerpf(speed,pace,1.-exp(-dt*response))
	distance = fposmod(distance+speed*dt,length)

# A follower crosses the same lift a few beats later. Slightly different
# lateral lines, tail lag and stride keep the group together in a steep bank.
func pose(i: int, t: float, wind: Vector2, rain: float, ship: Vector3) -> Transform3D:
	var wave := t*.77+phase
	var sway := wave+2.27*i
	var rank := float(i)
	var s := distance-rank*gap+.43*sin(sway*.58)
	var ahead := point(s+2.)
	var astern := point(s-2.)
	var p := point(s)
	var front := (ahead-astern).normalized()
	var frame := Basis.looking_at(front,UP)
	var u := fposmod(s,length)/spacing
	var k := floori(u)%track.size()
	var bend := cubic_interpolate(curvature[k],curvature[(k+1)%track.size()],curvature[k-1],
			curvature[(k+2)%track.size()],u-floorf(u))
	var bank := clampf(atan(speed*speed*bend/9.81),-.96,.96)
	var downwind := Vector3(wind.x,0.,wind.y)
	var flow := downwind.dot(frame.x)
	var onshore := -downwind.dot(front)
	var rise := lerpf(lift[k],lift[(k+1)%track.size()],u-floorf(u))
	var side := (1.1+.21*rank)*(1. if i%2 else -1.) if i else .0
	side *= 1.-.28*rain
	side += .46*sin(sway*.68)+.38*flow
	p += frame.x*side
	p.y += .68+.4*sin(.63*sway)+.28*cos(t*.39+rank)+.38*(i%3)
	p.y += (.8+1.35*maxf(.0,onshore))*rise+.3*cos(wave)
	# Different gaits also read in silhouette from down on the beach.
	match species:
		"autumn":
			p.y += .39*sin(3.42*sway)
			bank += .14*sin(2.17*sway)
		"prism":
			var swell := 1.28*(t+phase-.21*rank)
			p.y += .98*(1.-cos(swell))
			frame *= Basis(Vector3.RIGHT,.106*sin(swell))
		"fen":
			p.y += .52*sin(2.43*sway)
			bank *= .36
		"reed": bank *= .63
		"steppe": p.y += 1.22+.71*sin(.54*sway)
		"ember": bank *= 1.12
	# A second landing site can appear anywhere. Curve over a parked
	# hull smoothly. The eye guard in Flock handles the moving descent.
	var r2 := Vector2(p.x-ship.x,p.z-ship.z).length_squared()
	p.y += clampf(ship.y+13.2-p.y,0.,5.)*(1.-smoothstep(64.,196.,r2))
	frame *= Basis(UP,.1*flow+.026*cos(sway))
	frame *= Basis(Vector3.FORWARD,bank+.034*sin(sway)+.08*flow)
	var scale := size*(1. if i == 0 else .805+.102*sin(2.6*rank+phase))
	return Transform3D(frame.scaled(Vector3.ONE*scale),p)
