# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Extend Day's actual conversations. A ticket is consumed even on Back;
## delayed answers cannot act on a new pilot, booth, speaker or course.
const Journal = preload("journal.gd")
var _ticket := 0
var _open := false


func waiting() -> bool:
	return _open


func cancel() -> void:
	_ticket += 1
	_open = false


static func _option(id: String, title: String) -> Dictionary:
	return {"id": id, "title": Journal.t(title)}


func _bind(desk, place: String, who: Node3D, opts: Dictionary) -> void:
	cancel()
	_open = true
	var p = desk.h.day.pilot
	var saved: Callable = opts.get("done", Callable())
	var offered: Array[String] = []
	for choice: Dictionary in opts.choices:
		if not choice.get("disabled", false):
			offered.append(choice.id)
	var token := {"key": _ticket, "offered": offered, "place": place, "who": weakref(who) if who else null,
		"actor": p.actor, "course": p.course.get_instance_id(), "prior": saved}
	opts.done = _reply.bind(desk, token)
	opts.alive = _valid.bind(desk, token)


func _valid(desk, token: Dictionary) -> bool:
	if not _open or token.key != _ticket or not desk._same() or desk.h.paused:
		return false
	var p = desk.h.day.pilot
	if p.actor != token.actor or p.course.get_instance_id() != token.course:
		return false
	if token.place == "tray":
		return desk._at("lab")
	if not desk._at(token.place):
		return false
	var who: Node3D = token.who.get_ref()
	return is_instance_valid(who) and who.is_visible_in_tree() and not who.is_queued_for_deletion() \
			and desk.h.day._cast.get(token.place) == who \
			and who.global_position.distance_to(desk.h.walker.global_position) < 2.22


func dialogue(desk, id: String, chat: Dictionary, speaker: Node3D) -> void:
	if id not in ["lab", "magic", "academy"] or not desk._bind() or not desk._at(id) \
			or not is_instance_valid(speaker) or desk.h.day._cast.get(id) != speaker:
		return
	var c = desk.h.day.pilot.course
	var opts: Dictionary = chat.options
	var choices: Array = opts.get("choices", []).duplicate(true)
	match id:
		"academy":
			if not c.graduated or choices.size() > 3:
				return
			if choices.is_empty():
				choices.append(_option("done", "Open Atlas"))
			choices.append(_option("water_route", "Where is Nevi?"))
		"lab":
			choices = [_option("practise", "I’ll try"), _option("demo", "Show me the wire")]
			if c.completed("handoff"):
				choices.append(_option("rehearse", "Another sample for practice"))
			choices.append(_option("leave", "Another time"))
		"magic":
			if not c.graduated:
				return
			if not c.completed("guide"):
				# Preserve the explicit invitation and its safe default.
				if not choices.any(func(option): return option.id == "learn"):
					return
			else:
				choices = [_option("leave", "Another time")]
				if c.completed("release") and not c.has_wand():
					choices.append(_option("bind_wand", "Accept my wand"))
				else:
					choices.append(_option("practise", "I’ll try"))
			if c.completed("release"):
				choices.append(_option("flow_again", "Practise stopping the flow"))
			choices.append(_option("demo", "Watch the water"))
	if choices.size() > 4:
		return
	desk.water.cancel(desk)
	desk._stop_charge()
	desk._stop_scan()
	desk._request = {}
	desk.isle.lab.cancel()
	opts.choices = choices
	_bind(desk, id, speaker, opts)


func tray(desk, can_give: bool) -> void:
	# An instrument prompt in the shared bubble. No remote conversation or
	# frozen camera. After the reply, take a new ray before moving the item.
	if _open or not desk.active("lab") or not desk.h.day.pilot.course.completed("scan"):
		return
	var choices := [_option("data", "Send reading")]
	if can_give:
		choices.append(_option("sample", "Hand in glass"))
	choices.append(_option("leave", "Keep both for now" if can_give and not desk._replay else "Another time"))
	var line := "Send Fenlo the saved reading."
	if desk._replay:
		line = "This is a practice sample. Your bag stays as it is."
	elif can_give:
		line = "No current. Send just the reading to keep the glass."
	elif not desk.h.day.pilot.course.completed("collect"):
		line = "No current. Send the reading and leave the glass here?"
	var opts := {"choices": choices, "camera": false}
	_bind(desk, "tray", null, opts)
	desk._stop_scan()
	if not desk.h.speech.begin("academy_day/lab/tray", Journal.t("Sample tray"), [Journal.t(line)], null, opts):
		cancel()


func _reply(answer: String, desk, token: Dictionary) -> void:
	if not _open or token.key != _ticket:
		return
	var ok := _valid(desk, token)
	cancel()
	if answer.is_empty() or not ok or answer not in token.offered:
		return
	var place: String = token.place
	if place == "tray":
		if answer in ["sample", "data"] and desk.active("lab") and desk._hit.get("id") == "tray":
			desk._queue(answer)
		return
	var prior: Callable = token.prior
	if not prior.is_valid():
		return
	prior.call(answer)
	if not desk._same() or not desk._at(place) or not desk._free():
		return
	var p = desk.h.day.pilot
	var c = p.course
	if not c.met(place):
		return
	if place == "academy":
		if answer == "water_route" and c.graduated:
			desk.h.day.set_destination("magic")
		return
	desk.room = place
	if answer in ["later", "leave"]:
		desk._quiet = place
		return
	desk._quiet = ""
	if answer == "demo":
		desk.demonstrate(place)
	elif answer == "flow_again" and place == "magic" and c.graduated and c.completed("release"):
		desk.water.practice = true
	elif answer == "rehearse" and place == "lab":
		desk.rehearse()
	elif place == "magic" and c.graduated and answer == "learn" and not c.completed("guide"):
		if not desk.h.day.note("guide", "magic", "lesson_accepted"):
			desk.tell("Couldn’t save. Try again here.")
	elif place == "magic" and c.graduated and answer == "bind_wand" and c.completed("release") \
			and not c.has_wand() and not p.gear.has_wand() and not p.gear.in_range():
		# One atomic operation. Pilot._supply creates the actual personal
		# ship-field-wand inside witness, even when all ordinary slots are full.
		if desk.h.day.note("wand", "magic", "wand_bound") and p.course.has_wand() and p.gear.has_wand():
			desk.cue("glass", desk.isle.bench.points.basin)
			desk.tell("Your wand is in your kit.")
		else:
			desk.tell("Couldn’t save. Try again here.")
