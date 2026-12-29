# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One bounded school of moving bodies. All trajectories are in the local
## section through the two banks, +X right, +Z towards the player. No timers,
## particles with their own clock, per-subject nodes or rigid body simulation.
enum { ORCHARD, AUTUMN, FEN, REED, PRISM, STEPPE, EMBER }
const Site := preload("site.gd")
const KINDS := ["orchard", "autumn", "fen", "reed", "prism", "steppe", "ember"]
const COUNT := [18, 16, 16, 26, 8, 29, 38]
const HALO := ["ffbe36", "ff943d", "68ffe7", "66eaff", "b299ff", "ffd579", "ff6323"]
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const G := 9.81
const DURATION := 7.2
var bodies: MultiMesh
var glints: MultiMesh
var tips := PackedVector3Array()
var kind: int
var count: int
var visible_count := 0
var inlet := 0
var seed: float
var _bed := PackedFloat32Array()
var _peak := -INF
var _scatter := PackedFloat32Array()
var _drift := Vector3.ZERO
var _night := .0
var _rain := .0
var _dawn := .0
var _time := .0
var _beat := .0
var _rush := .0

func _init(family: int, phase: float) -> void:
	kind = family
	count = COUNT[kind]
	seed = phase
	for i in count:
		_scatter.append(fposmod(phase+i*.61803399,1.))

# Just two families skim the ground. A ridge can climb between two
# perfectly level roots. Measure this strip once, then follow the rising
# air with four reads, without a terrain query or ray cast in the tick.
const HALF_WIDTH := 4
const HALF_DEPTH := 3
const STRIDE := 2*HALF_WIDTH+1
const DEPTH := 2*HALF_DEPTH+1
const CELL := .9

func map_floor(site: Site, section: Transform3D) -> void:
	if kind not in [AUTUMN,STEPPE]: return
	_bed.clear()
	_peak = -INF
	for z in DEPTH:
		for x in STRIDE:
			var p := section * Vector3((x-HALF_WIDTH)*CELL,0.,(z-HALF_DEPTH)*CELL)
			var level := site.height(Vector2(p.x,p.z))-Site.Coast.GAP-p.y
			# Leave space for the rotating wing and unsampled ridges.
			var cushion := maxf(.0,level)+.46
			_bed.append(cushion)
			_peak = maxf(_peak,cushion)

func _skim(p: Vector3) -> float:
	if p.y >= _peak+.18: return p.y
	var x := clampf(p.x/CELL+HALF_WIDTH,.0,STRIDE-1.)
	var z := clampf(p.z/CELL+HALF_DEPTH,.0,DEPTH-1.)
	var col := mini(floori(x),STRIDE-2)
	var row := mini(floori(z),DEPTH-2)
	var i := col+STRIDE*row
	var a := lerpf(_bed[i],_bed[i+1],x-col)
	var b := lerpf(_bed[i+STRIDE],_bed[i+STRIDE+1],x-col)
	var h := lerpf(a,b,z-row)
	# A quadratic blend joins the eddy to free flight with equal velocity.
	if p.y >= h+.18: return p.y
	var rise := maxf(.0,p.y-h+.18)
	return h+rise*rise/.72

func _place(i: int, p: Vector3, turn: Basis, size: float, light: float) -> void:
	var scale := maxf(.01,size)
	var frame := Transform3D(turn.scaled(Vector3.ONE*scale),p)
	var shade := Color(_scatter[i],clampf(light,0.,1.),0.,1.)
	bodies.set_instance_transform(i,frame)
	bodies.set_instance_custom_data(i,shade)
	glints.set_instance_transform(i,frame)
	glints.set_instance_custom_data(i,shade)

func phase_time(time: float) -> float:
	return time + seed*31.

