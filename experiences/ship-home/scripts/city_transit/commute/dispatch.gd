# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## This is a temporary route of a Company member, never another resident.
## Region time selects the working round. Once entered, the moving car
## owns its progress, including pauses, late lifts and wrap at the depot.
const Circuit = preload("circuit.gd")
const Transit = Circuit.Transit
const Transfer = Circuit.Transfer
const Walk = Circuit.Walk
var plan := Circuit.new()
var lift := Transfer.new()
var active := false
var phase := 0.
var delay := 0.
var advanced := 0.
var _tram: Transit
var _line: Transit.Line
var _path := Walk.new()
var _start := 0.
var _last := 0.
var _tick := 0.
var _epoch := 0.
var _held := false
var _away := false
var _tilted := 0
var _heading := 0.


func bind(tram: Transit, id: String, shift: Circuit.Shift) -> bool:
	_tram = tram
	_line = tram.line
	return plan.build(_line,id,shift)


func available() -> bool:
	return _tram.line == _line and _tram.service != null and _tram._live()


func away() -> void:
	# Grounds can stop sampling the cast indoors while trains keep
	# running. Keep the accepted car and any missed connections.
	_away = true
	lift.clear()
	lift.hide()


func reset() -> void:
	active = false
	_held = false
	_away = false
	lift.clear()
	lift.hide()


func _enter(time: float, elapsed: float) -> void:
	_start = time-elapsed
	phase = elapsed
	_epoch = _line.clock-phase
	plan.outbound.book(_line,_epoch,plan.start.length+Circuit.WAIT)
	plan.book_return(_line,_epoch)
	active = true


func _ride() -> bool:
	return (phase >= plan.outbound.board and phase < plan.outbound.exit_at+Transfer.LENGTH) or (
			phase >= plan.inbound.board and phase < plan.inbound.exit_at+Transfer.LENGTH)


func _advance(time: float, delta: float, speaking: bool) -> void:
	# A conversation can delay a walk to a platform. Rebook on release
	# without pulling the passenger to the train they would have caught.
	if speaking and not _ride():
		_held = true
	elif _held:
		_held = false
		_epoch = _line.clock-phase
		if phase < plan.outbound.board:
			plan.outbound.book(_line,_epoch,maxf(phase+.4,plan.start.length+Circuit.WAIT))
			plan.book_return(_line,_epoch)
		elif phase < plan.inbound.board:
			plan.inbound.book(_line,_epoch,maxf(phase+.4,plan.return_walk+Circuit.WAIT))
	else:
		phase += delta
		advanced = delta
	_last = time
	_tick = _line.clock


func sample(time: float, observer: Vector3, speaking: bool) -> Walk:
	delay = 0.
	advanced = 0.
	lift.clear()
	var delta := .0
	if active:
		delta = fposmod(_line.clock-_tick,_line.period)
		var gap := time-_last
		if gap < -.0001 or (not _away and gap > 3.):
			reset()
		elif _away:
			# Resolve complete unseen circuits against the region clock.
			# Inside the same round, never put a late rider back on an
			# earlier train. Across rounds, reconstruct just the new one.
			delta += maxi(0,roundi((gap-delta)/_line.period))*_line.period
			var arrival := plan.inbound.exit_at+Transfer.LENGTH+plan.finish.length
			if phase+delta >= maxf(plan.length,arrival):
				reset()
	var restore := not active or _away
	_away = false
	if not active:
		var elapsed := plan.window(time)
		if elapsed < 0.:
			return null
		_enter(time,elapsed)
		_last = time
		_tick = _line.clock
	else:
		_advance(time,delta,speaking)
	var out := plan.outbound
	var back := plan.inbound
	if not _held:
		if out.check(_tram,_epoch,phase,observer,restore):
			plan.book_return(_line,_epoch)
		if out.landed:
			back.check(_tram,_epoch,phase,observer,restore)
	if phase < plan.start.length:
		return _walk(plan.start,phase)
	if phase < out.board:
		return _wait(out.edge,out.origin,plan.start.length,out.board)
	if phase < out.exit_at+Transfer.LENGTH:
		out.sample(_line,lift,_path,phase,plan.side)
		return _path
	if phase < plan.task_begin:
		return _walk(plan.delivery,phase-out.exit_at-Transfer.LENGTH)
	if phase < plan.task_end:
		plan.work(_path,phase)
		return _path
	if phase < plan.return_walk:
		return _walk(plan.collect,phase-plan.task_end)
	if phase < back.board:
		return _wait(back.edge,back.origin,plan.return_walk,back.board)
	if phase < back.exit_at+Transfer.LENGTH:
		back.sample(_line,lift,_path,phase,plan.side)
		return _path
	var arrived := back.exit_at+Transfer.LENGTH
	var leave := maxf(arrived,plan.length-plan.finish.length)
	if phase < leave:
		return _wait(back.exit_edge,back.destination,arrived,leave,"report")
	var end := leave+plan.finish.length
	if phase < end or time < _start+plan.length:
		return _walk(plan.finish,phase-leave)
	# Only an overrun costs shift time. Company already recovers that
	# debt while stationary, never by increasing the walking cadence.
	delay = maxf(0.,time-_start-plan.length-minf(phase-end,.25))
	active = false
	return null


func _walk(path: Walk, t: float) -> Walk:
	path.sample(t)
	return path


func _wait(at: Vector3, station: int, begin: float, end: float, action := "wait") -> Walk:
	_path.place = _line.stops[station].id
	_path.p = at
	_path.target = _line.stops[station].point
	_path.action = action
	_path.age = phase-begin
	_path.left = end-phase
	_path.travel = 0.
	return _path


func pose_clock() -> float:
	return _start+phase


func level(body: Node3D) -> void:
	# Reuse the exact heading before applying the bank. Reading Euler
	# yaw back from a tilted frame can make a paused rider slowly turn.
	if _tilted == body.get_instance_id():
		body.rotation = Vector3(0.,_heading,0.)
	_tilted = 0


func present(body: Node3D) -> void:
	if not active:
		lift.hide()
		return
	if lift.up != Vector3.UP:
		_tilted = body.get_instance_id()
		_heading = body.rotation.y
		body.basis = Basis(Quaternion(Vector3.UP,lift.up.normalized()))*body.basis
	lift.present(_tram,body.get_parent_node_3d())
