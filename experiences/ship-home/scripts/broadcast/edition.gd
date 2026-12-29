# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Stateless personal edition. The host supplies the CURRENT owner's rights
## on every read and again at click time. Never pass a saved access context.
const Sources = preload("sources.gd")
const Clips = preload("clipping.gd")
const Director = Sources.Director
const Log = preload("../frontier_log.gd")
const Trial = Log.Shifts.Trial
const Plan = Log.Plan
const PHASES := ["", "", "pledged", "working", "ready", "served"]
const PROJECTS := ["", "requested", "in_transit", "delivered", "sponsored", "open", "chartered"]


static func build(world: Variant, region: Variant, access: Variant, channel: Variant = "") -> Dictionary:
	if not channel is String or (channel != "" and channel not in Clips.CHANNELS):
		return {"cards": [], "reason": "channel"}
	var out := _read(world, region, access)
	if not out:
		return {"cards": [], "reason": "unavailable"}
	var cards := out.select(channel)
	return {"cards": cards, "at": out.now, "region": out.region,
			"reason": "quiet" if cards.is_empty() else ""}


# Return only a freshly constructed, read-only destination. An archived row
# can never supply a command, map address, lot id or journal key.
static func resolve(world: Variant, region: Variant, access: Variant, card: Variant, action: Variant) -> Dictionary:
	var denied := {"ok": false, "reason": "unavailable"}
	if not action is String or action not in ["map", "order", "journal"] or not card is Dictionary:
		return denied
	if not is_same(card.get("scope"), "pilot") or not card.get("id") is String or card.id.length() > 128:
		return denied
	if not card.get("revision") is String or card.revision.length() != 24:
		return denied
	var out := _read(world, region, access)
	if not out or not Director.whole(card.get("region"), out.region, out.region) or not out.recent(card.get("at")):
		return denied
	for row in out.rows:
		var fresh: Dictionary = row.card
		if fresh.id != card.id or fresh.revision != card.revision:
			continue
		for field in ["channel", "kind", "source", "time", "status"]:
			if not is_same(fresh[field], card.get(field)):
				return denied
		if not Director.whole(card.get("site"), fresh.site, fresh.site) or not row.targets.has(action):
			return denied
		if fresh.time == "event" and fresh.at != card.at:
			return denied
		return {"ok": true, "kind": action}.merged(row.targets[action])
	return {"ok": false, "reason": "changed"}


static func _read(world: Variant, region: Variant, access: Variant) -> Clips:
	if not access is Dictionary or not is_same(access.get("pilot"), true) or not world is Director:
		return null
	if not Director.whole(world.now, 0, Trial.FOREVER) or not Director.whole(region, 0, Log.Atlas.size() - 1):
		return null
	if region == Director.R.Optical.FRAGMENT:
		return null
	var out := Clips.new(int(region), world.now, access)
	if out.atlas:
		var plan: Variant = access.get("plan")
		var book: Variant = access.get("book")
		if not plan is Plan or not book is Log or plan.id != region:
			return null
		_frontier(out, book, plan)
	else:
		Sources.new().read(world, out, access)
	return out


# Only inspect the loaded plan's six fixed slots. Do not discover a site,
# enumerate the pilot's entire log, generate another Atlas or scan hidden echoes.
static func _frontier(out: Clips, book: Log, plan: Plan) -> void:
	var islands := {}
	var station := -1
	for slot in mini(plan.echoes.size(), Log.SLOTS.length()):
		var entry: Dictionary = plan.echoes[slot]
		if not is_same(entry.get("key"), Log.Plan.VERSION + str(plan.id) + "/" + Log.SLOTS[slot]):
			continue
		var id := Log.site(plan.id, slot)
		if slot == 0 and plan.settled and entry.get("kind") == "station":
			station = id
		if entry.get("kind") != "island":
			continue
		var state: Variant = book.sites.get(id, 0)
		if not Director.whole(state, 0, 8):
			continue
		if not plan.settled and state >= 4:
			var stage := "trade_post" if state == 8 else "camp"
			out.add("news", "settlement", id, "frontier.sites", stage,
					{"step": int(state)}, 62, "", -1, {"key": Log.key(id), "history": state == 8})
		if not ((plan.settled and entry.has("district")) or (not plan.settled and state == 8)):
			continue
		islands[id] = true
		var code: Variant = book.yards.records.get(id, 0)
		if not Director.whole(code, 0, 31):
			continue
		var phase := int(code) & Log.Yards.STAGE
		if phase >= PROJECTS.size() or (phase >= Log.Yards.DELIVERED and int(code) != phase):
			continue
		if phase > 0 and (phase >= Log.Yards.DELIVERED or book.yards.order == id):
			out.add("news", "project", id, "frontier.yards", PROJECTS[phase],
					{}, 70, "", -1, {"key": Log.Yards.key(id), "history": book.yards.running(id)})
		for counter in Trial.Needs.Roles.size():
			_shift(out, book, id, counter)
	if station >= 0:
		_harbour(out, book, station, islands)


static func _harbour(out: Clips, book: Log, station: int, islands: Dictionary) -> void:
	var row: Variant = book.berths.records.get(station)
	if not row is Array or row.size() != 3 or not Director.whole(row[2], 0, 3):
		return
	for index in 2:
		if not Director.whole(row[index], -1, Log.LIMIT - 1):
			return
	if row[0] == row[1] or (row[1] < 0 and row[2] != 0):
		return
	# A requested move does not replace the acknowledged regular service.
	for index in 2:
		var stop := int(row[index])
		var regular := index == 0
		if not islands.has(stop) or (regular and book.berths.linked(stop) != station):
			continue
		var status := "regular" if regular else "requested"
		var facts := {"destination": stop}
		if not regular:
			facts.lights = int(row[2])
		out.add("news", "harbour", station, "frontier.berths", status, facts, 82,
				status, -1, {"key": Log.Berths.key(station, regular), "history": regular})


static func _shift(out: Clips, book: Log, id: int, slot: int) -> void:
	var row: Variant = book.shifts.records.get(id * 3 + slot)
	if not row is Array or row.size() != 3 or not Director.whole(row[0], 1, Log.Shifts.MAX_SLIP):
		return
	if not Trial.valid(row[0]) or not Director.whole(row[1], -1, (out.now << 7) | 127) or not Director.whole(row[2], -1, out.now):
		return
	var stamp := Trial.stamp(row[0])
	if stamp > out.now or Trial.signed_off(row[0]) != (row[2] >= 0):
		return
	if row[1] >= 0 and (int(row[1]) >> 7) < stamp:
		return
	# Use the same read as the journal. A forecast is never a delivered batch.
	var order := book.shifts.offer(book, id, slot, out.now)
	if order.is_empty() or order.phase < Trial.PLEDGED or order.phase > Trial.SERVED:
		return
	var served: bool = order.phase == Trial.SERVED
	var facts := {"slot": slot, "need": int(order.need), "accepted": stamp}
	var status: String = PHASES[order.phase]
	if served:
		if not out.recent(order.delivered_at) or order.delivered_at < order.statement.when.y:
			return
		facts.supplied = int(order.statement.supplied)
	elif order.phase == Trial.WORKING and not order.here:
		status = "travelling"
	elif order.phase == Trial.READY:
		facts.produced = int(order.statement.produced)
	if order.archive_only and order.phase >= Trial.READY:
		status = "archived" if served else "expired"
		facts.erase("supplied")
	out.add("news" if served else "trade", "shift", id, "frontier.shifts", status,
			facts, 88, "%d/%d" % [slot, stamp], int(order.delivered_at),
			{"key": Log.Ticket.name_of(id, slot), "history": served})