func pose(time: float, beat: float, rush: float, wind: Vector2, day: float,
		rain: float, dawn: float) -> void:
	_time = phase_time(time)
	_beat = beat
	_rush = rush
	_drift = Vector3(wind.x,0.,wind.y)
	_night = 1.-day
	_rain = rain
	_dawn = dawn
	# The full pressure release is brief. Outside it submit only the
	# persistent mouth droplets / cinders, with no invisible spare draws.
	var requested := count
	if rush == .0:
		if kind==REED: requested = 6
		if kind==EMBER: requested = 8
	if requested != visible_count:
		visible_count = requested
		if bodies:
			bodies.visible_instance_count = visible_count
			glints.visible_instance_count = visible_count
	match kind:
		ORCHARD: _crossing()
		AUTUMN: _samaras()
		FEN: _spores()
		REED: _shower()
		PRISM: _opals()
		STEPPE: _choir()
		EMBER: _glass()

func _crossing() -> void:
	# At dawn, more of the pollinators already travel between flowers.
	# At other hours they forage among the nearer racemes until lift.
	var morning := (.19 + .81*_dawn)*(1.-.55*_rain)
	var first := 0 if seed<.5 else 1
	var span := tips[1-first]-tips[first]
	for i in count:
		var f := (i+.5)/count
		var j := _scatter[i]
		var t := _time*(1.2+.29*j)+i*2.4
		var route := .5-.5*cos(t*.61)
		var rest := (.2+.6*(i%2))+.16*sin(t*.81)
		var idle := lerpf(rest,route,smoothstep(j-.16,j+.12,morning))
		var travel := smoothstep(.39+2.91*f,3.5+2.79*f,_beat)
		var u := lerpf(idle,travel,_rush)
		var arc := 4.*u*(1.-u)
		var p := tips[first]+span*u
		p += Vector3(.176*cos(t*1.8),.29*sin(t*2.)+.24*j,.48*sin(t)+.36*(j-.5))
		p += Y*(arc*(.53+.27*sin(TAU*u+j*1.9))-.41*_rain) + _drift*(.28*arc)
		var face := signf(span.x) * lerpf(sin(t*.61),1.,_rush)
		var heading := Vector3(face+.32*sin(t),.39*cos(t*2.),.49*cos(t)+.17)
		var turn := Basis.looking_at(heading.normalized(),Y)*Basis(Z,.31*sin(t))
		_place(i,p,turn,.49+.34*j,.62+.29*morning+.19*_rush)

func _samaras() -> void:
	# Autorotation slows the fall. A gust peels pairs off the fans and
	# winds them round the same moving core before letting go.
	for i in count:
		var f := (i+.5)/count
		var j := _scatter[i]
		var speed := .23+.08*j
		var t := _time*speed+j*9.
		# Unwrap the current fall at take-off and the next one at
		# touchdown. Only change cycles while fully inside the vortex.
		var dt := _beat if _beat < 4.8 else _beat-DURATION
		var u := clampf(fposmod(t-dt*speed,1.)+dt*speed,.0,1.)
		var p := tips[i%2]
		p.y = lerpf(p.y+.25,.14,u)
		p += _drift*(.68*u)+Vector3(.32*sin(t*7.),.08*sin(t*9.),.39*cos(t*7.))
		var spin := _beat*3.55+f*TAU*1.84+seed*TAU
		var up := smoothstep(.63+f*1.61,2.8+f*1.53,_beat)
		var down := smoothstep(3.67+f,5.61+f,_beat)
		var r := 1.21+.54*j+.18*sin(spin*.78)
		var column := Vector3(cos(spin)*r,.43+2.94*f+.22*sin(spin),sin(spin)*r*.62)
		column += _drift*(.3+.66*down)
		column.y *= 1.-.81*down
		var draw := up*(1.-smoothstep(5.4,7.1,_beat))
		p = p.lerp(column,draw)
		p.y = _skim(p)
		var tilt := Basis(Y,t*44.) * Basis(Z,.41+.3*lerpf(sin(t*7.),sin(spin),draw))
		var life := smoothstep(0.,.09,u)*(1.-smoothstep(.83,1.,u))
		_place(i,p,tilt,(.42+.48*j)*lerpf(life,1.,draw),.42+.52*draw)

