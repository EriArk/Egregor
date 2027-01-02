# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two looms per quick-change coupling. No world RNG, timers or saved
## solution. A terminal belongs to the live circuit only via matching pins.
const WIDTH := 6
const HEIGHT := 4
const COUNT := WIDTH * HEIGHT
const LAYERS := 2
const DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
var pins := PackedInt32Array()
var current := PackedInt32Array()
var live := 0
var turns := 0
var socket := 0
var panel := 0
var batch := ""
var verified := false

static func neighbour(i: int, side: int) -> int:
	var p: Vector2i = Vector2i(i % WIDTH, i / WIDTH) + DIRS[side]
	if p.x < 0 or p.x >= WIDTH or p.y < 0 or p.y >= HEIGHT:
		return -1
	return p.x + WIDTH * p.y

static func twist(bits: int) -> int:
	return ((bits << 1) | (bits >> 3)) & 15

# Build a spanning tree with short branches. Its 23 connections use
# exactly 46 ends, so a fully powered grid cannot have any loose ends.
static func harness(key: String, source: int) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = (key + "/spool").hash()
	var wire := PackedInt32Array()
	wire.resize(COUNT)
	var frontier: Array[int] = [source]
	while not frontier.is_empty():
		var n := rng.randi_range(0, frontier.size() - 1)
		var at := frontier[n]
		var sides := PackedInt32Array()
		for side in 4:
			var next := neighbour(at, side)
			if next != -1 and wire[next] == 0:
				sides.append(side)
		if sides.is_empty():
			frontier.remove_at(n)
			continue
		var side: int = sides[rng.randi_range(0, sides.size() - 1)]
		var next := neighbour(at, side)
		wire[at] |= 1 << side
		wire[next] = 1 << ((side + 2) % 4)
		frontier.append(next)
	return wire

func start(assignment: String) -> void:
	batch = assignment
	panel = 0
	turns = 0
	verified = false
	_wire()

func diagram() -> String:
	return batch + "/" + str(panel)

func _wire() -> void:
	var key := diagram()
	var rng := RandomNumberGenerator.new()
	rng.seed = (key + "/plug").hash()
	socket = WIDTH * (1 + int(rng.randi() % (HEIGHT - 2)))
	var original := harness(key, socket)
	pins = original.duplicate()
	# The incoming block stays in place. Keep some correct pieces, but
	# never start with a solution or a single accidental turn to go.
	var changed := 0
	for i in COUNT:
		if i == socket or pins[i] == 15:
			continue
		var before := pins[i]
		for j in rng.randi_range(0, 3):
			pins[i] = twist(pins[i])
		if pins[i] == before and changed < 8 and rng.randi() % 2 == 0:
			pins[i] = twist(before)
		changed += int(pins[i] != before)
	for i in COUNT:
		if changed >= 8:
			break
		if i != socket and pins[i] != 15:
			# Deterministic fallback for the rare nearly-complete shuffle.
			if pins[i] == original[i]:
				pins[i] = twist(pins[i])
				changed += 1
	trace()

func trace() -> void:
	current.resize(COUNT)
	current.fill(0)
	var queue: Array[int] = [socket]
	current[socket] = 1
	var i := 0
	while i < queue.size():
		var src := queue[i]
		i += 1
		for side in 4:
			if (pins[src] & (1 << side)) == 0:
				continue
			var dest := neighbour(src, side)
			if dest < 0 or current[dest] or (pins[dest] & (1 << ((side + 2) % 4))) == 0:
				continue
			current[dest] = current[src] + 1
			queue.append(dest)
	live = queue.size()

func turn(at: int) -> bool:
	if batch.is_empty() or verified or at < 0 or at >= COUNT or live == COUNT or at == socket or pins[at] == 15:
		return false
	pins[at] = twist(pins[at])
	turns += 1
	trace()
	return true

func test_line() -> bool:
	if batch.is_empty() or verified or turns == 0:
		return false
	trace()
	if live != COUNT:
		return false
	if panel + 1 < LAYERS:
		panel += 1
		_wire()
	else:
		verified = true
	return true
