# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Use Home's existing notice and the idle Talk page. Talk.begin() dismisses
## that page synchronously before the first syllable of a real conversation.
## No second channel, modal input, camera, automatic answer or visit count.
const KIT := "academy_day/academy"
const MIN_READ := 1.45
var _home: WeakRef
var _stamp := -1
var _notice := ""
var _cue := 0
var _elapsed := 0.


func active() -> bool:
	return _home != null


static func _clear_view(h) -> bool:
	return not h.paused and not h.closing and not h.suspended_for_focus and not h.transit_locked \
			and not h.speech.visible and not h.menu.visible and not h.comms.visible \
			and not h.comms.indicator.visible and not h.comms.signal_strip.visible \
			and not h.foot.wheel and not h.lift_passage.active and not h.walker.gear_open \
			and not h.contact_ring.visible and h._free_look() and h.kit.available() \
			and h.menu_nav.surface().is_empty()


func free_to_speak(day, isle) -> bool:
	var h = day.h
	return not active() and h.get("message_time") != null and h.message_time <= 0. and h.get("menu_nav") != null \
			and not day.desk.resting() and not isle.tram.riding() and _clear_view(h) \
			and not h.speech.page.active()


func say(h, chat: Dictionary, line: String, cue: int, actor: Node3D) -> bool:
	if chat.get("identity") != KIT or line.is_empty() or not h.speech.page.begin(
			h.speech,h,KIT,chat.name_tag,[line],chat.options.merged({"paginate":false},true)):
		return false
	_home = weakref(h)
	_stamp = h.speech.stamp
	_notice = chat.name_tag + "  ·  " + line
	_cue = cue
	_elapsed = 0.
	if actor:
		h.speech.page.animate(actor)
	h.notify(_notice)
	var speed := 13. if h.speech.page.locale in ["ja","zh_Hans"] else 24.
	var slow: bool = h.preferences.values.get("Dialogue speed") == "Slow"
	if slow:
		speed *= .64
	# The three-sight recap can take over eight seconds on Slow.
	h.message_time = clampf(.65 + line.length()/speed,3.,10. if slow else 8.)
	return true


func _ours(h) -> bool:
	return is_instance_valid(h.speech) and not h.speech.visible and h.speech.stamp == _stamp \
			and h.speech.page.identity == KIT


# An interrupted flash still belongs in the short account at the door.
func advance(h, dt: float) -> int:
	if not active():
		return 0
	if h != _home.get_ref() or not _ours(h) or h.message != _notice or h.message_time <= 0. \
			or h.speech.page.locale != h.speech.page.L.current() \
			or not _clear_view(h) or not is_finite(dt) or dt < 0.:
		clear()
		return 0
	h.speech.page.step(dt,h.preferences.values)
	_elapsed += minf(dt,.2)
	# Even Instant needs time on screen. Other speeds follow the real page,
	# including punctuation pauses and the Japanese/Chinese reveal rate.
	return _cue if _elapsed >= MIN_READ and h.speech.page.full() else 0


func clear() -> void:
	if not active():
		return
	var h = _home.get_ref()
	if is_instance_valid(h):
		if _ours(h):
			h.speech.page.dismiss()
		if h.message == _notice:
			h.message = ""
			h.message_time = 0.
	_home = null
	_notice = ""
	_cue = 0