func _spores() -> void:
	# Sail-like spores inflate above the newly opened flowers. Back rows
	# start later, so the high lanterns are followed by much smaller ones.
	for i in count:
		var f := (i+.5)/count
		var j := _scatter[i]
		var home := i%2
		var side := 1.-2.*home
		# Let an old spore drift out before reusing its slot at the
		# flower. Never interpolate through the wrap of an idle cycle.
		var launch := .46+f*2.87
		var stop := launch+3.31
		var sailing := _beat>=launch and _beat<stop
		var u := (_beat-launch)/3.31 if sailing else fposmod(_time*.185+j*5.,1.)
		var a := _time*1.85+TAU*j
		var p := tips[home]+Y*(.39+u*(1.37+.47*j))
		p += X*side*(.26+(2.53 if sailing else .7)*u)+_drift*u*.61
		p += Vector3(.35*sin(a+u),.14*sin(2.*a),.59*cos(a))
		var life := smoothstep(.0,.17,u)*(1.-smoothstep(.71,1.,u))
		if _beat < launch:
			life *= 1.-smoothstep(maxf(.0,launch-.86),launch,_beat)
		elif _beat >= stop:
			life *= smoothstep(stop,minf(DURATION,stop+.91),_beat)
		var strength := maxf(.32+.46*_night+.2*_rain,_rush)
		_place(i,p,Basis(Z,.21*sin(a)),life*strength*(.54+.62*j),.63+.37*_night)

func _shower() -> void:
	# The first six drops always spring back into their own cups. When
	# the stalks bow, the two throats take turns trading longer jets.
	# Do not multiply world time by a changing rain-dependent frequency.
	for i in visible_count:
		var j := _scatter[i]
		var home := i%2
		var short := i<6
		var duration := .62+.18*j if short else 1.08+.24*j
		var delay := .79+.73*home+.073*floorf((i-6)/2.)
		var t := fposmod(_time+j*1.72,duration) if short else fposmod(_beat-delay,1.62)
		if not short and (_beat<delay or _beat>delay+3.24+duration):
			t = .0
		var u := clampf(t/duration,.0,1.)
		var flow := .5+.5*sin(5.7*_time + PI*home)
		var recoil := Vector3((1.-2.*home)*.14,-.108,.0)*flow*_rush
		var a := tips[home]+recoil
		var b := tips[1-home] if not short else tips[home]+Vector3(.15*sin(i),.0,.19*cos(i))
		var arch := Y*(.5*G*duration*duration)
		arch += (_drift*.53+Z*(j-.5)*1.94)
		var p := a.lerp(b,u)+arch*u*(1.-u)-Y*.06
		var v := (b-a+arch*(1.-2.*u)).normalized()
		var scale := (.45+.49*j)*(.76+.34*_rain)*smoothstep(.0,.072,u)*(1.-smoothstep(.91,1.,u))
		_place(i,p,Basis(Quaternion(Y,v)),scale,.61+.36*flow)

