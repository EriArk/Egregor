# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Cosmetic fields of the existing visitor detail. The visit and its owner
## always come from WorldSession, never from the name or the appearance.
const Look = preload("../arrival_look/adapter.gd")
const Draft = preload("../intake_folio/draft.gd")
const FlightSet = Look.FlightSet
const BASE := ["schema", "pack", "shirtColor", "shortsColor"] + Look.PERSON
const DRESSED := BASE + ["top", "bottom", "socks", "shoes", "headwear"]
static var _preset := RegEx.create_from_string("^[a-zA-Z0-9_-]{1,32}\\z")
static var _colour := RegEx.create_from_string("^#[a-fA-F0-9]{6}\\z")


static func spoken(value: Variant) -> String:
	if not value is String or value.is_empty() or value.length() > Draft.LIMIT or not Draft.valid(value):
		return ""
	return value


static func revision(descriptor: Dictionary) -> String:
	var recipe: Variant = descriptor.get("recipe")
	if not recipe is Dictionary or not Look._version(recipe.get("schema"), 1):
		return ""
	var value: Variant = recipe.get("packRevision")
	return value if value is String and Look._revision_ok(value) else ""


static func _shape(style: Dictionary) -> bool:
	# Preserve the old channel's compact preset hints. Full recipes must
	# match an SDK schema and may never carry a fourth-schema inventory.
	if not style.has("schema"):
		return not style.has("pack")
	if Look._version(style.schema, 1):
		return style.size() == BASE.size() and style.has_all(BASE)
	if Look._version(style.schema, 2):
		return style.size() == DRESSED.size() and style.has_all(DRESSED)
	return Look._version(style.schema, 3) and style.has_all(Look.START.keys()) \
		and style.size() == Look.START.size() + int(style.has("gloves"))


# Older SDK styles include more clothing and dye choices than the portal.
# Keep their flat public fields. The local SDK checks the actual presets
# and manifest. Never relay equipment IDs, descriptors or arbitrary keys.
static func public_recipe(recipe: Variant) -> bool:
	if not recipe is Dictionary:
		return false
	if recipe.is_empty():
		return true
	if recipe.size() != 3 or not Look._version(recipe.get("schema"), 1) \
			or not recipe.get("packRevision") is String or not Look._revision_ok(recipe.packRevision) \
			or not recipe.get("appearance") is Dictionary or recipe.appearance.is_empty() \
			or not _shape(recipe.appearance):
		return false
	for key in recipe.appearance:
		if not key is String or (not Look.START.has(key) and key not in ["gloves", "variant"]):
			return false
		var value: Variant = recipe.appearance[key]
		if key == "schema":
			continue
		elif not value is String or value.length() > 32:
			return false
		elif key == "pack":
			if value != Look.START.pack:
				return false
		elif key.ends_with("Color"):
			if not _colour.search(value):
				return false
		elif not _preset.search(value):
			return false
	return JSON.stringify(recipe).to_utf8_buffer().size() <= 2048


# Only the first arrival owns this hold. Fitting at a mirror and replaying
# the introduction from the menu both leave the live walker in the world.
static func before_arrival(h) -> bool:
	var walker = h.get("walker")
	var held = walker.get("before_arrival") if walker != null else null
	if held:
		return true
	var day = h.get("day")
	var opening = day.get("opening") if day != null else null
	if not opening is Object or not opening.has_method("previewing"):
		return false
	# chosen() releases the model before the first running gate frame.
	# Pose-only clients have no walker hold or physical arrival clock.
	return opening.previewing() or (held != null and opening.mode == opening.CHUTE and opening._age <= 0.)


static func local(h, net, share: bool, guest: bool) -> Dictionary:
	var result := {"recipe": {}}
	if not share or h.closing or h.profile == "" or net.account == "" \
			or h.avatar_client.dispatch_player != net.account \
			or (h.avatar_client.profile_id != "" and h.avatar_client.profile_id != h.profile) \
			or before_arrival(h):
		return result
	var pilot = h.day.pilot
	if pilot != h.store.get("pilot"):
		return result
	var sdk: Dictionary = h.fitting.live_descriptor
	if sdk.get("profile", h.profile) != h.profile:
		return result
	var look: Variant = null
	var kit: String = h.fitting.equipped_set
	if pilot:
		if pilot.profile != h.profile or pilot.actor != net.account:
			return result
		# A passenger keeps their own read-only pilot aboard another ship.
		# Day.ready() intentionally forbids writes while visiting.
		if guest:
			if h.day.Pilot.identity(h.avatar_client, h.profile) != pilot.actor:
				return result
		elif not h.day.ready():
			return result
		if pilot.course.completed("register"):
			var name := spoken(pilot.card.name)
			if name != "" and name != Draft.Passport.label(h.profile) and name != Draft.Passport.label(pilot.actor):
				result.name = name
		look = pilot.card.get("look")
		if not pilot.course.completed("uniform_claim") or kit != pilot.card.uniform:
			kit = ""
	if look == null or (look is Dictionary and look.is_empty()):
		var original: Variant = sdk.get("recipe")
		if public_recipe(original):
			result.recipe = original.duplicate(true)
	else:
		# A malformed personal look must never expose the account outfit.
		# Even when dressed locally, only Look.recipe may leave this game.
		result.recipe = Look.recipe(look, revision(sdk))
	if kit in FlightSet.IDS:
		result.kit = kit
	return result


# Both descriptors are local. Only the response to the outstanding SDK
# request can supply model files. A submitted recipe cannot name a file.
static func model(recipe: Dictionary, live: Dictionary, resolved: Dictionary, kit: String) -> Node3D:
	if resolved.has("profile") or recipe.is_empty() or not public_recipe(recipe):
		return null
	var installed := revision(live)
	if installed == "":
		installed = revision(resolved)
	if installed == "" or installed != recipe.packRevision:
		return null
	var look := Look.read_recipe(recipe, installed)
	if not look.is_empty():
		return Look.apply(look, installed, resolved, {}, kit)
	# A genuine SDK outfit may be outside the portal palette. It still
	# has to resolve as exactly the requested public recipe.
	if resolved.get("recipe") != recipe or resolved.get("appearance", recipe.appearance) != recipe.appearance:
		return null
	var body := Look.Presenter.from_descriptor(resolved)
	if body and kit != "" and not FlightSet.dress(body, kit):
		body.free()
		return null
	return body
