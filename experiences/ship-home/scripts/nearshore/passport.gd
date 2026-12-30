# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The printed name and chosen outfit are part of this game, independent of
## the account provider. The public card projection is built separately.
const Outfit = preload("res://addons/avatar/items/pressure_outfit.gd")
const Look = preload("../arrival_look/adapter.gd")
const Catalog = preload("../armory/catalog.gd")
const FIELDS := ["name","callsign","appeared","uniform","favorites"]
const LIMIT := 24
var name := ""
var callsign := ""
var appeared := ""
var uniform := ""
var hook := ""
var favorites := []
# A saved draft may resume the editor but is never worn or shared.
var look := {}
var draft := {}

static func label(raw: String) -> String:
	var text := ""
	for c in raw.left(120):
		var n := c.unicode_at(0)
		if n < 32 or n in [60,62,91,93,0x061c,0xfeff] or n in range(127,160) \
				or n in range(0x200b,0x2010) or n in range(0x2028,0x202f) or n in range(0x2060,0x2070):
			continue
		if n != 32 or (not text.is_empty() and not text.ends_with(" ")):
			text += c
		if text.length() == LIMIT:
			break
	return text.strip_edges()

func snapshot() -> Dictionary:
	var dto := {"name":name,"callsign":callsign,"appeared":appeared,"uniform":uniform,
			"favorites":favorites.duplicate()}
	if hook != "": dto.hook = hook
	if not look.is_empty(): dto.look = look.duplicate()
	if not draft.is_empty(): dto.draft = draft.duplicate()
	return dto

func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.has_all(FIELDS):
		return false
	for key in data:
		if key not in FIELDS and key not in ["hook","look","draft"]:
			return false
	var appearance := Look.clean(data.get("look"))
	var sketch := Look.clean(data.get("draft"))
	if data.has("look") == appearance.is_empty() or data.has("draft") == sketch.is_empty() \
			or (not sketch.is_empty() and not appearance.is_empty()):
		return false
	if data.has("hook") and (not data.hook is String or data.hook not in Outfit.IDS):
		return false
	for key: String in ["name","callsign","appeared","uniform"]:
		if not data[key] is String or label(data[key]) != data[key]:
			return false
	if data.uniform != "" and data.uniform not in Outfit.IDS:
		return false
	var date: String = data.appeared
	if date.length() != 10 or date[4] != "-" or date[7] != "-" or not date.replace("-","").is_valid_int():
		return false
	if not data.favorites is Array or data.favorites.size() > Catalog.IDS.size():
		return false
	var seen := {}
	for sku in data.favorites:
		if not sku is String or sku == "hands" or sku not in Catalog.IDS or seen.has(sku):
			return false
		seen[sku] = true
	name = data.name
	callsign = data.callsign
	uniform = data.uniform
	hook = data.get("hook","")
	appeared = date
	look = appearance
	draft = sketch
	favorites = seen.keys()
	return true

func form(h, actor: String, revision: int) -> Dictionary:
	var spoken := name
	if spoken.is_empty():
		var display = h.get_node_or_null("/root/GameDisplay")
		if display:
			var meta: Dictionary = display.get_meta(&"boarding_call",{})
			if meta.get("key") == h.profile.sha256_text():
				spoken = label(str(meta.get("name","")))
	return {"owner":actor,"profile":h.profile,"revision":revision,"name":spoken,
			"callsign":callsign if callsign != "" else spoken,"appeared":appeared}
