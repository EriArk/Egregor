# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Validate against the real fleet, party, timestamps, tender and reserved lot.
## No inference from previously visited pages or from available credits.
const Ship = preload("incident.gd")
const R = Ship.R
const TIMES := ["met", "depart", "lost", "decoded", "fix", "recorder", "evacuated",
	"landed", "tow", "docked", "received"]
const VALUES := ["version", "units", "step", "crew", "born", "lot", "kit", "returned", "change", "voyage"]
const Work = preload("../yard_work/proof.gd")


static func whole(n: Variant, bound: int) -> bool:
	return (n is int or n is float) and n >= 0 and n <= bound and n == int(n)


static func valid(v: Dictionary, market: Dictionary = {}) -> bool:
	var party: Variant = v.guest_parties.get(Ship.PARTY)
	if not v.has("siskin"): return party == null
	var b: Dictionary = v.siskin
	var s: Dictionary = v.ships[str(R.SISKIN)]
	if b.get("version") != 1 or not b.has("met") or not whole(b.get("units"), 4) or not whole(b.get("step"), 5): return false
	if b.get("crew") not in ["", "aboard", "service", "landed"]: return false
	for field in b:
		if field in TIMES:
			if not whole(b[field], v.now): return false
		elif field not in VALUES: return false
	if b.units > 0:
		if not whole(b.get("born"), b.met) or b.get("lot") != "lot-1-0-%d" % b.born: return false
		if not b.has("received"):
			var j: Dictionary = v.jobs.get("0", {})
			if s.job != "0" or j.get("owner") != R.SISKIN or j.born != b.born or j.units != b.units: return false
			if j.source != Ship.PIER or j.dest != Ship.YARD or j.good != 0 or j.has("lines"): return false
			if j.phase != ("aboard" if b.has("depart") else "claimed"): return false
	elif b.has("born") or b.has("received") or b.get("lot") != "mail-1-0-%d" % b.met: return false
	if (b.crew == "aboard") != (party != null): return false
	if party != null and (party.title != Ship.CREW or party.seats != Ship.SEATS or party.has("ticket")): return false
	if not Work.valid(v, b, s, Ship.YARD, market): return false
	var t: Dictionary = v.tenders[str(27)]
	if not b.has("lost"):
		if b.step != 0 or b.crew != "" or s.site != Ship.PIER or t.patient == R.SISKIN: return false
		for k in TIMES:
			if k not in ["met", "depart"] and b.has(k): return false
		if not b.has("depart"):
			return s.to == Ship.PIER and (s.phase in ["queue","service"] if b.units > 0 else s.phase == "idle")
		return b.depart >= b.met and s.to == Ship.YARD and s.start == b.depart and s.until == b.depart + Ship.FLIGHT \
			and s.until > v.now and s.phase == ("flight" if b.units > 0 else "post")
	if not b.has("depart") or b.depart < b.met or b.lost != b.depart + Ship.FLIGHT: return false
	for k in TIMES:
		if k not in ["met", "depart"] and b.has(k) and b[k] < b.lost: return false
	if b.step > 0 and not (b.has("fix") or b.has("decoded")): return false
	if b.has("recorder") and b.step < 4 and (not b.has("docked") or b.recorder < b.docked): return false
	if b.step >= 4 and not b.has("recorder"): return false
	if (b.crew != "") != b.has("evacuated") or (b.step == 5 and b.crew == ""): return false
	if b.step == 5 and b.evacuated < b.recorder: return false
	if b.crew in ["aboard","landed"] and b.step != 5: return false
	if b.crew == "service" and b.step < 5 and (not b.has("tow") or b.evacuated != b.tow or b.tow < b.lost + Ship.SEARCH): return false
	if (b.crew == "landed" or (b.crew == "service" and b.has("docked"))) != b.has("landed"): return false
	if b.has("landed") and b.landed < b.evacuated: return false
	if b.has("tow") and (not b.has("evacuated") or b.tow < b.evacuated): return false
	if b.has("docked") and (not b.has("tow") or b.docked != b.tow + Ship.TOW_TIME): return false
	if b.has("received") and (not b.has("docked") or b.received < b.docked): return false
	if b.has("returned"): return s.phase != "post"
	if s.site != Ship.YARD or s.to != Ship.YARD: return false
	if not b.has("docked"):
		if b.has("tow") and (b.tow + Ship.TOW_TIME <= v.now or t.phase != "return" or t.until != b.tow + Ship.TOW_TIME): return false
		return s.phase == "distress" and s.start == b.lost and (t.patient != R.SISKIN or t.to == Ship.YARD)
	if t.patient == R.SISKIN: return false
	if b.units == 0 or b.has("received"): return s.phase == "idle"
	return s.phase in ["queue", "service"]
