# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A dispatch starts and finishes at the worker's normal district gate.
## Trade whole patrol laps only. Home, the first patrol, lunch and both
## handovers retain the original shift clock and the exact public paths.
const Connection = preload("connection.gd")
const Transfer = Connection.Transfer
const Transit = Connection.Transit
const District = Transit.Survey.District
const Shift = preload("../../threshold_life/shift.gd")
const Freight = preload("../../city_freight/lane.gd")
const Walk = Shift.Walk
const ROUNDS := {
	"parcel":["depot","college"],
	"fuse":["utility","depot"],
}
const BLOCKS := [1,3]
const WAIT := 5.
const MIN_WORK := 26.
var shift: Shift
var outbound: Connection
var inbound: Connection
var base := ""
var address := ""
var side := 1.
var start := Walk.new()
var delivery := Walk.new()
var collect := Walk.new()
var finish := Walk.new()
var gaze := Vector3.ZERO
var length := 0.
var lap := 0.
var return_walk := 0.
var task_begin := 0.
var task_end := 0.
var _actions: Array[String] = []


static func _link(path: Walk, stop: String, points: PackedVector3Array, speed: float) -> void:
	path.repeat = false
	path.walk(stop,points,speed)


func build(line: Transit.Line, id: String, day: Shift) -> bool:
	if not ROUNDS.has(id) or not day or not day.ready() or day.blocks.size() != 5:
		return false
	base = ROUNDS[id][0]
	address = ROUNDS[id][1]
	var gate: Vector3 = District.ENTRIES[base]
	var patrol := day.blocks[1]
	if day.blocks[3] != patrol or not Shift.first(patrol).is_equal_approx(gate) or (
			not patrol.end.is_equal_approx(gate) or patrol.speed <= 0.):
		return false
	var a := -1
	var b := -1
	for i in line.stops.size():
		if line.stops[i].id == base:
			a = i
		if line.stops[i].id == address:
			b = i
	if a < 0 or b < 0 or line.interval <= Transfer.LENGTH or line.cars.is_empty():
		return false
	var here: Vector3 = line.stops[a].point
	var there: Vector3 = line.stops[b].point
	# Both pavement links run on the centreline of a surveyed east-west
	# avenue. Do not project them onto different stops of a custom line.
	var entry: Vector3 = District.ENTRIES[address]
	if not here.is_equal_approx(gate+Vector3.LEFT*(4. if id == "parcel" else -4.)) or (
			not there.is_equal_approx(entry+Vector3.LEFT*4.)):
		return false
	for i in [a,b]:
		var row: Dictionary = line.stops[i]
		var pad: Vector3 = row.point
		if not pad.is_equal_approx(row.dock-Vector3.UP*Transit.Survey.LIFT) or (
				absf(row.lever.z-pad.z) < 1.4):
			return false
	var first := here+here.direction_to(gate)*Transfer.EDGE
	var second := there+there.direction_to(entry)*Transfer.EDGE
	outbound = Connection.new(line,a,b,first,second)
	inbound = Connection.new(line,b,a,second,first)
	if minf(outbound.flight,inbound.flight) <= Transit.Line.DWELL+Transfer.LENGTH:
		return false
	var way := PackedVector3Array([second,entry])
	if id == "parcel":
		# The public document ledge, a place east of the copyist's own.
		way.append(Vector3(48.25,6,-18))
		way.append(Vector3(48.25,6,-16.44))
		gaze = way[-1]+Vector3.BACK
		_actions.assign(["unpack","file","pack"])
	else:
		# Same pedestrian approach as the weigh station. Inspect the
		# induction heads without entering the loading or lever volumes.
		var x: float = Freight.GATES[0]+2.5
		way.append(Vector3(x,0,80))
		way.append(Vector3(x,0,86.2))
		gaze = Freight.pad(0)
		_actions.assign(["check","inspect","report"])
		side = -1.
	_link(start,base,PackedVector3Array([gate,first]),patrol.speed)
	_link(delivery,address,way,patrol.speed)
	way.reverse()
	_link(collect,address,way,patrol.speed)
	_link(finish,base,PackedVector3Array([first,gate]),patrol.speed)
	shift = day
	lap = patrol.length
	# Worst wait on each platform is one headway in addition to WAIT.
	var total := start.length+delivery.length+collect.length+finish.length+MIN_WORK
	total += line.period+2.*(Transfer.LENGTH+line.interval+WAIT)+3.
	length = ceili(total/lap)*lap
	return start.ready() and delivery.ready() and collect.ready() and finish.ready() and (
			length+lap <= maxf(day.ends[1]-day.ends[0],day.ends[3]-day.ends[2]))


func window(time: float) -> float:
	var within := fposmod(time-shift.start,shift.period)
	for block: int in BLOCKS:
		var first := shift.ends[block-1]+lap
		if within < first or within >= shift.ends[block]:
			continue
		var elapsed := fposmod(within-first,length+lap)
		if elapsed < length and within-elapsed+length <= shift.ends[block]+.00001:
			return elapsed
	return -1.


func book_return(line: Transit.Line, epoch: float) -> void:
	task_begin = outbound.exit_at+Transfer.LENGTH+delivery.length
	var first := task_begin+MIN_WORK+collect.length+WAIT
	var last := length-finish.length-Transfer.LENGTH-inbound.flight-3.
	inbound.book(line,epoch,maxf(first,last-line.interval))
	# If the return is missed, keep waiting. Never repeat the work or
	# jump from the pavement back to the delivery counter.
	return_walk = inbound.board-WAIT
	task_end = return_walk-collect.length


func work(path: Walk, phase: float) -> void:
	var span := (task_end-task_begin)/_actions.size()
	var index := clampi(floori((phase-task_begin)/span),0,_actions.size()-1)
	path.place = address
	path.p = delivery.end
	path.target = gaze
	path.action = _actions[index]
	path.age = phase-task_begin-span*index
	path.left = maxf(0.,span-path.age)
	path.travel = 0.
