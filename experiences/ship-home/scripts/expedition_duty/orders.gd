# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Quotes belong to a live counter. Only Trip writes the grant, case seal and payment.
const Plan = preload("plan.gd")
const Duty = preload("../registry/duty.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const Copy = preload("text.gd")


static func at_lab(h) -> bool:
	if h.passage_site() != Plan.LAB:
		return false
	if h.outside:
		return h._station() == "field_office"
	var pc = h.computer
	return pc.terminal == Plan.LAB and pc.page in [pc.RESEARCH, pc.BOARD] and h.walker.seated and not h.flight.remote_helm


static func at_camp(h, w) -> bool:
	if not h.outside or h.passage_site() != w.Trip.ISLAND or not h.field_camp.at_desk(h):
		return false
	var camp = h.field_camp
	var group := Plan.team_id(w.expedition)
	if camp.crew != group or not camp.people or camp.people.get_child_count() != w.Trip.PEOPLE:
		return false
	for i in w.Trip.PEOPLE:
		var actor = camp.people.get_child(i)
		var expected: String = w.Service.member(group, w.Trip.TITLE, i).id
		if not actor.is_visible_in_tree() or actor.get_meta("traveller", "") != expected or expected != Plan.member(w.expedition, i):
			return false
	return true


# No account, character or name on a card. Object IDs expire on a session switch.
static func stamp(h) -> Array:
	var owner := Identity.local(h)
	return [] if owner.is_empty() else owner.slice(2)


static func quote(h, kind: String, choice: int) -> Dictionary:
	var w = h.flight.avionics.world
	var e: Dictionary = w.Trip.duty_offer(w, kind, choice)
	if e.is_empty():
		return {}
	return {"op": "take", "kind": kind, "choice": choice, "proposal": e, "team": Plan.team_id(e),
			"fee": w.Trip.reward(e), "grant": w.Trip.grant(e), "stamp": stamp(h)}


static func instruction(h, seat := -1) -> Dictionary:
	var w = h.flight.avionics.world
	var e: Dictionary = w.expedition
	if not e.has("duty") or not w.Trip.valid(e, w.now, w.guest_parties, w.passage):
		return {}
	var op := Plan.step(e)
	if op not in ["assign", "handoff", "seal", "file"]:
		return {}
	if (op == "assign" and seat not in [0, 1]) or (op != "assign" and seat != -1):
		return {}
	var target := seat if op == "assign" else Plan.receiver(e)
	if op == "seal":
		target = 1 - target
	return {"op": op, "seat": seat, "slot": e.slot, "duty": e.duty.duplicate(), "need": e.need,
			"samples": e.samples, "carrier": e.carrier, "archive": e.archive.duplicate(), "fee": w.Trip.reward(e),
			"to": Plan.member(e, target), "sample": Plan.KEYS[Plan.control(e)] if op == "seal" else e.duty.first,
			"stamp": stamp(h)}


static func _take_problem(h, w, shown: Dictionary) -> String:
	if not shown.get("kind") is String or not shown.get("choice") is int:
		return Copy.changed()
	var current := quote(h, shown.kind, shown.choice)
	if current.is_empty() or current != shown:
		return Copy.changed()
	if Duty.current(w) != h.store.pilot.career or not Duty.allows(w, current.kind):
		var reason := Duty.why(w, current.kind)
		return reason if reason != "" else Copy.changed()
	var old: Dictionary = w.expedition
	var slot: int = current.proposal.slot
	if not old.is_empty() and (old.phase != "done" or old.slot >= slot):
		return Copy.changed()
	if w.record.marks.get("field", -1) >= slot or w.guest_parties.has(current.team):
		return Copy.changed()
	# Mirror the real equipment socket test. Null rigs use the SDK fallback hand.
	var rig = h.walker.get("skeleton")
	if is_instance_valid(rig) and rig.find_bone(h.kit.Scanner.socket) < 0:
		return Copy.t("This avatar cannot hold the scanner.")
	var funding: String = w.Trip.funding_problem(w, current.kind)
	if funding != "":
		return funding
	if not can_park(w):
		return Copy.t("Check your ticket at Pier 03.")
	return ""


static func can_park(w) -> bool:
	var ticket: Dictionary = w.passage
	if ticket.is_empty():
		return true
	return w.Line.valid(ticket, w.now) and not w.Line.travelling(ticket) \
			and w.Line.itinerary(ticket)[w.Line.progress(ticket)] == Plan.LAB


static func problem(h, w, shown: Dictionary) -> String:
	if not h or stamp(h).is_empty() or h.flight.avionics.world != w or not h.store.recall.is_empty():
		return Copy.changed()
	var op: Variant = shown.get("op")
	if op == "take":
		var issue := _take_problem(h, w, shown)
		if issue != "":
			return issue
	else:
		if not shown.get("seat") is int or instruction(h, shown.seat) != shown:
			return Copy.changed()
		if w.record.marks.get("field", -1) >= w.expedition.slot:
			return Copy.changed()
	if op in ["take", "file"]:
		return "" if at_lab(h) else Copy.t("At Lantern, use the field office or your ship’s terminal.")
	return "" if at_camp(h, w) else Copy.t("Meet both researchers at the camp desk.")


# Contracts also reads the lab transition on either side of the same save.
static func can_report(h, w) -> bool:
	var e: Dictionary = w.expedition
	return e.get("phase") == "lab" and not stamp(h).is_empty() and at_lab(h) \
			and w.Trip.valid(e, w.now, w.guest_parties, w.passage)


static func same_report(w, old: Dictionary, done: Dictionary) -> bool:
	if old.get("field_fee") != done.get("field_fee"):
		return false
	if not old.has("duty") and not done.has("duty"):
		return true
	return old.get("phase") == "lab" and done.get("phase") == "done" \
			and old.has("duty") and done.has("duty") and old.duty == done.duty \
			and w.Trip.valid(old, w.now, w.guest_parties, w.passage) \
			and w.Trip.valid(done, w.now, w.guest_parties, w.passage)


static func authorized(h, w, shown: Dictionary, op: String) -> bool:
	return shown.get("op") == op and problem(h, w, shown).is_empty()


static func reading(h, index: int) -> bool:
	var w = h.flight.avionics.world
	var e: Dictionary = w.expedition
	var camp = h.field_camp
	if not camp.visible or e.get("phase") != "field" or index < 0 or index >= Plan.KEYS.size() or index >= camp.markers.size():
		return false
	var bit := 1 << index
	if not (Plan.open_samples(e) & bit) or int(e.samples) & bit:
		return false
	var target: Node3D = camp.markers[index]
	if not is_instance_valid(target) or h.walker.global_position.distance_to(target.global_position) > h.kit.RANGE:
		return false
	if e.has("duty") and (stamp(h).is_empty() or not h.outside or h.passage_site() != w.Trip.ISLAND \
			or not target.is_visible_in_tree() or target.get("key") != Plan.KEYS[index] \
			or not w.Trip.valid(e, w.now, w.guest_parties, w.passage)):
		return false
	e.samples = int(e.samples) | bit
	return true


static func commit(h, shown: Dictionary) -> String:
	var w = h.flight.avionics.world
	var issue := problem(h, w, shown)
	if issue != "":
		return issue
	var deed = h.Deeds.watch(h, "field")
	var before: Dictionary = w.snapshot()
	var shore: int = h.store.shore_berth
	var changed := false
	match shown.op:
		"take": changed = w.Trip.start_duty(w, shown, h)
		"assign":
			w.expedition.duty.receiver = shown.to
			changed = true
		"handoff":
			w.expedition.duty.handed = true
			changed = true
		"seal": changed = w.Trip.pack(w, h, shown)
		"file": changed = w.Trip.file(w, h, shown)
	if not changed:
		return Copy.changed()
	if not h.computer.save_order(-1, deed):
		h.store.shore_berth = shore
		w.restore(before)
		h.field_camp.sync(h)
		return h.store.error if h.store.error != "" else Copy.t("Save failed. Try again.")
	h.field_camp.sync(h)
	return Copy.hint(w.expedition)
