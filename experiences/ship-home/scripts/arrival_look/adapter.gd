# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Egregore's save and wire value is a closed subset of AvatarAssets schema 3.
## Only the host may supply a local SDK resolution, an authorised wardrobe
## appearance or a flight kit. None of those is part of an editor draft.
const Presenter = preload("res://addons/avatar/avatar_presenter.gd")
const FlightSet = preload("res://addons/avatar/items/pressure_outfit.gd")
const Story = preload("../story_finish.gd")
const PERSON := ["hair", "eyes", "hairColor", "eyeColor", "skinColor"]
const START := {
	"schema": 3, "pack": "trainer-avatar-1", "hair": "swept", "eyes": "round",
	"top": "everyday-tee", "bottom": "denim-breeches", "socks": "ankle-socks",
	"shoes": "canvas-shoes", "headwear": "none", "hairColor": "#62402c",
	"eyeColor": "#98602d", "skinColor": "#f0c4a5", "shirtColor": "#a8c9bc",
	"shortsColor": "#536274", "socksColor": "#f4f0df", "shoesColor": "#f4eee6",
	"headwearColor": "#234f43"
}
const CLOTH := ["#ec9e8d", "#a8c9bc", "#aabddd", "#d4b5d6", "#f0d58d",
		"#f4eee6", "#f4f0df", "#234f43", "#efa58b"]
const CHOICES := {
	"hair": ["swept", "ponytail", "crop", "bob", "buns", "waves", "braid"],
	"eyes": ["round", "almond", "calm-base", "calm-feminine", "innocent-base",
			"innocent-feminine", "sly-base", "sly-feminine", "rogue-base", "rogue-feminine",
			"sleepy-base", "sleepy-feminine", "determined-base", "determined-feminine"],
	"top": ["everyday-tee", "sundress"],
	"hairColor": ["#302a2d", "#62402c", "#975743", "#d1ab68", "#e9dcd0", "#a35a69", "#64888c"],
	"skinColor": ["#f7d8bf", "#f0c4a5", "#d9ab86", "#ba8764", "#8c5e43", "#614132"],
	"eyeColor": ["#98602d", "#779486", "#547d9a", "#9794ae", "#bb8b47", "#6b6269"],
	"shirtColor": CLOTH, "socksColor": CLOTH,
	"shortsColor": ["#577c87", "#aebdd5", "#8d799f", "#b98e7c", "#536274",
			"#e0cba9", "#f4f0df", "#234f43", "#efa58b"],
	"shoesColor": ["#699598", "#a8c9bc", "#aabddd", "#d4b5d6", "#f0d58d",
			"#f4eee6", "#f4f0df", "#234f43", "#efa58b"]
}


static func starter() -> Dictionary:
	return START.duplicate()


static func _version(value: Variant, expected: int) -> bool:
	# JSON numbers arrive as floats. Never coerce a string, bool or fraction.
	return (value is int or value is float) and value == expected


static func clean(value: Variant) -> Dictionary:
	if not value is Dictionary or value.size() != START.size():
		return {}
	var result := starter()
	for key in value:
		if not key is String or not START.has(key):
			return {}
		var item: Variant = value[key]
		if key == "schema":
			if not _version(item, START.schema):
				return {}
		elif not item is String or item.length() > 32:
			return {}
		elif CHOICES.has(key):
			if item not in CHOICES[key]:
				return {}
			result[key] = item
		elif item != START[key]:
			return {}
	return result


static func _revision_ok(revision: String) -> bool:
	if revision.length() != 64:
		return false
	for character in revision:
		if character not in "0123456789abcdef":
			return false
	return true


## Pass the local manifest revision, never a peer's descriptor or path.
static func read_recipe(value: Variant, pack_revision: String) -> Dictionary:
	if not value is Dictionary or value.size() != 3 or not _revision_ok(pack_revision):
		return {}
	for key in value:
		if not key is String:
			return {}
	if not _version(value.get("schema"), 1) or not value.get("packRevision") is String \
			or value.packRevision != pack_revision or not value.has("appearance"):
		return {}
	return clean(value.appearance)


static func recipe(look: Variant, pack_revision: String) -> Dictionary:
	var person := clean(look)
	if person.is_empty() or not _revision_ok(pack_revision):
		return {}
	return {"schema": 1, "packRevision": pack_revision, "appearance": person}


## LOCAL resolution only. This optional second input is the host's already
## authorised SDK appearance. Like AvatarAssets::withClothes, retain all
## clothing slots and their dye channels. Only recipe() is for sharing.
static func local_recipe(look: Variant, pack_revision: String, approved_style: Dictionary) -> Dictionary:
	var request := recipe(look, pack_revision)
	if request.is_empty() or approved_style.is_empty():
		return request
	if not approved_style.has_all(START.keys()) or not approved_style.pack is String \
			or approved_style.pack != START.pack:
		return {}
	var equipment := _version(approved_style.schema, 4)
	if not equipment and not _version(approved_style.schema, 3):
		return {}
	if equipment != approved_style.has("equipment"):
		return {}
	var outfit := {}
	for key in approved_style:
		if not key is String or (not START.has(key) and key not in ["equipment", "gloves"]):
			return {}
		if key == "schema":
			outfit[key] = 4 if equipment else 3
		elif key in PERSON:
			outfit[key] = request.appearance[key]
		elif key == "equipment":
			if not approved_style[key] is Dictionary:
				return {}
			outfit[key] = approved_style[key].duplicate(true)
		elif approved_style[key] is String:
			outfit[key] = approved_style[key]
		else:
			return {}
	request.appearance = outfit
	return request


static func _matches(actual: Variant, expected: Dictionary) -> bool:
	if not actual is Dictionary or not _version(actual.get("schema"), expected.schema):
		return false
	# JSON returns a float even for a whole schema number. Normalise just
	# this number on a private copy before comparing every remaining field.
	var normal: Dictionary = actual.duplicate()
	normal.schema = expected.schema
	return normal == expected


## Call only with the matching LOCAL recipe_resolved result. The owner
## correlates its request tag and profile revision before calling. Build
## completely off-tree so the host can swap an already dressed actor.
## Ownership of a successful result passes to the caller (install or free).
static func apply(look: Variant, pack_revision: String, resolved: Dictionary,
		approved_style: Dictionary = {}, kit := "") -> Node3D:
	var expected := local_recipe(look, pack_revision, approved_style)
	var returned: Variant = resolved.get("recipe")
	if expected.is_empty() or (kit != "" and kit not in FlightSet.IDS) \
			or not returned is Dictionary or returned.size() != 3 \
			or not _version(returned.get("schema"), 1) or returned.get("packRevision") != pack_revision \
			or not _matches(returned.get("appearance"), expected.appearance) \
			or not _matches(resolved.get("appearance"), expected.appearance) \
			or resolved.get("pack") != START.pack or resolved.has("profile"):
		return null
	var model := Presenter.from_descriptor(resolved)
	if not model:
		return null
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1 or (rigs[0] as Skeleton3D).get_bone_count() != 54:
		model.free()
		return null
	Story.new().pilot(model)
	model.set_meta(&"story_pilot", true)
	if kit != "" and not FlightSet.dress(model, kit):
		model.free()
		return null
	return model
