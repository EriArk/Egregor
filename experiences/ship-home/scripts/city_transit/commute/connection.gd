# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Signed times within a work round. Epoch is the actual train clock at
## its start. A departure fixes the car, not just the station number.
const Transfer = preload("transfer.gd")
const Transit = Transfer.Transit
const Line = Transit.Line
const Walk = Transfer.Walk
const Person = Transit.Passage.Person
const GAP := .52
const BOTTOM := Transfer.CABIN+Transfer.STROKE
var origin: int
var destination: int
var edge: Vector3
var exit_edge: Vector3
var flight: float
var board := INF
var exit_at := INF
var car := -1
var boarded := false
var landed := false
var missed := 0
var _age := -1.
var _previous := Vector3.INF
var _reverse_until := -INF
var _rate := 1.
var _delay := 0.
var _waiting := false
var _short := false
var _lane := BoxShape3D.new()
var _probe := PhysicsShapeQueryParameters3D.new()


func _init(line: Line, start: int, finish: int, a: Vector3, b: Vector3) -> void:
	origin = start
	destination = finish
	edge = a
	exit_edge = b
	_probe.shape = _lane
	_probe.collision_mask = Person.PERSON_LAYER
	flight = fposmod(line.arrival[finish]-line.arrival[start],line.period)


func book(line: Line, epoch: float, ready: float) -> void:
	var first := line.arrival[origin]+Transfer.CUT-epoch
	board = ready+fposmod(first-ready,line.interval)
	car = posmod(roundi((first-board)/line.interval),line.cars.size())
	exit_at = board+flight
	boarded = false
	landed = false
	missed = 0
	_age = -1.
	_previous = Vector3.INF
	_reverse_until = -INF
	_delay = 0.
	_waiting = false
	_short = false


# Independent of distance culling, including passage across station zero.
# The car's own stop and age must account for all of the intervening time.
func matches(line: Line, t: float) -> bool:
	var run := line.cars[car]
	var at := line.arrival[run.stop]+run.age
	var expected := line.arrival[origin]+Transfer.CUT+(t-board)
	return absf(wrapf(at-expected,-line.period*.5,line.period*.5)) < .001 and run.frame.is_finite()


func _clear(tram: Transit, stop: int, at: Vector3, observer: Vector3, late: float, restore: bool) -> bool:
	if tram.passenger.car == car:
		return false
	var run := tram.line.cars[car]
	var row: Dictionary = tram.line.stops[stop]
	# Only a cold reconstruction may be part way through a known stroke.
	# Never catch a moving car after arriving late on foot.
	if not restore or late < Line.DWELL-Transfer.CUT:
		if run.moving or run.stop != stop or run.frame.origin.distance_to(row.dock) > .002:
			return false
		if not restore and late > .251:
			return false
	var p: Vector3 = row.point
	if observer.distance_squared_to(p) < 1.16*1.16:
		return false
	var tread := p+p.direction_to(at)*Transfer.ON_DISC
	return _room(tram,tread,at,observer,stop == destination)


# Company bypasses ordinary passing while the lift owns the feet. The
# observer is a foot position, not a sphere centred on the pavement.
func _room(tram: Transit, a: Vector3, b: Vector3, observer: Vector3, people := true) -> bool:
	# Both surveyed links follow the local east-west avenue.
	if absf(observer.y-b.y) < 1.4:
		var x := clampf(observer.x,minf(a.x,b.x),maxf(a.x,b.x))
		if Vector2(observer.x-x,observer.z-b.z).length_squared() <= GAP*GAP:
			return false
	if not people:
		return true
	var root := tram.service.root
	var span := Vector3(absf(a.x-b.x),1.35,0.)+Vector3(1,0,1)*(2.*(GAP-Person.RADIUS))
	if _lane.size != span:
		_lane.size = span
	_probe.transform = root.global_transform*Transform3D(Basis.IDENTITY,(a+b)*.5+Vector3.UP*.7)
	for hit: Dictionary in root.get_world_3d().direct_space_state.intersect_shape(_probe,2):
		var body = hit.collider
		# The only resident standing on our previous mark is the rider.
		if not body is Person or not body.position.is_equal_approx(_previous):
			return false
	return true


# Returns true if this leg now ends later. A missed lift on the pavement
# costs one headway. A missed exit costs a circuit on the SAME vehicle.
func check(tram: Transit, epoch: float, t: float, observer: Vector3, restore: bool) -> bool:
	if landed or t < board:
		return false
	var line := tram.line
	if not boarded:
		if not matches(line,t) or ((not restore or t < board+Transfer.LENGTH) and
				not _clear(tram,origin,edge,observer,t-board,restore)):
			var skips := missed+1
			book(line,epoch,t+.01)
			missed = skips
			return true
		boarded = true
	if t < exit_at:
		return false
	var age := t-exit_at
	if restore and age >= Transfer.LENGTH:
		landed = true
		return false
	_waiting = false
	var centre: Vector3 = line.stops[destination].point
	var tread := centre+centre.direction_to(exit_edge)*Transfer.ON_DISC
	if _age < 0.:
		if not matches(line,t) or not _clear(tram,destination,exit_edge,observer,age,restore):
			return _miss(line)
	elif _previous.y > centre.y+Person.HEIGHT and age < Line.DWELL-Transfer.CUT:
		# Still above head height. Retrace the actual stroke to the same
		# car and close the well before departure, even on a late step.
		if observer.distance_squared_to(centre) < 1.16*1.16 or not _room(tram,tread,exit_edge,observer):
			_rate = maxf(1.,(_age-Transfer.CABIN+.51)/(Line.DWELL-Transfer.CUT-age))
			_reverse_until = t+_age/_rate
			return _miss(line)
	else:
		# Below head level, finish lowering even if the street is busy.
		# A late arrival on the tread leaves the centre of the disc free.
		if _age <= BOTTOM and not _short and not _room(tram,tread,tread,observer):
			_short = _room(tram,centre,centre,observer)
		var foot := centre if _short else tread
		if _age > BOTTOM:
			foot.x = _previous.x
		if age >= BOTTOM and not _room(tram,foot,exit_edge,observer):
			# Only the remaining walk is late. Never recall a departing car.
			_age = maxf(BOTTOM,_age)
			var wait := maxf(0.,age-_age)
			_waiting = true
			_delay += wait
			exit_at += wait
			return wait > 0.
	_age = age
	landed = age >= Transfer.LENGTH
	return false


func _miss(line: Line) -> bool:
	exit_at += line.period
	missed += 1
	_age = -1.
	_previous = Vector3.INF
	return true


func sample(line: Line, lift: Transfer, path: Walk, t: float, side: float) -> void:
	var run := line.cars[car]
	path.place = line.stops[run.stop].id
	path.travel = 0.
	path.age = t-board
	path.left = maxf(0.,exit_at+Transfer.LENGTH-t)
	if t < board+Transfer.LENGTH:
		lift.move(path,run,line.stops[origin],edge,side,t-board,true)
	elif t >= exit_at:
		lift.move(path,run,line.stops[destination],exit_edge,side,_age,false,_delay,_short)
		if _waiting:
			path.action = "wait"
		_previous = path.p
	elif t < _reverse_until:
		lift.move(path,run,line.stops[destination],exit_edge,side,(_reverse_until-t)*_rate,false)
	else:
		lift.aboard(path,run,side)
