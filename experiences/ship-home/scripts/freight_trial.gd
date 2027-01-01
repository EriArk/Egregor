# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Dispatch uses contact IDs. The scene's berth index 6, for example, is port 15.
const Deck = preload("school_deck/inspection.gd")
const Route = Deck.Route
const Yard = preload("keel_book/rules.gd")
const Identity = preload("pilot_deeds/identity.gd")
const CORRIDOR := [Route.HOME, Route.Channel.GATE, 0, 15]
enum { GENERAL, WAIT, RECOVER, OPEN, RETURNING }


# The yard can have a paid 84 trial whose helm is still dormant. Consult the
# accepted lesson prefix once per manifest, never a queued lesson or issue.
static func access(data: Dictionary, pilot, actor: String) -> int:
	if not data.has("nearshore"):
		return GENERAL if not pilot or pilot.course.graduated else WAIT
	var yard: Variant = data.nearshore
	if not pilot or pilot.actor != actor or not yard is Dictionary or yard.get("epoch") != Route.Channel.EPOCH \
			or yard.get("origin") != Route.HOME or yard.get("serial") != Yard.serial(actor) \
			or not is_same(yard.get("booked"), true):
		return WAIT
	if yard.get("stage") == "issued" and yard.get("owner") == "pilot":
		return GENERAL if pilot.course.graduated else WAIT
	if yard.get("stage") != "trial" or yard.get("owner") != "yard":
		return WAIT
	if not pilot.course.completed("helm"):
		return RECOVER
	if pilot.link and pilot.link.has_method("snapshot"):
		var head: Dictionary = pilot.link.snapshot().get("head", {})
		var ledger := {}
		for id: String in head.get("lessons", []):
			ledger[id] = true
		var active := Deck.Pilot.Plan.active(ledger, false)
		if not active.has("helm"):
			return RECOVER
		if active.has("dock"):
			return RETURNING
	return RETURNING if pilot.course.completed("dock") else OPEN


static func permits(access_level: int, action: String, port: int, target: int) -> bool:
	if access_level == GENERAL:
		return true
	if access_level == WAIT:
		return false
	match action:
		"take_helm":
			return target == port
		"depart":
			return target == port and (access_level == OPEN or (access_level == RETURNING and port != Route.HOME))
		"plot", "dock":
			return target == Route.HOME or (access_level == OPEN and port in CORRIDOR and target in CORRIDOR)
	return false


# A pre-helm trainee cannot have departed this yard. Keep the valid local
# apron through a late account report. As for a witnessed landing the
# actual dispatcher revision must still be reconciled, never forged.
static func on_apron(h, pilot, access_level: int) -> bool:
	if access_level not in [WAIT,RECOVER] or not pilot is Deck.Pilot or pilot.course.graduated \
			or pilot.course.completed("helm") or not h.outside or not Route.at_yard(h.flight):
		return false
	return h.store.berth == Route.BERTH and h.store.shore_berth in [-1,Route.BERTH] \
		and h.store.recall.is_empty() and not h.crew.bridge.guest and h.store.pilot == pilot \
		and h.store.model == h.flight.Fleet.HOME and h.flight.hull_type == h.store.model \
		and pilot.world == h.flight.avionics.world and pilot.active()

# A completed course on its own cannot place a ship. Only preserve a lock
# witnessed by this profile while the matching hull is still on its pad.
static func landed(h, pilot, access_level: int) -> bool:
	if access_level not in [RECOVER, RETURNING] or not pilot is Deck.Pilot \
			or not pilot.course.completed("dock") or pilot.course.witnessed("dock").is_empty() \
			or Identity.local(h).is_empty():
		return false
	var f = h.flight
	return h.store.berth == Route.BERTH and h.store.shore_berth in [-1,Route.BERTH] and h.store.recall.is_empty() \
		and h.store.model == f.Fleet.HOME and f.hull_type == h.store.model and Route.at_yard(f) \
		and Deck.order_matches(pilot, pilot.course.serial())
