# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local day, including a shift which crosses midnight. A block is one
## actual Walk, however many rounds fit between the two breaks. No scene,
## per-frame pathfinding, repeated point buffers or simulated missed ticks.
const Walk = preload("walk.gd")
var period: float
var start: float
var length := 0.
var blocks: Array[Walk] = []
var ends := PackedFloat64Array()
var valid := true

func _init(seconds: float) -> void:
	period = seconds

static func first(path: Walk) -> Vector3:
	var step: Dictionary = path.steps[0]
	return step.points[0] if step.action == "walk" else step.at

func add(path: Walk, laps := 1) -> void:
	if not path.ready() or laps < 1:
		valid = false
		return
	var entry := first(path)
	if not blocks.is_empty() and not blocks[-1].end.is_equal_approx(entry):
		valid = false
	if laps > 1 and not path.end.is_equal_approx(entry):
		valid = false
	blocks.append(path)
	length += path.length * laps
	ends.append(length)

func ready() -> bool:
	return valid and length > 0. and length < period and blocks[-1].end.is_equal_approx(first(blocks[0]))

# The interval at home has no public actor. At dawn the same resident
# reappears at the same hall table, even after an island reload.
func sample(clock: float, reduced := false) -> Walk:
	var t := fposmod(clock - start, period)
	if t >= length:
		return null
	var index := ends.bsearch(t, false)
	if index > 0:
		t -= ends[index - 1]
	var path := blocks[index]
	path.sample(fposmod(t, path.length), reduced)
	return path
