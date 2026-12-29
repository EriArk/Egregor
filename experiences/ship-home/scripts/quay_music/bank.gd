# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A closed set of immutable clips. No voice, actor, pitch, ID, distance or
## world state enters a cache key. One low-priority job, never a thread per hit.
const Take = preload("resonator.gd")
const Island = preload("island.gd")
const Arms = preload("armature.gd")
const Tune = preload("first_light.gd")
const ENTRY := ["gate", "matter", "mat"]
const MAX_WAITING := 16
const MUSIC := "first_day"
var clips: Dictionary[String, AudioStreamWAV] = {}
var bytes := 0
var _waiting: Array[String] = []
var _active: Array = []
var _result: Array = []
var _task := -1
var _failed := false


static func length_ms(key: String) -> int:
	if key == MUSIC:
		return Tune.MS
	if Arms.PROFILE.has(key):
		return Arms.PROFILE[key][1]
	if key.begins_with("hit_"):
		return Arms.IMPACT.get(key.substr(4), 0)
	for table: Dictionary in [Island.CUES, Island.BEDS, Island.DETAILS, Arms.HANDLING]:
		if table.has(key):
			return table[key]
	return 0


static func loops(key: String) -> bool:
	return key == "beam" or Island.BEDS.has(key)


static func render(key: String) -> PackedByteArray:
	var ms := length_ms(key)
	if not ms:
		return PackedByteArray()
	var s := Take.new(ms, key.hash(), loops(key))
	if key == MUSIC:
		Tune.play(s)
		return s.pcm(.119)
	if Arms.PROFILE.has(key):
		Arms.strike(s, key)
	elif Arms.HANDLING.has(key):
		Arms.handle(s, key)
	elif key.begins_with("hit_"):
		Arms.contact(s, key.substr(4))
	else:
		Island.play(s, key)
	return s.pcm(.085 if loops(key) else .106)


static func clip(key: String, pcm: PackedByteArray) -> AudioStreamWAV:
	if pcm.is_empty() or pcm.size() != roundi(length_ms(key) * .001 * Take.RATE) * 2:
		return null
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = Take.RATE
	wav.stereo = false
	wav.data = pcm
	if loops(key):
		wav.loop_begin = 0
		wav.loop_end = pcm.size() >> 1
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wav


static func _bake(keys: Array, result: Array) -> void:
	# No AudioServer, resources or scene objects in this callable. The main
	# thread reads the result only after the pool's completion barrier.
	for i in keys.size():
		result[i] = render(keys[i])


func _start(keys: Array) -> void:
	_active = keys
	_result.resize(keys.size())
	_task = WorkerThreadPool.add_task(_bake.bind(keys, _result), false, "Nearshore sound")
	if _task < 0:
		_failed = true
		_active = []
		_result = []


func entrance() -> void:
	if not _failed and _task < 0 and clips.is_empty() and _waiting.is_empty():
		_start(ENTRY)


func request(key: String, urgent := false) -> void:
	if _failed or clips.has(key) or key in _active or not length_ms(key):
		return
	if key in _waiting:
		if not urgent:
			return
		_waiting.erase(key)
	if _waiting.size() >= MAX_WAITING:
		if not urgent:
			return
		_waiting.pop_back()
	if urgent:
		_waiting.push_front(key)
	else:
		_waiting.append(key)


func poll() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	for i in _active.size():
		var key: String = _active[i]
		var pcm: PackedByteArray = _result[i]
		var wav := clip(key, pcm)
		if wav:
			clips[key] = wav
			bytes += pcm.size()
	_active = []
	_result = []


func advance() -> void:
	if _task < 0 and not _failed and not _waiting.is_empty():
		_start([_waiting.pop_front()])


func waiting() -> int:
	return _active.size() + _waiting.size()


func forget_requests() -> void:
	_waiting.clear()


func drop() -> void:
	# Only teardown joins an unfinished job. The queue has no live tasks.
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_failed = false
	_waiting.clear()
	_active = []
	_result = []
	clips.clear()
	bytes = 0
