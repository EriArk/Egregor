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
		"batch_verified": return M.t("Inspect and deliver at least two units from one producer.")
		"outlet_opened": return M.t("Open a repeat order. The buyer must use stock before reordering.")
		"shortage_relieved": return M.t("Choose two buyers and their shares. Clear a shortage from zero for full credit.")
		"exchange_restored": return M.t("Remove blocked output or supply an input. Check the next batch at the workshop.")
		"transfer_kept": return M.t("Meet the ferry within 180 s of arrival. Late pickup keeps the fee but costs 1 trust.")
		"special_cargo": return M.t("Deliver sealed canisters of 8 to one or two pumps.")
		"transfer_rerouted": return M.t("If a ferry leaves full, collect at origin or select another crossing.")
		"line_opened": return M.t("Set a reorder level. Make a second delivery after real consumption.")
		"line_restored": return M.t("Supply an empty pump. Check back after a hauler refuels and departs.")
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
		"reserved": return M.t("Reserved. Load here or cancel for free.")
		"waiting": return M.t("Waiting for spare space · departure in %d s") % maxi(0, Records.voyage(r).leave - w.now)
		"crossing": return M.t("Aboard the ferry · arrival in %d s") % maxi(0, Records.voyage(r).arrive - w.now)
		"quay":
			var left: int = Records.voyage(r).arrive + M.WINDOW - w.now
			return M.t("Pickup window · %d s left") % left if left >= 0 else M.t("Late pickup · fee protected · trust −1")
		"blocked": return M.t("Ferry full. The lot is still at the supplier.")
		"aboard": return M.t("Deliver in order or return the remainder to the supplier.")
		"audit":
			if r.done:
				return M.t("Result ready to verify.")
			return brief(r.job)
	return ""
