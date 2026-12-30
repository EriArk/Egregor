# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the service and its saved head have receipt order. Course.summary()
## is a set in syllabus order and must never be used as a wire history.
const Plan = preload("../academy_day/syllabus.gd")

static func read(events: Variant, issued: Variant) -> Dictionary:
	if not issued is bool or not events is Array or events.size() > Plan.STEPS.size():
		return {}
	var ledger := {}
	var prior := {}
	var active := {}
	var old_prefix := true
	var signed := false
	var legacy_issue := false
	if issued:
		for gate: String in Plan.NEW_FACTS:
			if gate not in events:
				legacy_issue = true
	for id: Variant in events:
		if not id is String or not Plan.STEPS.has(id) or ledger.has(id):
			return {}
		# A pre-tray badge already covered the whole kit. Neither a late
		# allotment nor a single claim can turn it into another delivery.
		if id in Plan.TRAY and ledger.has("badge"):
			return {}
		if id in Plan.AFTER_84:
			# An issued server history has both new gates or is entirely
			# pre-migration. A merged local snapshot is not a wire history.
			if legacy_issue:
				return {}
			old_prefix = false
		# Issue has no lesson ID. A later signature cannot authorize an
		# earlier magic lesson, or insert implicit markers during training.
		if not signed and Plan.group(id) == "magic":
			if not issued or not Plan.valid_ledger(ledger, true, prior):
				return {}
			signed = true
			active = Plan.active(ledger, true)
		if signed and Plan.group(id) == "required":
			return {}
		var historical := not Plan.missing(id, active, signed).is_empty()
		if historical and (not old_prefix or not Plan.previous_event(id, ledger, signed)):
			return {}
		ledger[id] = true
		if historical:
			# Only a receipt unique to the previous rules establishes a
			# historical prefix. Later results retain their own provenance.
			prior = ledger.duplicate()
			if legacy_issue and not signed:
				# Once the old signature is explained, a later elective may
				# be current even if the player never visited the magic room.
				var open := Plan.active(ledger, true)
				if Plan.eligible(open):
					signed = true
					active = open
					continue
		if prior.is_empty():
			active[id] = true
		elif not historical or id == "badge":
			# An old badge opens the kit immediately. The four implicit
			# credits can coexist with any number of dormant lessons.
			active = Plan.active(ledger, signed)
	if not Plan.valid_ledger(ledger, issued, prior):
		return {}
	return {"ledger": ledger, "prior": prior}

# A sealed batch must be possible in its entirety under one set of rules.
# The previous rules are only for recognizing an old local intent on load.
static func permits(head: Dictionary, order: Dictionary, previous := false) -> bool:
	var issued: bool = head.rank >= 0
	var ledger := {}
	for id: String in head.lessons:
		if previous and id in Plan.AFTER_84:
			return false
		ledger[id] = true
	if order.action == "issue":
		if issued:
			return false
		return Plan.valid_ledger(ledger, true, ledger) if previous else Plan.eligible(Plan.active(ledger, false))
	for id: Variant in order.events:
		if not id is String or not Plan.STEPS.has(id) or ledger.has(id):
			return false
		if id in Plan.TRAY and ledger.has("badge"):
			return false
		if previous:
			if not Plan.previous_event(id, ledger, issued):
				return false
		elif (issued and Plan.group(id) == "required") or not Plan.missing(id, Plan.active(ledger, issued), issued).is_empty():
			return false
		ledger[id] = true
	return true
