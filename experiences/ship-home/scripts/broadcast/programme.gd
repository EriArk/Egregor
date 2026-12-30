# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One viewer, one current clipping. No world, access dictionary or list of
## destinations survives a read. Only the host may opt a pilot into a desk.
const Edition = preload("edition.gd")
const Copy = preload("copy.gd")
const Chart = preload("chart.gd")
const Lang = Copy.Lang
const Director = Edition.Director
const SECONDS := 15

var channel := ""
var language := ""
var expanded := false
var index := -1
var count := 0
var row := {}
var bearing := Vector2.ZERO
var kind := ""
var ticket := 0
var frame := 0
var _pilot := ""
var _world_id := 0
var _region := -1
var _slot := -1
var _observed := -1
var _card := {}
var _reason := ""


func clear() -> void:
	if channel.is_empty():
		return
	_pilot = ""
	_world_id = 0
	channel = ""
	_region = -1
	language = ""
	_slot = -1
	_observed = -1
	_replace({}, {}, Vector2.ZERO, -1, 0, false, "")


func tune(pilot: String, choice: String) -> bool:
	if pilot.strip_edges().is_empty() or choice not in Edition.Clips.CHANNELS:
		clear()
		return false
	if pilot != _pilot or choice != channel:
		clear()
		_pilot = pilot
		channel = choice
	return true


# A different scope, term, language or set of actions invalidates even a
# held press. A newer observation time alone must not repeat a narration.
func _replace(card: Dictionary, text: Dictionary, direction: Vector2, position: int,
		total: int, detail: bool, reason: String) -> void:
	if _card.get("id") != card.get("id") or _card.get("revision") != card.get("revision") \
			or _card.get("actions") != card.get("actions") \
			or _reason != reason or expanded != detail or bearing != direction or text.get("reading") != row.get("reading"):
		ticket += 1
	if row != text or bearing != direction or index != position or count != total or expanded != detail \
			or kind != card.get("kind", ""):
		frame += 1
	_card = card
	kind = card.get("kind", "")
	row = text
	bearing = direction
	index = position
	count = total
	expanded = detail
	_reason = reason


func _empty(reason: String, detail: bool, total := 0) -> bool:
	var text := {"title": Copy.message(reason), "scope": Copy.t("Personal edition"),
			"channel": Copy.t("Egregore News" if channel == "news" else "Trade Network")}
	_replace({}, text, Vector2.ZERO, -1, total, detail, reason)
	return false


func _pick(cards: Array, slot: int, same_region: bool, detail: bool, step: int) -> int:
	var previous := -1
	if same_region and not _card.is_empty():
		for i in cards.size():
			if cards[i].id == _card.id:
				previous = i
				break
	if detail:
		if step != 0:
			if previous < 0:
				return 0 if step > 0 else cards.size() - 1
			return posmod(previous + signi(step), cards.size())
		# Do not silently swap an inspected order for a new one. A press to
		# expand also refers to the fact that was visible before that press.
		if same_region and (not _card.is_empty() or _reason == "changed"):
			if previous < 0 or cards[previous].revision != _card.revision:
				return -1
			return previous
	elif not expanded and slot == _slot and previous >= 0:
		return previous
	return slot % cards.size()


func present(pilot: String, world: Variant, region: int, access: Dictionary,
		detail := false, step := 0) -> bool:
	if channel.is_empty() or pilot != _pilot or not is_same(access.get("pilot"), true) or not world is Director:
		clear()
		return false
	if _world_id != 0 and _world_id != world.get_instance_id():
		clear()
		return false
	_world_id = world.get_instance_id()
	var same_region := region == _region
	_region = region
	var locale := Lang.current()
	if language != locale or world.now < _observed:
		language = locale
		ticket += 1
		_slot = -1
		_observed = -1
	var issue := Edition.build(world, region, access, channel)
	if issue.cards.is_empty():
		return _empty(issue.reason, detail)
	var slot := floori(issue.at / float(SECONDS))
	var pick := _pick(issue.cards, slot, same_region, detail, step)
	if pick < 0:
		return _empty("changed", detail, issue.cards.size())
	var card: Dictionary = issue.cards[pick]
	# Keep the original observation and its stamp together for a whole
	# slot. Still check the current edition on revocation or a phase change.
	if _slot == slot and detail == expanded \
			and _card.get("id") == card.id and _card.get("revision") == card.revision \
			and _card.get("actions") == card.actions and index == pick and count == issue.cards.size():
		return true
	_slot = slot
	_observed = issue.at
	var text := Copy.build(card, issue.at)
	if not text.ok:
		return _empty(text.reason, detail)
	_replace(card, text, Chart.route(card, access, issue.at), pick, issue.cards.size(), detail, "")
	return true


func caption() -> String:
	if _card.is_empty() or row.params.is_empty():
		return ""
	var params: Array = row.params
	match kind:
		"ferry": return params[1] if _card.status == "boarding" else params[2]
		"shortage": return params[0] + " · " + params[3]
		"unfilled", "freight": return params[1]
	return params[0]


func info() -> Dictionary:
	var actions: Dictionary = row.get("actions", {})
	return {"ticket": ticket, "channel": channel, "expanded": expanded, "reason": _reason,
			"index": index, "count": count, "action": row.get("action", ""), "actions": actions.duplicate()}


# A pull-only handoff to the local accessibility service. The deduplication
# key belongs to this pilot's session. It is never a caption or a command.
func reading(pilot: String) -> Dictionary:
	if _card.is_empty() or pilot != _pilot or Lang.current() != language:
		return {}
	var until := (_slot + 1) * SECONDS
	if _card.time == "event":
		until = mini(until, int(_card.at) + Edition.Clips.AGE + 1)
	for key: String in ["leave", "arrive", "due", "until"]:
		var boundary: int = _card.facts.get(key, 0)
		if boundary > _card.at:
			until = mini(until, boundary)
	var transcript := PackedStringArray([row.channel, row.scope, row.region, row.title, row.subtitle])
	transcript.append_array(PackedStringArray(row.params))
	transcript.append(row.stamp)
	return {"ticket": ticket, "id": _card.id, "revision": _card.revision, "locale": language,
			"source": "tv", "scope": "pilot", "channel": channel, "until": until,
			"caption": row.ticker, "text": row.reading, "stamp": row.stamp, "transcript": "\n".join(transcript)}


func resolve(pilot: String, world: Variant, region: int, access: Dictionary,
		action: String, pressed: int) -> Dictionary:
	var denied := {"ok": false, "reason": "unavailable"}
	if pilot != _pilot or not is_same(access.get("pilot"), true) or not world is Director \
			or _world_id != world.get_instance_id():
		clear()
		return denied
	if region != _region or Lang.current() != language:
		_empty("changed", expanded)
		return denied
	if _card.is_empty() or not expanded or pressed != ticket or not row.actions.has(action):
		return denied
	var link := Edition.resolve(world, region, access, _card, action)
	if not link.ok:
		_empty(link.reason, true)
	return link
