# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The two large survey prints are common to all dials. Start one decode
## at a time on final approach. Only the main thread creates textures.
const ROOT := "res://assets/pad/pad_"
const KEYS := ["ink", "relief"]

var prints: Dictionary[String, ImageTexture] = {}
var active := ""
var missed := false


func complete() -> bool:
	return prints.size() == KEYS.size()


func _take(discard := false) -> void:
	var picture := ResourceLoader.load_threaded_get(ROOT + active + ".res") as Image
	if not discard and picture:
		prints[active] = ImageTexture.create_from_image(picture)
	elif not discard:
		missed = true
	active = ""


func advance(nearby: bool) -> void:
	if active != "":
		var state := ResourceLoader.load_threaded_get_status(ROOT + active + ".res")
		if state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_take()
		return
	if not nearby or missed or complete():
		return
	for key: String in KEYS:
		if not prints.has(key):
			if ResourceLoader.load_threaded_request(ROOT + key + ".res", "Image") == OK:
				active = key
			else:
				missed = true
			return


func texture(key: String) -> ImageTexture:
	# A direct restore or a fast landing may arrive between the two reads.
	if active == key:
		_take()
	if not prints.has(key):
		prints[key] = ImageTexture.create_from_image(load(ROOT + key + ".res") as Image)
	return prints[key]


func clear() -> void:
	if active != "":
		_take(true)
	prints.clear()
	missed = false
