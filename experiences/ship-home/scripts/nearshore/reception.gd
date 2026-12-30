# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the actor answering this particular conversation can create the
## pilot record. The OS name is a suggestion, never a second identity.
const Reply = preload("../conversations/name_reply.gd")
const Voices = preload("../academy_day/voices.gd")


static func writable(day, owner: String, slot: int, ward: int, officer: int) -> bool:
	if not day.ready() or not day.ashore() or day._ward != ward or day.opening.busy():
		return false
	var h = day.h
	var p = day.pilot
	if p.actor != owner or p.get_instance_id() != slot or not h.arrival_identity_resolved \
			or h.closing or h.transit_locked or h.riding or h.walker.seated or h.paused \
			or not p.course.available("register") or p.course.completed("register"):
		return false
	var isle = day.grounds()
	var orri: Node3D = day._cast.get("reception")
	if not isle or isle.get_instance_id() != ward or not is_instance_valid(orri) \
			or orri.get_instance_id() != officer or orri != isle.company.actor("reception") \
			or not orri.is_visible_in_tree() or orri.is_queued_for_deletion():
		return false
	var gap: Vector3 = h.walker.global_position - orri.global_position
	return absf(gap.y) < 1. and gap.length_squared() < day.TALK_RANGE * day.TALK_RANGE


static func submit(spoken: String, day, owner: String, slot: int, ward: int, officer: int) -> bool:
	if not writable(day,owner,slot,ward,officer) or day.h.suspended_for_focus \
			or not day.h.speech.visible or day.h.speech.actor != day._cast.reception \
			or not Reply.issue(spoken,day.h.profile).is_empty() or spoken.to_lower() == owner:
		return false
	# The first call sign can be edited separately at the room mirror.
	# confirm publishes the name, order reservation and registration together.
	if not day.pilot.confirm(spoken,spoken,"",false):
		return false
	day.refresh_guide()
	return true


static func prepare(day, chat: Dictionary) -> bool:
	var p = day.pilot
	var who: Node3D = day._cast.reception
	var slot: int = p.get_instance_id()
	var officer := who.get_instance_id()
	var ward: int = day._ward
	if not p.course.completed("register"):
		if not writable(day,p.actor,slot,ward,officer) or day.nearby() != day.PREFIX + "reception":
			return false
		var suggestion: String = p.card.form(day.h,p.actor,day._revision).name
		if suggestion.to_lower() == p.actor:
			suggestion = ""
		chat.options["alive"] = writable.bind(day,p.actor,slot,ward,officer)
		chat.options["name_reply"] = {"suggestion":suggestion,
				"submit":submit.bind(day,p.actor,slot,ward,officer),
				"memory":Voices._text(Voices.PEOPLE.reception.memory)}
	elif not p.course.completed("stabilize"):
		var info: Dictionary = Voices.PEOPLE.reception
		if not p.course.met("reception"):
			chat.pages = [Voices._text(info.doctor) % p.card.name,Voices._text(info.next)]
		chat.options["choices"] = [
			{"id":"clinic","title":Voices._text(info.later)},
			{"id":"ship","title":Voices._text(info.ship)},
		]
	return true

# The hand is offered after the player has heard where to go. Choosing to
# rest or closing the conversation leaves Ves beside the mat.
static func welcome(chat: Dictionary, phase: String) -> void:
	var lines: Dictionary = Voices.PEOPLE.portal
	var choices: Array = []
	var pages: Array[String] = []
	match phase:
		"":
			pages.append(Voices._text(lines.intro))
			choices.append({"id":"lost","title":Voices._text(lines.lost)})
		"lost","about","ready":
			if phase != "ready":
				pages.append(Voices._text(lines.recall if phase == "lost" else lines.island))
			pages.append(Voices._text(lines.home))
			choices.append({"id":"hand","title":Voices._text(lines.go)})
			if phase == "lost":
				choices.append({"id":"about","title":Voices._text(lines.about)})
	choices.append({"id":"wait","title":Voices._text(lines.wait)})
	chat.pages = pages
	chat.options.choices = choices


static func point(day, speaker: Node3D, place: String, phase: String) -> void:
	if not speaker.has_method(&"point_out"):
		return
	var isle = day.grounds()
	if not isle:
		return
	if place == "portal" and day.opening.waiting():
		if phase.is_empty():
			speaker.point_out(day.h.walker.global_position + Vector3.UP * .52,true)
		else:
			speaker.point_out(isle.origin.to_global(day.Site.frame("reception") * Vector3(day.AcademyWalls.DEPTH,1.6,0.)))
	elif place == "reception" and day.pilot.course.completed("register") and phase != "ship":
		if day.pilot.course.completed("allot"):
			if not day.pilot.remaining().is_empty():
				speaker.point_out(isle.origin.to_global(day.fixtures.focus("pass_tray")))
		elif not day.pilot.course.completed("stabilize"):
			speaker.point_out(isle.origin.to_global(day.fixtures.focus("reader")))
