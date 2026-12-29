# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two of the existing Ambience points at most, including the brake tail
## and the shoe. No player, listener, bus, simulation clock or event queue.
const Players = preload("players.gd")
const Motion = preload("city_motion.gd")
const Bank = preload("city_bank.gd")
const LIMIT := 2
const CONTACT := 24.
var bank := Bank.new()
var motion := Motion.new()
var _frame := -1


func reset() -> void:
	if _frame >= 0:
		motion.reset()
		_frame = -1


func _run(players: Players, drive: Motion.Drive, room: int) -> int:
	if not drive:
		return room
	if not bank.clips.has(drive.key):
		bank.warm_city(drive.key)
		return room
	var point := players._find(drive.key)
	if point:
		point.retiring = false
	elif room <= 0:
		return room
	else:
		room -= 1
	players.bed(drive.key, drive.at, drive.radius, drive.gain, drive.pitch)
	return room


func _present(players: Players, eye: Vector3, limit: int, fresh: bool) -> void:
	var first: Motion.Drive
	var second: Motion.Drive
	var high := .0
	var low := .0
	for drive in motion.drives:
		if drive.gain <= 0.:
			continue
		var score := drive.gain * Players.attenuation(eye.distance_to(drive.at), drive.radius)
		if score < .0008:
			continue
		# Favour a moving pallet over diffuse machinery, keep a little
		# hysteresis when two blade passes are almost equally loud.
		if drive in motion.rollers:
			score *= 1.36
		var held := players._find(drive.key)
		if held and not held.retiring:
			score *= 1.24
		if score > high:
			low = high
			second = first
			high = score
			first = drive
		elif score > low:
			low = score
			second = drive
	if limit < 2:
		second = null
	var room := limit
	for p in players._points:
		if p.stream and Bank.LENGTH.has(p.key):
			room -= 1
			if p.role == "bed":
				# A new drive waits for the retiring point to be silent.
				p.retiring = true
	# A missing cold contact is preferable to a delayed thump. A repeated
	# display frame can renew a loop but never repeat the same landing.
	if fresh and room > 0 and players.pending() < Players.MAX_PENDING and bank.clips.has("shoe") \
			and motion.seat.is_finite() \
			and eye.distance_squared_to(motion.seat) < CONTACT * CONTACT:
		if players.submit("shoe", "detail", motion.seat, CONTACT, .105, .94):
			room -= 1
	room = _run(players, first, room)
	_run(players, second, room)
	if motion.incoming.is_finite() and eye.distance_squared_to(motion.incoming) < 34. * 34.:
		bank.warm_city("shoe")


func tick(players: Players, isle, shore: Node3D, eye: Vector3, lift: Vector3, frame: int) -> void:
	if not is_instance_valid(isle) or not isle.ready or isle.origin != shore or not eye.is_finite() \
			or not shore.is_visible_in_tree() or not isle.freight._ashore or Engine.time_scale <= 0.:
		if _frame >= 0:
			for p in players._points:
				if Bank.LENGTH.has(p.key):
					p.clear()
			reset()
		return
	# Day runs on physics ticks, ShipSound on display frames. A repeated
	# drawing of one pose must not read as a succession of motor stops.
	var fresh := frame != _frame
	if fresh:
		var dt := (frame - _frame) * Engine.time_scale / Engine.physics_ticks_per_second
		if _frame < 0 or dt <= 0. or dt > .16:
			dt = 0.
		_frame = frame
		motion.read(isle, dt)
	# Preserve the three original lift, links and press points at the loft.
	var loft := eye.distance_squared_to(shore.to_global(lift)) < 41. * 41.
	_present(players, eye, 1 if loft else LIMIT, fresh)