func _opals() -> void:
	# Two orbital planes intersect along the sight line. They briefly
	# precess into one bright crown when the counter-orbits align.
	# Brake before the two planes merge, then release them in opposite
	# directions. A constant angular velocity would collide at the crest.
	var delta := _beat-3.4
	var alignment := 1.-smoothstep(.18,.89,absf(delta))
	var torque := signf(delta)*maxf(.0,absf(delta)-.43)
	torque *= smoothstep(.0,.54,absf(torque))
	# Expand a rotating ring around each mouth. Interpolating the
	# Cartesian end points could collapse all four stones onto one
	# another. Separate the planes before the widening ellipses cross.
	var spread := 1.-alignment
	var depth := smoothstep(.0,.58,_rush)
	var width := lerpf(.32,1.18+.61*spread,_rush)
	var height := lerpf(.31,.8+.31*alignment,_rush)
	var sway := .94*sin(_time*1.1)
	for i in count:
		var j := _scatter[i]
		var home := i%2
		var side := 1.-2.*home
		var angle := TAU*i/count
		var orbit := angle + lerpf(side*sway,side*torque*1.72+delta*.31,_rush)
		var p := tips[home].lerp(Y*1.97,_rush)
		p.x += cos(orbit)*width
		p.y += sin(orbit)*height + .086*sin(_time+j*TAU)*_rush
		p.z = lerpf(tips[home].z+.19*sin(orbit*.5),side*(.76+.22*cos(orbit))*spread,depth)
		var turn := Basis(Z,-orbit)*Basis(Y,_time*side*2.87)
		var scale := .51+.21*j+.37*_rush
		_place(i,p,turn,scale,.39+.47*alignment+.14*(1.-_night))

func _choir() -> void:
	# Gusts pass the high throat first, then the middle and low ones.
	# Stronger crosswinds widen and steer the three streams of husks.
	# Use the prevailing wind to choose the throat. A passing gust
	# across the axis must not teleport every husk to the other bank.
	var first := inlet
	var speed := _drift.length()
	for i in count:
		var j := _scatter[i]
		var band := i%3
		var a := _time*(.71+.25*j)+j*4.
		var u := fposmod(a,1.)
		var travel := smoothstep(.64+.5*band,2.3+.47*band,_beat)
		var note := travel*(1.-smoothstep(4.51+.32*band,5.89+.32*band,_beat))
		var gust := maxf(note,.28+.34*speed)
		var wave := TAU*u*(band+1.) + .84*band
		var p := tips[first].lerp(tips[1-first],u)
		var high := .94-.9*band
		p.y += (.18+.61*gust)*sin(wave)*sin(PI*u) + high*note*sin(PI*u)
		p.z += .46*cos(wave)+.12*sin(a*7.)
		p += _drift*(.54*sin(u*PI))
		p.y = _skim(p)
		var heading := (tips[1-first]-tips[first]).normalized()
		heading.y += .61*cos(wave)
		var turn := Basis.looking_at(heading,Y)*Basis(Z,a*14.)
		var life := smoothstep(.0,.11,u)*(1.-smoothstep(.84,1.,u))
		_place(i,p,turn,life*(.42+.44*j)*gust,.49+note*.51)

func _glass() -> void:
	# The initial vent spits are independent of the observation. Three
	# pressure releases send much heavier ejecta inland, cooling in flight.
	for i in visible_count:
		var j := _scatter[i]
		var home := i%2
		var pilot := i<8
		var delay := 1.09 + floorf((i-8)/10.)*1.79 + j*.32
		var speed := (2.73+1.05*j) if pilot else (5.27+1.6*j)
		var at := tips[home]
		var fall := (speed+sqrt(speed*speed+2.*G*maxf(.0,at.y-.19)))/G
		var t := fposmod(_time+j*2.13,fall+.08) if pilot else _beat-delay
		var life := clampf(t/fall,0.,1.)
		t = life*fall
		var azimuth := i*2.4+seed*TAU
		var v := Vector3(cos(azimuth),speed,sin(azimuth))
		v.x = (1.-home*2.)*(.91+.89*cos(azimuth))
		if pilot: v.x *= .59
		var p := at + (v+_drift*.32)*t - Y*(.5*G*t*t)
		var turn := Basis(Y,azimuth+t*4.)*Basis(Z,t*7.)
		var scale := (.62+.54*j)*(.41 if pilot else 1.)
		scale *= smoothstep(.0,.059,life)*(1.-smoothstep(.8,1.,life))
		_place(i,p,turn,scale,1.-smoothstep(.39,.96,life))
