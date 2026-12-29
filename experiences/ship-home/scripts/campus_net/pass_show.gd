# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short, cosmetic opt-in for people already on the same island.
## The card in the owner's hand and the roster at consent are both required.
## No player identity, text, private record, licence or input from the wire.
const Presentation = preload("../pilot_card/presentation.gd")
const Held = Presentation.Held
const Catalog = Held.Career.Catalog
const Ledger = Held.Career.Ledger
const V := 1
const LIFE := 4000

var _hand: WeakRef
var _audience := {}
var _cell := []
var _until := 0


# The digest only scopes an existing room. Peer authentication, ordering and
# host changes remain the responsibility of the normal shore channel.
static func group(net) -> String:
	if not net or net.members.size() < 2 or net.members.size() > 4:
		return ""
	var roster: Array = net.members.keys()
	roster.sort()
	return JSON.stringify([net.world, net.instance, net.generation, net.host, roster]).sha256_text().left(24)


static func encode(packet: Dictionary, roster: String) -> Array:
	if not Held.valid(packet) or roster.length() != 24:
		return []
	return [V, int(packet.form == "pilot"), int(packet.get("rank", -1)) + 1,
		Catalog.IDS.find(packet.get("title", "")) + 1, int(packet.get("stage", 0)), roster]


static func decode(cell: Variant, roster: String) -> Dictionary:
	if not cell is Array or cell.size() != 6 or not Ledger.whole(cell[0], V, V) \
			or not Ledger.whole(cell[1], 0, 1) or not Ledger.whole(cell[2], 0, Catalog.LETTERS.size()) \
			or not Ledger.whole(cell[3], 0, Catalog.IDS.size()) \
			or not Ledger.whole(cell[4], 0, Catalog.STEPS.size()) \
			or not cell[5] is String or roster.length() != 24 or cell[5] != roster:
		return {}
	var p := {"form": "pilot" if cell[1] else "temporary"}
	if cell[2]:
		p.rank = int(cell[2]) - 1
	if cell[3]:
		p.title = Catalog.IDS[int(cell[3]) - 1]
		p.stage = int(cell[4])
	elif cell[4]:
		return {}
	return p if Held.valid(p) else {}


func forget() -> void:
	_hand = null
	_audience = {}
	_cell = []
	_until = 0


func begin(hand: BoneAttachment3D, selected: Dictionary, here: Dictionary, packet: Dictionary) -> bool:
	forget()
	if selected.is_empty() or here != selected or not is_instance_valid(hand) or hand.is_queued_for_deletion():
		return false
	var cell := encode(packet, here.roster)
	if cell.is_empty():
		return false
	_hand = weakref(hand)
	_audience = here.duplicate(true)
	_cell = cell
	_until = Time.get_ticks_msec() + LIFE
	return true


func held() -> bool:
	return _hand != null


func capture(here: Dictionary, skeleton, packet: Dictionary) -> void:
	if not _hand:
		return
	var hand = _hand.get_ref()
	if not is_instance_valid(hand) or hand.is_queued_for_deletion() or not is_instance_valid(skeleton) \
			or hand.get_parent() != skeleton or Time.get_ticks_msec() >= _until or _audience != here:
		forget()
		return
	packet.badge = _cell.duplicate()


# Keep the observer's avatar, rig and appearance. A costume reload must bind
# the prop to the new hand, even if the same person is showing the same pass.
static func equip(actor: Dictionary, projection: Dictionary) -> String:
	var old = actor.get("shown_pass")
	if is_instance_valid(old) and not old.is_queued_for_deletion():
		if old.get_parent() == actor.rig and actor.get("shown_face", {}) == projection:
			return actor.shown_text
		old.hide()
		old.queue_free()
	if actor.has("shown_pass"):
		actor.erase("shown_pass")
		actor.erase("shown_face")
		actor.erase("shown_text")
	if projection.is_empty() or not actor.get("helm") or not actor.helm.bones.has("hand.R"):
		return ""
	var name: String = actor.rig.get_bone_name(actor.helm.bones["hand.R"])
	var attached := Held.attach(actor.rig, name, projection)
	if not attached:
		return ""
	actor.shown_pass = attached
	actor.shown_face = projection.duplicate()
	actor.shown_text = Presentation.visible_fields(projection)
	return actor.shown_text
