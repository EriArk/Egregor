# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Periodic local service. All cars use the same timetable, also for empty
## trips. Stations do not dispatch, rewind or move a car on a button press.
const DWELL := 8.
const OPEN := .72
const LAST_CALL := 4.65
const TRACTION := 4.2
const CURVE_LOAD := 5.
const SWING := .86
const LIMIT := 16.
const UP := Vector3.UP

class Run:
	var car := 0
	var stop := 0
	var age := 0.
	var moving := false
	var speed := 0.
	var frame := Transform3D.IDENTITY

# Sample the rounded control polygon once. A quadratic cut between consecutive
# midpoints can't throw the car beyond the surveyed corner like a free spline.
class Span:
	var track := PackedVector3Array()
	var bearing := PackedFloat32Array()
	var roll := PackedFloat32Array()
	var thrust := PackedFloat32Array()
	var speed := PackedFloat32Array()
	var time := PackedFloat32Array()
	var duration := 0.
	var reverse := false

	func _cut(a: Vector3, b: Vector3, c: Vector3) -> void:
		# Bound even the longest segment of an uneven cut. Read the
		# derivative here so an adjacent long chord cannot jerk the cab.
		var count := maxi(2, ceili(2.*maxf(a.distance_to(b),b.distance_to(c))))
		for j in range(1, count+1):
			var u := float(j)/count
			var left := a.lerp(b,u)
			var right := b.lerp(c,u)
			track.append(c if j == count else left.lerp(right,u))
			var dir := c-a if j == count and c == b else right-left
			bearing.append(_yaw(dir))

	func _yaw(dir: Vector3) -> float:
		return atan2(dir.x,dir.z) if reverse else atan2(-dir.x,-dir.z)

	func bake(start: Vector3, via: Array, end: Vector3, backing: bool) -> void:
		reverse = backing
		var path := PackedVector3Array([start])
		for guide: Vector3 in via:
			path.append(guide)
		path.append(end)
		track.append(start)
		bearing.append(_yaw(path[1]-start))
		for i in path.size():
			var p := path[i]
			_cut(p.lerp(path[maxi(0,i-1)],.5), p, p.lerp(path[mini(i+1,path.size()-1)],.5))
		var last := track.size()-1
		for i in track.size():
			speed.append(0. if i == 0 or i == last else LIMIT)
			roll.append(0.)
			thrust.append(0.)
		# Limit lateral load and slew in the actual turns, then propagate
		# braking backwards. Distance, not elapsed % of a block, sets speed.
		for i in range(1,last):
			var before := track[i]-track[i-1]
			var after := track[i+1]-track[i]
			var ds := (before.length()+after.length())*.5
			var bend := before.angle_to(after)/ds
			var swing := angle_difference(bearing[i-1],bearing[i+1])/(2.*ds)
			speed[i] = minf(LIMIT,sqrt(CURVE_LOAD/maxf(.001,bend)))
			roll[i] = -swing if reverse else swing
		# Bound angular speed on both ends of each chord, including the
		# very first turn after a stop and the point of inflection.
		for i in range(1,last+1):
			var angle := absf(angle_difference(bearing[i-1],bearing[i]))
			if angle > .00001:
				var cap := SWING*track[i-1].distance_to(track[i])/angle
				speed[i-1] = minf(speed[i-1],cap)
				speed[i] = minf(speed[i],cap)
		for i in range(1,last):
			speed[i] = minf(speed[i],_reachable(i-1,i))
		for i in range(last-1,0,-1):
			speed[i] = minf(speed[i],_reachable(i+1,i))
		time.append(0.)
		for i in range(1,last+1):
			var dt := 2.*track[i].distance_to(track[i-1])/(speed[i-1]+speed[i])
			duration += dt
			time.append(duration)
			var acc := (speed[i]-speed[i-1])/dt
			thrust[i-1] += acc*.5
			thrust[i] += acc*.5
			roll[i] = clampf(roll[i]*speed[i]*speed[i]*.012,-.064,.064)
		_smooth(roll)
		_smooth(thrust)

	func _reachable(i: int, j: int) -> float:
		return sqrt(speed[i]*speed[i]+2.*TRACTION*track[i].distance_to(track[j]))

	func _smooth(values: PackedFloat32Array) -> void:
		var old := values.duplicate()
		for i in range(1,values.size()-1):
			values[i] = (old[i-1]+2.*old[i]+old[i+1])*.25

	func pose(run: Run, elapsed: float, reduced: bool) -> void:
		var hi := clampi(time.bsearch(elapsed), 1, time.size()-1)
		var lo := hi-1
		var t := clampf((elapsed-time[lo])/(time[hi]-time[lo]),0.,1.)
		run.speed = lerpf(speed[lo],speed[hi],t)
		# Integrate constant acceleration between adjacent speed samples.
		var u := t*(speed[lo]+run.speed)/(speed[lo]+speed[hi])
		var axes := Basis(UP,lerp_angle(bearing[lo],bearing[hi],u))
		var at := track[lo].lerp(track[hi],u)
		if not reduced:
			var ease := smoothstep(0.,.95,minf(elapsed,duration-elapsed))
			var bank := lerpf(roll[lo],roll[hi],u)*ease
			var pitch := lerpf(thrust[lo],thrust[hi],u)*ease*(.007 if not reverse else -.007)
			axes = axes * Basis(Vector3.BACK,bank) * Basis(Vector3.RIGHT,pitch)
			at.y += .036*ease*sin(2.6*elapsed)
		run.frame = Transform3D(axes,at)

var stops: Array[Dictionary]
var spans: Array[Span] = []
var arrival := PackedFloat64Array()
var cars: Array[Run] = []
var period := 0.
var interval := 0.
var clock := 0.

func _init(addresses: Array[Dictionary]) -> void:
	stops = addresses
	for i in stops.size():
		var row: Dictionary = stops[i]
		var following: Dictionary = stops[(i+1)%stops.size()]
		var leg := Span.new()
		leg.bake(row.dock,row.via,following.dock,row.reverse)
		spans.append(leg)
		arrival.append(period)
		period += DWELL+leg.duration
	# Leave an empty throat at both reversing berths. One hardware set is
	# instanced across the fleet. The interval includes the actual dwell.
	var count := clampi(floori(period/(DWELL+11.)),1,5)
	interval = period/count
	for i in count:
		var run := Run.new()
		run.car = i
		cars.append(run)
	advance(0.,true)

func route() -> PackedVector3Array:
	var result := PackedVector3Array()
	for leg: Span in spans:
		if not result.is_empty():
			result.resize(result.size()-1)
		result.append_array(leg.track)
	return result

func advance(delta: float, reduced: bool) -> void:
	clock = fposmod(clock+delta,period)
	for run in cars:
		var t := fposmod(clock + interval*run.car,period)
		run.stop = maxi(0,arrival.bsearch(t,false)-1)
		run.age = t-arrival[run.stop]
		run.moving = run.age > DWELL
		var leg := spans[run.stop]
		if run.moving:
			leg.pose(run,run.age-DWELL,reduced)
		else:
			run.frame = Transform3D(Basis(UP,leg.bearing[0]),leg.track[0])
			run.speed = 0.

func docked(i: int) -> int:
	for run in cars:
		if run.stop == i and run.age >= OPEN-.00001 and run.age <= LAST_CALL+.00001:
			return run.car
	return -1

func wait_seconds(i: int) -> int:
	if docked(i) >= 0:
		return 0
	return maxi(1,ceili(fposmod(arrival[i]+OPEN-clock,interval)))
