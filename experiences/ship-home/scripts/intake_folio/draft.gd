# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The authority for the actor and the revision stays with Home. Keep the
## local avatar key separate from the account and from all printable fields.
const Rules = preload("../keel_book/rules.gd")
const Passport = preload("../nearshore/passport.gd")
const LIMIT := Passport.LIMIT
static var _controls := RegEx.create_from_string("[\\p{Cc}\\p{Cf}\\p{Cs}\\p{Zl}\\p{Zp}]")
static var _edges := RegEx.create_from_string("^\\p{Zs}+|\\p{Zs}+$")
static var _visible := RegEx.create_from_string("[\\p{L}\\p{N}\\p{P}\\p{S}]")
var owner := ""
var revision := -1
var pilot := ""
var callsign := ""
var appeared := ""
var alias := false
var _walker
var _visual: Node3D
var _profile := ""
var _boarding_key := ""
var _model_key := ""
var _boarding := ""


static func trim(value: String) -> String:
	return _edges.sub(value, "", true)


static func valid(value: String) -> bool:
	# Passport.restore() insists on exact round trips, including brackets
	# and repeated spaces. Never submit a different string from the preview.
	return value.length() <= LIMIT and Passport.label(value) == value \
		and value == trim(value) and not _controls.search(value) \
		and _visible.search(value) != null


func _boarding_name(display: Node) -> String:
	if not is_instance_valid(display) or _profile.is_empty():
		return ""
	var call_data: Variant = display.get_meta(&"boarding_call", {})
	if call_data is Dictionary and call_data.get("key") == _boarding_key \
			and call_data.get("name") is String:
		return Passport.label(call_data.name)
	return ""


func read(walker, identity: Dictionary, display: Node = null, mirror := false) -> bool:
	if not is_instance_valid(walker) or not walker is Node or not walker.has_method("fitting_copy") \
			or walker.is_queued_for_deletion() or not is_instance_valid(walker.visual) \
			or walker.visual.is_queued_for_deletion():
		return false
	for key: String in ["owner", "profile", "name", "callsign", "appeared"]:
		if not identity.get(key) is String:
			return false
	owner = Rules.uuid(identity.owner)
	if owner.is_empty() or not identity.get("revision") is int or identity.revision < 0:
		return false
	revision = identity.revision
	_profile = identity.profile
	_model_key = walker.visual_key
	if _profile.is_empty() or _profile != walker.avatar_owner or _model_key.is_empty():
		return false
	_walker = walker
	_visual = walker.visual
	_boarding_key = _profile.sha256_text()
	_boarding = _boarding_name(display)
	# Passport.form prioritises an already registered in-game name. Consult
	# the boarding call only for a blank form, never overwrite that name.
	pilot = identity.name if identity.name != "" else _boarding
	# At reception a supplied name is a suggestion. The mirror keeps the
	# registered name and offers only the call sign as editable text.
	alias = not mirror
	callsign = identity.callsign
	appeared = identity.appeared
	if not appeared.is_empty() and (appeared.length() > 48 or _controls.search(appeared) \
			or appeared.to_lower().contains(owner) or appeared == _profile):
		return false
	return ((alias and pilot.is_empty()) or allowed(pilot)) and (callsign.is_empty() or allowed(callsign))


func allowed(value: String) -> bool:
	return valid(value) and value != _profile


func matches(identity: Dictionary) -> bool:
	return identity.get("owner") is String and Rules.uuid(identity.owner) == owner \
		and identity.get("profile") == _profile and identity.get("revision") is int \
		and identity.revision >= revision


func current(display: Node) -> bool:
	return is_instance_valid(_walker) and not _walker.is_queued_for_deletion() \
		and is_instance_valid(_visual) and not _visual.is_queued_for_deletion() \
		and _walker.avatar_owner == _profile and _walker.visual_key == _model_key \
		and _walker.visual == _visual and _boarding == _boarding_name(display)


func ready() -> bool:
	return allowed(pilot) and allowed(callsign)
