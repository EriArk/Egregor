# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short enough to fit the existing Local / TradePanel detail sheet.
const M = preload("market.gd")
const Records = preload("records.gd")


static func title(job: String) -> String:
	match job:
		"batch_verified": return M.t("Inspect a bulk lot")
		"outlet_opened": return M.t("Supply a new market")
		"shortage_relieved": return M.t("Split a scarce lot")
		"exchange_restored": return M.t("Restart a workshop")
		"transfer_kept": return M.t("Meet a ferry")
		"special_cargo": return M.t("Fuel circuit")
		"transfer_rerouted": return M.t("Divert a shipment")
		"line_opened": return M.t("Set up a supply line")
		"line_restored": return M.t("Restart a fuel line")
	return M.t("Supply office")


static func brief(job: String) -> String:
	match job:
		"batch_verified": return M.t("Inspect the lot. Deliver at least two units from one producer to a buyer in this sector.")
		"outlet_opened": return M.t("Make the first delivery. The buyer can order again once they’ve used some of that stock.")
		"shortage_relieved": return M.t("Deliver to both buyers. Cover one buyer’s entire shortage. Their stock must be zero at signing and on arrival.")
		"exchange_restored": return M.t("Clear space by hauling finished goods out, or bring the missing input. Verify the next batch at the workshop.")
		"transfer_kept": return M.t("Collect within 180 s of the ferry’s arrival. Late pickup earns the same fee but costs 1 trust.")
		"special_cargo": return M.t("Each sealed canister holds 8 units of fuel. Deliver them to one pump or split the load between two.")
		"transfer_rerouted": return M.t("No room on the ferry? Take the lot yourself from the supplier or book another crossing.")
		"line_opened": return M.t("Set the reorder level. Deliver again when the buyer has drawn stock down to that level or lower.")
		"line_restored": return M.t("Supply an empty pump. Once a hauler refuels there and takes off, go back to verify it.")
	return ""


static func action(op: String) -> String:
	match op:
		"sign": return M.t("Sign order")
		"load": return M.t("Load lot")
		"cancel": return M.t("Cancel reservation")
		"return": return M.t("Return remainder")
		"retry": return M.t("Next sailing")
		"redirect": return M.t("Change ferry")
		"express": return M.t("Carry directly")
		"pickup": return M.t("Collect from quay")
		"deliver": return M.t("Deliver lot")
		"close": return M.t("Verify result")
		"waive": return M.t("Close without credit")
		"route": return M.t("Mark destination")
		"refresh": return M.t("Refresh")
	return M.t("Review")


static func product(good: int) -> String:
	return [M.t("Provisions"), M.t("Components"), M.t("Samples"), M.t("Fuel canisters")][good]


static func name_at(w, site: int) -> String:
	return w.R.CONTACTS[site].name


static func header(w, site: int) -> String:
	var book = M.Duty.current(w)
	var trust: int = book.trust(M.issuer(w, site))
	return M.t("Trust %d · Limit %d · Balance %d cr") % [trust, M.limit(trust), w.captain_credits]


static func path(w, r: Dictionary) -> String:
	var points := [name_at(w, r.source)]
	if r.line >= 0 and not r.get("direct", false):
		points.append(name_at(w, M.Line.other(r.source, r.line)))
	for stop: Dictionary in r.stops:
		points.append(name_at(w, stop.dest))
	return " → ".join(points)


static func invoice(w, r: Dictionary) -> String:
	var lines := [path(w, r)]
	for i in r.stops.size():
		var stop: Dictionary = r.stops[i]
		var info := M.t("%s ×%d · goods %d + fee %d cr") % [product(r.good), stop.units,
				stop.units * r.price, stop.units * stop.fee]
		lines.append(("✓ " if i < r.get("step", 0) else "") + info)
	if r.line >= 0 and not r.get("direct", false):
		var run := Records.voyage(r)
		lines.append(M.t("%s #%d · pickup by %d s") % [M.Line.NAMES[r.line], r.leg, run.arrive + M.WINDOW])
	if r.job == "line_opened":
		lines.append(M.t("Reorder at %d") % r.threshold)
	if r.mill >= 0:
		lines.append(M.t("Workshop · %s") % name_at(w, r.mill))
	return "\n".join(lines)


static func state(w, r: Dictionary) -> String:
	match r.phase:
		"reserved": return M.t("We’ve set the lot aside. Load it here or cancel at no cost.")
		"waiting": return M.t("Waiting for room on the ferry · Sails in %d s") % maxi(0, Records.voyage(r).leave - w.now)
		"crossing": return M.t("Aboard the ferry · arrival in %d s") % maxi(0, Records.voyage(r).arrive - w.now)
		"quay":
			var left: int = Records.voyage(r).arrive + M.WINDOW - w.now
			return M.t("Pickup window · %d s left") % left if left >= 0 else M.t("Late pickup · Same fee · Trust −1")
		"blocked": return M.t("No room on the ferry. Your lot stayed with the supplier.")
		"aboard": return M.t("Follow the stops in order. You can take any undelivered cargo back to the supplier.")
		"audit":
			if r.done:
				return M.t("The work’s done. Verify the result on site.")
			return brief(r.job)
	return ""
