# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Extend Day's actual conversations. A ticket is consumed even on Back;
## delayed answers cannot act on a new pilot, booth, speaker or course.
const Journal = preload("journal.gd")
const Fenlo = preload("fenlo.gd")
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
		return p.course.completed("scan") and desk._at("lab")
	return _near_speaker(desk, token)


func _near_speaker(desk, token: Dictionary) -> bool:
	if not desk._at(token.place):
		return false
	var who: Node3D = token.who.get_ref()
	return is_instance_valid(who) and who.is_visible_in_tree() and not who.is_queued_for_deletion() \
			and desk.h.day._cast.get(token.place) == who \
			and who.global_position.distance_to(desk.h.walker.global_position) < 2.22


func dialogue(desk, id: String, chat: Dictionary, speaker: Node3D) -> void:
	if id not in ["lab", "magic", "academy"] or not is_instance_valid(speaker) or desk.h.day._cast.get(id) != speaker:
		return
	var p = desk.h.day.pilot
	var c = p.course
	var opts: Dictionary = chat.options
	var scanner := ""
	if id == "lab":
		scanner = Fenlo.scanner(p.gear)
		chat.pages = Fenlo.pages(p, scanner)
		if not c.completed("touchdown") or scanner == "loan":
			# A visit before the lesson must leave the introduction available.
			opts.erase("choices")
			opts.erase("done")
			return
	if not desk._bind() or not desk._at(id):
		return
	var choices: Array = opts.get("choices", []).duplicate(true)
	match id:
		"academy":
			# Ending a conversation must not implicitly open another window.
			if choices.is_empty():
				choices.append(_option("leave", "Another time"))
				choices.append(_option("open_atlas", "Open Atlas"))
			if c.graduated:
				choices.append(_option("water_route", "Where is Nevi?"))
		"lab":
			choices = []
			var handed_in: bool = c.completed("handoff")
			if scanner == "issue":
				choices.append(_option("scanner", "Take the field scanner"))
			elif scanner == "ready" or c.completed("scan"):
				choices.append(_option("practise", "Thanks, Fenlo!" if handed_in else "Let me try."))
			choices.append(_option("demo", "Can you show me the wire?"))
			if handed_in:
				choices.append(_option("rehearse", "Can I try the glass again?"))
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
					choices.append(_option("bind_wand", "I’ll take the wand."))
				else:
					choices.append(_option("practise", "Let me try."))
			if c.completed("release"):
				choices.append(_option("flow_again", "Let me try stopping it again."))
			choices.append(_option("demo", "Can I watch you do it?"))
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
		line = "Practice sample. Everything in your bag stays put."
	elif can_give:
		line = "No current. Send the reading alone and the glass stays with you."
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
	if place == "lab" and answer == "scanner":
		# Day may replace the course when recording the first meeting.
		# Check the live owner, post and equipment again after that write.
		if not c.completed("touchdown") or not _near_speaker(desk, token) or Fenlo.scanner(p.gear) != "issue":
			return
		if not p.issue_field("scanner", "lab"):
			desk.tell("Couldn’t save. Try again here.")
			return
		if desk.active("lab") and p == desk.h.day.pilot:
			desk.tell("Field scanner in your kit. Try the glass on the shared bench.")
			desk._equip("scanner", 1)
	elif answer == "demo":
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
