# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Signed times within a work round. Epoch is the actual train clock at
## its start. A departure fixes the car, not just the station number.
const Transfer = preload("transfer.gd")
const Transit = Transfer.Transit
const Line = Transit.Line
const Walk = Transfer.Walk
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


func _init(line: Line, start: int, finish: int, a: Vector3, b: Vector3) -> void:
	origin = start
	destination = finish
	edge = a
	exit_edge = b
	flight = fposmod(line.arrival[finish]-line.arrival[start],line.period)


func book(line: Line, epoch: float, ready: float) -> void:
	var first := line.arrival[origin]+Transfer.CUT-epoch
	board = ready+fposmod(first-ready,line.interval)
	car = posmod(roundi((first-board)/line.interval),line.cars.size())
	exit_at = board+flight
	boarded = false
	landed = false
	missed = 0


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
	if not restore and observer.distance_squared_to(p) < 1.16*1.16:
		return false
	var tread := p+p.direction_to(at)*Transfer.ON_DISC
	return restore or observer.distance_squared_to(Geometry3D.get_closest_point_to_segment(
			observer,tread,at)) > .52*.52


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
	if not matches(line,t) or ((not restore or t < exit_at+Transfer.LENGTH) and
			not _clear(tram,destination,exit_edge,observer,t-exit_at,restore)):
		exit_at += line.period
		missed += 1
		return true
	landed = true
	return false


func sample(line: Line, lift: Transfer, path: Walk, t: float, side: float) -> void:
	var run := line.cars[car]
	path.place = line.stops[run.stop].id
	path.travel = 0.
	path.age = t-board
	path.left = maxf(0.,exit_at+Transfer.LENGTH-t)
	if t < board+Transfer.LENGTH:
		lift.move(path,run,line.stops[origin],edge,side,t-board,true)
	elif t >= exit_at:
		lift.move(path,run,line.stops[destination],exit_edge,side,t-exit_at,false)
	else:
		lift.aboard(path,run,side)
