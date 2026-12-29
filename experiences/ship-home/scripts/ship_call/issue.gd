# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The yard's act is the event. The inbox never issues a hull or signs a lesson.
const Identity = preload("../pilot_deeds/identity.gd")
const Channel = preload("../nearshore/channel.gd")
const Passport = preload("../nearshore/passport.gd")
const Fleet = preload("../fleet.gd")
const SOURCE := "radio-scanner"
const DAY := 86400
const FORMAT := 2

var _session := 0
var _ledger := 0
var _owner := ""
var _serial := ""
var _at := -1

static func owner_key(pilot) -> String:
	if not pilot:
		return ""
	# The same SDK profile can be reopened for a different verified player.
	return JSON.stringify([Channel.EPOCH, pilot.profile, pilot.actor]).sha256_text()

func matches(h, reader: String, owner: String) -> bool:
	if owner.is_empty() or reader.is_empty() or reader != h.profile or h.crew.seat != 0 or h.crew.bridge.guest \
			or h.flight.remote_helm or not h.store.pilot:
		return false
	var pilot = h.store.pilot
	if not pilot.course.graduated or pilot.career.rank < 0 or Identity.local(h).is_empty():
		return false
	var feed = h.computer.captain_freight
	if feed.has_flight and (feed.transit.following or feed.transit.control == "remote"):
		return false
	if h.store.model not in Fleet.MODELS or h.flight.hull_type != h.store.model \
			or not Fleet.owned(h.store, Fleet.HOME):
		return false
	var ledger = pilot.world.keel
	# set_guest() changes permission without replacing the book. A cached
	# serial must not survive loss of access to the fund's private report.
	if ledger._guest:
		return false
	# The fund is replaced transactionally. Re-read the full report on a new
	# binding / book, never on every lamp, companion and HUD poll.
	if _session == pilot.get_instance_id() and _ledger == ledger.get_instance_id():
		return owner == _owner
	var order: Dictionary = ledger.display(pilot.actor)
	var act: Dictionary = order.get("act", {})
	if order.get("stage") != "issued" or order.get("owner") != "pilot" \
			or order.get("issued") != true or act.get("player_id") != pilot.actor \
			or act.get("origin") != Channel.HOME or act.get("serial") != pilot.course.serial():
		return false
	_owner = owner_key(pilot)
	_serial = act.serial
	_at = int(act.tick)
	_session = pilot.get_instance_id()
	_ledger = ledger.get_instance_id()
	return owner == _owner

func owns(record: Dictionary) -> bool:
	return record.get("owner") == _owner and record.get("serial") == _serial

func original(call_sign: String) -> Dictionary:
	if _owner.is_empty() or call_sign.is_empty() or Passport.label(call_sign) != call_sign:
		return {}
	var received := int(Time.get_unix_time_from_system())
	return {"version": FORMAT, "owner": _owner, "serial": _serial, "at": _at,
		"source": SOURCE, "hull": Fleet.HOME, "origin": Channel.HOME, "berth": Channel.BERTH,
		"call": call_sign, "received": received, "sent": received + DAY,
		"phase": "signal", "heard": false, "announced": false}

static func valid(data: Variant, pilot) -> bool:
	if not pilot or not data is Dictionary or data.get("version") != FORMAT \
			or data.get("source") != SOURCE or data.get("owner") != owner_key(pilot) \
			or data.get("serial") != pilot.course.serial() or data.get("hull") != Fleet.HOME \
			or data.get("origin") != Channel.HOME or data.get("berth") != Channel.BERTH:
		return false
	if not data.get("received") is int or data.received < 1 or data.received > 253402214399 \
			or not data.get("sent") is int or data.sent != data.received + DAY \
			or not data.get("at") is int or data.at < 0:
		return false
	if not data.get("call") is String or data.call.is_empty() or Passport.label(data.call) != data.call:
		return false
	if not data.get("heard") is bool or not data.get("announced") is bool:
		return false
	match data.get("phase"):
		"signal": return not data.heard
		"active", "complete": return data.heard
		"later", "free": return true
	return false
