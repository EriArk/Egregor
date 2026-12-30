# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Map real scenes to movements in ship time. The receipt printer, doors
## and repeatable course drills never restart music. No per-frame searches.
const Site = preload("nearshore/site.gd")
const Opening = preload("nearshore/opening.gd")
const UPPER := Rect2(-50., -25., 59., 42.)
const ACTIVE := Rect2(4.2, 1.1, 47., 54.)
const FRONT := Rect2(-60., 34., 37., 39.)
const DECK := Site.Channel.BERTH

static func street(feet: Vector3) -> String:
	var p := Vector2(feet.x,feet.z)
	if ACTIVE.has_point(p) or (p.y >= 5. and p.y <= 16. and absf(p.x) < 5.1 and feet.y > 4.5):
		return "practice"
	if FRONT.has_point(p): return "yard"
	if UPPER.has_point(p): return "threshold"
	return "quay"


static func interior(feet: Vector3) -> float:
	if absf(feet.y-6.) > 2.5: return 0.
	# Distance to the real room slabs, fading on their open sides.
	var closest := 8.
	for id: String in ["reception","clinic","dorm","cafe","archive","academy","lab","magic"]:
		var delta := feet-Site.at(id)
		closest = minf(closest,maxf(absf(delta.x),absf(delta.z)))
	return 1.-smoothstep(3.72,6.23,closest)


static func sample(h, isle, normal: String, beds: Dictionary, score, aboard: bool) -> String:
	if h.paused and h.menu.page == "intro" and h.menu.cinema.active():
		var film = h.menu.cinema.film
		beds.clear()
		if not film.ready: return "settling"
		score.align_intro(film.elapsed)
		return "overture"
	if normal in ["alert","rift","tension"]: return normal
	if not isle or not isle.ready:
		# Inside a ship home the music is still the pilot's. An unreleased
		# hull on the cradle has its own mood before the first ascent.
		if aboard and normal == "cabin" and h.flight.berth == DECK and h.day.ready() \
				and not h.day.pilot.course.completed("undock"):
			return "yard"
		return normal
	var op = h.day.opening
	match op.mode:
		Opening.WATCH:
			beds.clear()
			if not op.roll.watch: return "settling"
			score.align_intro(op.roll.elapsed)
			return "overture"
		Opening.EDIT:
			beds.clear()
			return "mirror"
		Opening.CHUTE, Opening.BENCH:
			beds.erase("birds")
			beds.windscape = .027
			return "settling"
	var feet: Vector3 = isle.origin.to_local(h.walker.global_position)
	var wall := interior(feet)
	if beds.has("windscape"): beds.windscape *= lerpf(.72,.18,wall)
	if beds.has("birds"): beds.birds *= lerpf(.88,.23,wall)
	if op.mode == Opening.RISE: return "threshold"
	return street(feet)


static func speaking(h, isle) -> bool:
	if h.companion.voice.busy() or h.sound.soundings.playing(): return true
	var radio = h.flight.landing.radio
	if radio and (radio.pending or radio.player.playing): return true
	if h.paused and h.menu.page=="intro" and h.menu.cinema.active():
		return not h.menu.cinema.roll._cue.is_empty()
	if not isle or not isle.ready: return false
	return h.day.walk.speaking() or not h.day.opening.roll._cue.is_empty() or h.day.opening.mode == Opening.EXAM
