# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The draft, the model on the walker's existing skeleton and the saved
## appearance belong to one Egregore pilot. Never modify their SDK identity.
const Wearer = preload("../arrival_look/wearer.gd")
const Editor = preload("../arrival_look/editor.gd")


class FittingBook extends Editor:
	signal backgrounded

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_visible_in_tree():
			backgrounded.emit()

	# Back puts the preview to sleep before emitting back_requested.
	# A rejected draft must hand the same controls and model back.
	func draft_failed() -> void:
		if _leaving:
			_leaving = false
			_visibility()
		_retry = true
		queue_redraw()


var wearer := Wearer.new()
var view: FittingBook
var _owner := ""
var _slot := 0
var _ward := 0
var _draft := {}
var _delay := 0.
var _stamp := 0
var _mirror := false


func install(day) -> bool:
	var h = day.h
	var p = day.pilot
	if not p or p.card.look.is_empty():
		return true
	var w = h.walker
	if w.avatar_owner == p.profile and is_instance_valid(w.skeleton):
		return wearer.apply(w,p.card.look,p.card.uniform)
	return wearer.expect(w,p.profile,p.card.look,p.card.uniform)


func _same_pilot(desk) -> bool:
	var p = desk.h.day.pilot
	return p != null and p.get_instance_id() == _slot and p == desk.h.store.pilot \
			and p.actor == _owner and p.profile == desk.h.profile


func _live(desk) -> bool:
	var day = desk.h.day
	return _same_pilot(desk) and day.ashore() and _ward == day._ward and day.grounds() != null \
			and day.grounds().get_instance_id() == _ward and not desk.h.closing and not desk.h.transit_locked \
			and desk.kind == "appearance" and desk._current == view and desk.h.walker.avatar_owner == day.pilot.profile \
			and (day.opening.fitting() if not _mirror else _beside_mirror(day))


static func _beside_mirror(day) -> bool:
	var isle = day.grounds()
	return day.ashore() and isle and day.pilot.course.completed("settle") \
			and day.pilot.has_key(day.pilot.room()) and not day.opening.busy() \
			and day.fixtures.reaches("mirror",isle.origin.to_local(day.h.walker.global_position))


func start(desk, mirror: bool) -> bool:
	var h = desk.h
	var day = h.day
	var p = day.pilot
	if not day.ready() or not h.arrival_identity_resolved or h.walker.avatar_owner != p.profile:
		return false
	if mirror:
		if not _beside_mirror(day): return false
	elif not day.opening.fitting() or not p.needs_look():
		return false
	if not is_instance_valid(view):
		view = FittingBook.new()
		view.hide()
		h.menu.add_child(view)
		view.set_prompts(h.prompts)
		view.preview_changed.connect(_preview.bind(desk))
		view.confirm_requested.connect(_accept.bind(desk))
		view.back_requested.connect(depart.bind(desk))
		view.backgrounded.connect(_background.bind(desk))
	if mirror or not _same_pilot(desk):
		forget()
	_mirror = mirror
	_owner = p.actor
	_slot = p.get_instance_id()
	_ward = day._ward
	_stamp += 1
	_delay = 0.
	desk._current = view
	var initial: Dictionary = p.card.look if mirror else p.card.draft
	if not view.bind_models(h.walker,_draft if pending() else initial,_stamp):
		return false
	if pending():
		# Continue after the exit warning permits one more draft write.
		_delay = .85
	elif not mirror and p.card.draft.is_empty():
		# Remember which side of the cut the player reached, even when
		# they quit before making their first edit.
		_draft = view.draft()
		flush(desk)
	return true


func _preview(change: Dictionary, stamp: int, desk) -> void:
	if not _mirror and _live(desk) and stamp == _stamp:
		_draft = {} if change == desk.h.day.pilot.card.draft else change
		_delay = .85


func pending() -> bool:
	return not _draft.is_empty()


# The profile commit saves the entire Home. A failed quit can leave this
# draft with its original pilot while Start owns the only visible page.
func flush(desk) -> bool:
	_delay = 0.
	if not pending():
		return true
	if _same_pilot(desk) and desk.h.day.opening.fitting() and desk.h.day.pilot.save_look(_draft,false):
		_draft = {}
		return true
	if _live(desk):
		view.draft_failed()
	return false


func _background(desk) -> void:
	if pending() and _live(desk):
		flush(desk)


# The game clock is paused while Start owns input. Its menu clock keeps
# quick swatch changes together in a single draft write.
func poll(desk, dt: float) -> void:
	if not pending() or _delay <= 0. or not _live(desk):
		return
	_delay -= dt
	if _delay <= 0.:
		flush(desk)


func _accept(look: Dictionary, stamp: int, desk) -> void:
	if stamp != _stamp or not _live(desk):
		return
	var day = desk.h.day
	if not day.ready():
		view.retry(stamp)
		return
	var p = day.pilot
	var old: Dictionary = p.card.look
	var suit: String = p.card.uniform
	# Prepare on the hidden rig first. An unreadable pack must never be
	# committed; an unsuccessful save must never expose the preview.
	if not wearer.apply(day.h.walker,look,suit):
		view.retry(stamp)
		return
	if not p.save_look(look,true,_mirror):
		if old.is_empty(): wearer.clear()
		else: wearer.apply(day.h.walker,old,suit)
		view.retry(stamp)
		return
	_draft = {}
	if _mirror:
		_return_to_mirror(desk)
	else:
		day.opening.chosen(day.h,day.grounds())
		desk.back()


func _return_to_mirror(desk) -> void:
	clear_page()
	desk.kind = "mirror"
	desk._revision = desk.h.day._revision
	if desk._start_form(desk.h.day.pilot):
		desk._current.show()
		desk.fit()
	else:
		desk.back()


func depart(desk) -> void:
	if not _live(desk):
		desk.back()
		return
	if _mirror:
		_return_to_mirror(desk)
		return
	var day = desk.h.day
	if not day.ready():
		_delay = 0.
		view.draft_failed()
		return
	if not flush(desk):
		return
	day.opening.rewind()
	desk.back()


func forget() -> void:
	_draft = {}
	_delay = 0.
	_slot = 0
	_owner = ""


func clear_page() -> void:
	if is_instance_valid(view):
		view.hide()
		view.clear_profile()
	if not pending():
		forget()
	_ward = 0
	_delay = 0.
	_mirror = false
