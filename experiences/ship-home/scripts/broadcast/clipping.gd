# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only scalar facts selected by a source may enter a bulletin.
## Never serialize the Director, the access context or a navigation command.
const Director = preload("../region_director.gd")
const Atlas = preload("../atlas_catalog.gd")
const AGE := Director.Service.SHIFT
const LIMIT := 6
const CHANNELS := ["news", "trade"]

var region: int
var now: int
var atlas: bool
var sector: int
var can_map: bool
var can_read: bool
var rows: Array[Dictionary] = []
var seen := {}


func _init(area: int, clock: int, access: Dictionary) -> void:
	region = area
	now = clock
	sector = Atlas.sector_id(area)
	atlas = sector < 0
	can_map = is_same(access.get("map"), true)
	can_read = is_same(access.get("journal"), true)


func recent(value: Variant) -> bool:
	return Director.whole(value, maxi(0, now - AGE), now)


# A state without a recorded start is observed now, never a dated change.
func add(channel: String, kind: String, site: int, source: String, status: String,
		facts: Dictionary, rank: int, serial := "", at := -1, link := {}) -> void:
	if at != -1 and not recent(at):
		return
	var id := "%s/%d/%d/%s" % [kind, region, site, serial]
	if seen.has(id):
		return
	seen[id] = true
	var targets := {}
	if can_map:
		var place := {"region": region}
		if atlas:
			place.slot = site % 6
		else:
			place.contact = site
		targets.map = place
	if not link.is_empty():
		if link.has("lot"):
			targets.order = link
		elif can_read:
			targets.journal = link
	var version := JSON.stringify([id, status, facts, at]).sha256_text().left(24)
	var card := {"id": id, "revision": version, "scope": "pilot", "channel": channel,
			"source": source, "kind": kind, "status": status, "region": region, "site": site,
			"time": "state" if at < 0 else "event", "at": now if at < 0 else at,
			"facts": facts, "actions": targets.keys()}
	rows.append({"card": card, "rank": rank, "targets": targets})


# A burst from one desk cannot bury the other desks. Resolve links against
# the full bounded candidate list even if another story just moved up.
func select(channel: String) -> Array[Dictionary]:
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.rank != b.rank:
			return a.rank > b.rank
		if a.card.at != b.card.at:
			return a.card.at > b.card.at
		return a.card.id < b.card.id)
	var counts := {"news": 0, "trade": 0}
	var kinds := {}
	var places := {}
	var out: Array[Dictionary] = []
	for item in rows:
		var card: Dictionary = item.card
		var desk := "%s/%d" % [card.channel, card.site]
		var topic := "%s/%s" % [card.channel, card.kind]
		if channel != "" and channel != card.channel:
			continue
		if counts[card.channel] >= LIMIT or kinds.get(topic, 0) >= 2 or places.get(desk, 0) >= 3:
			continue
		counts[card.channel] += 1
		kinds[topic] = kinds.get(topic, 0) + 1
		places[desk] = places.get(desk, 0) + 1
		out.append(card)
	return out
