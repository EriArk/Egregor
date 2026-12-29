# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Exclusive hand-off after ShipSound.tick. No seek, stop, program change,
## new bus or mutation of the score's bookmarks, levels or quiet state.
const Handoff = preload("../cantina/handoff.gd")
const Bank = preload("bank.gd")
const GAIN := .338
var moment := ""
var state := ""
var starts := 0
var _fade := Handoff.new()
var _player: AudioStreamPlayer
var _time := 0.
var _quiet := 0.
var _breath := 0.


func request(bank: Bank, occasion: String) -> bool:
	if not moment.is_empty() or occasion not in ["graduate", "arrival"]:
		return false
	moment = occasion
	state = "waiting"
	_time = 0.
	_quiet = 0.
	_breath = 0.
	bank.request(Bank.MUSIC, true)
	return true


func _start(mix, bank: Bank) -> void:
	if not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		_player.bus = &"Music"
		mix.add_child(_player)
	_player.stream = bank.clips[Bank.MUSIC]
	_player.volume_linear = GAIN
	_player.play()
	state = "playing"
	starts += 1


func skip() -> void:
	if state == "playing":
		state = "cut"
	elif state == "waiting":
		state = "return" if _fade.amount > 0. else ""


func tick(mix, bank: Bank, dt: float, busy: bool) -> void:
	if state.is_empty():
		return
	if state == "waiting":
		_time += dt
		_quiet = 0. if busy else _quiet + dt
		if _time >= 15.:
			skip()
		elif _quiet >= .22 and bank.clips.has(Bank.MUSIC):
			_fade.scale(mix, 1., dt / .81)
			if _fade.amount >= 1.:
				# Leave a mix buffer between the last audible deck and the
				# first pluck, also if a new deck opens during the hand-off.
				_breath += dt
				if _breath >= .125:
					_start(mix, bank)
			return
		else:
			_breath = 0.
			if _fade.amount > 0.:
				_fade.scale(mix, 0., dt / .49)
				if _fade.amount <= 0.:
					_fade.release(mix)
			return
	if state == "playing" or state == "cut":
		_fade.scale(mix, 1., 1.)
		if busy:
			skip()
		if state == "cut":
			_player.volume_linear = move_toward(_player.volume_linear, 0., dt * 3.9)
			if _player.volume_linear <= .0001:
				_player.stop()
		if not _player.playing:
			_player.stream = null
			state = "return"
		return
	if state == "return":
		_fade.scale(mix, 0., dt / 1.12)
		if _fade.amount <= 0.:
			_fade.release(mix)
			state = ""


func hush(mix) -> void:
	if is_instance_valid(_player):
		_player.stop()
		_player.stream = null
	if not state.is_empty() or _fade.amount > 0.:
		_fade.release(mix)
	state = ""


func drop(mix) -> void:
	hush(mix)
	if is_instance_valid(_player):
		_player.queue_free()
	_player = null
	moment = ""
	starts = 0
