# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A departure identifies the people and their fare. A handover orders the
## issuer's results. The two numbers coincide on an ordinary ordered route.
const Duty = preload("../registry/duty.gd")


static func line(origin: int) -> String:
	return "line/%d" % origin


# CaptainRecord uses zero-based marks. The local contract ledger starts at 1
# and also sees returns to dispatch, for which there is no paid landing.
static func cursor(marks: Dictionary, origin: int) -> int:
	return int(marks.get(line(origin), -1)) + 1


# Capture the issuer's position at booking, never when presenting a receipt.
# A return advances only the personal book. Its number can run ahead of the
# timetable after an inversion. Keep that floor on the next reservation.
static func stamp(w, origin: int, slot: int) -> int:
	var paid := cursor(w.record.marks, origin)
	var career = Duty.current(w)
	if career:
		var last: Array = career.snapshot().clients.get(line(origin), [])
		if not last.is_empty() and last[2] in ["cancelled", "abandoned"] and last[0] > maxi(slot, paid):
			return int(last[0])
	return paid


static func next(marks: Dictionary, ticket: Dictionary) -> int:
	return 1 + maxi(ticket.slot, maxi(cursor(marks, ticket.origin), int(ticket.get("after", 0))))


# The live reservation witnessed the last paid handover. Only tickets still
# physically aboard when that mark advances can cross it. A stale copy cannot
# be presented again, even after both bounded receipt lists have rolled.
static func open(ticket: Dictionary, origin: int, marks: Dictionary) -> bool:
	var prior := cursor(marks, origin)
	if not ticket.has("after"):
		return ticket.slot >= prior
	var seen: Variant = ticket.after
	if not (seen is int or seen is float):
		return false
	# At most one contract per previous slot. Even if the newest was
	# closed first, all its earlier peers add at most slot - 1 results.
	return seen == prior or (seen > maxi(prior, int(ticket.slot)) and seen < 2 * ticket.slot and seen == int(seen))


static func aboard(w, id: String, ticket: Dictionary) -> bool:
	if id != "line-%d-%d" % [ticket.origin, ticket.slot] \
			or w.departures.get(str(int(ticket.origin)), -1) < ticket.slot \
			or not open(ticket, ticket.origin, w.record.marks):
		return false
	for row: Dictionary in w.deliveries:
		if row.id == id:
			return false
	for row: Dictionary in w.record.recent:
		if row.track == "passengers" and row.case == id:
			return false
	return true


# RegionDirector validates the table, receipts and record before this call,
# but the detailed cabin walk comes afterwards. Check types before indexing.
static func valid_book(v: Dictionary, parties: Dictionary, signed: Dictionary) -> bool:
	var record: Dictionary = v.get("record", {})
	var marks: Dictionary = record.get("marks", {})
	var receipts: Array = v.get("deliveries", [])
	var latest := {}
	var entries := {}
	for row: Dictionary in receipts:
		if row.id == signed.get("id") or (row.family == "passengers" and parties.has(row.id)):
			return false
		if row.family != "passengers" or not row.has("order"):
			continue
		var n: Variant = row.order
		var source := int(row.source)
		var key := "line-%d-" % source
		var slot := int(str(row.id).trim_prefix(key))
		if not (n is int or n is float) or n < 1 or n > row.at + 1 or n != int(n) \
				or slot < 0 or row.id != key + str(slot) or n <= slot \
				or n > cursor(marks, source) or n <= latest.get(source, 0):
			return false
		latest[source] = int(n)
		entries[row.id] = "%s/%d" % [line(source), int(n) - 1]
	for origin: int in latest:
		if latest[origin] != cursor(marks, origin):
			return false
	for row: Dictionary in record.get("recent", []):
		if row.track != "passengers" or not row.case.begins_with("line-"):
			continue
		if row.case == signed.get("id") or parties.has(row.case) or entries.get(row.case, row.id) != row.id:
			return false
	for party in parties.values():
		if not party is Dictionary or not party.get("ticket", {}) is Dictionary:
			return false
		var t: Dictionary = party.get("ticket", {})
		if t.is_empty():
			continue
		if not (t.get("origin") is int or t.get("origin") is float) \
				or not (t.get("slot") is int or t.get("slot") is float):
			return false
		if not open(t, int(t.origin), marks):
			return false
	return true


# Multiple historical parties can share a destination. Resolve a simultaneous
# handover oldest-first, independent of JSON dictionary iteration order.
static func queue(w, site: int) -> Array[String]:
	var ids: Array[String] = []
	for id: String in w.guest_parties:
		var t: Dictionary = w.guest_parties[id].get("ticket", {})
		if not t.is_empty() and t.dest == site and aboard(w, id, t):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var left: Dictionary = w.guest_parties[a].ticket
		var right: Dictionary = w.guest_parties[b].ticket
		return left.slot < right.slot if left.slot != right.slot else left.origin < right.origin)
	return ids


static func witnessed(record, receipt: Dictionary, prior: int) -> bool:
	var serial: int = receipt.get("order", 0)
	if serial <= prior or serial > cursor(record.marks, receipt.source):
		return false
	var key := "%s/%d" % [line(receipt.source), serial - 1]
	for row: Dictionary in record.recent:
		if row.id == key and row.case == receipt.id and row.track == "passengers" and row.actor == "owner" \
				and row.role == "pilot" and row.at == receipt.at and row.origin == receipt.source \
				and row.site == receipt.dest and row.units == receipt.units and row.outcome == receipt.outcome \
				and row.paid == receipt.get("paid", 0):
			return true
	return false


# Use the regular delivery for the financial receipt and keep its original
# proof. If a lower slot arrived second, reserve the next journal number
# first. CaptainRecord.delivery then ignores the already covered slot.
static func land(w, id: String, ticket: Dictionary, seats: int, status: String) -> void:
	var origin := int(ticket.origin)
	var dest := int(ticket.dest)
	var fee := int(ticket.get("fare", 0))
	var serial := next(w.record.marks, ticket)
	var remaining := []
	for key: String in w.guest_parties:
		var other: Dictionary = w.guest_parties[key].get("ticket", {})
		if key != id and other.get("origin") == origin and aboard(w, key, other):
			remaining.append(other)
	if serial > ticket.slot + 1:
		w.record.record(line(origin), serial - 1, "passengers", "pilot", id, origin, dest, seats, fee, w.now, status)
	w.record_delivery(id, "passengers", origin, dest, seats, status, fee)
	w.deliveries.back().order = serial
	for other: Dictionary in remaining:
		other.after = serial
