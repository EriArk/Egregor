# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Additional rows for the existing on-foot book. All labels, focus and
## actions use its normal tour list and inspector, including disabled hints.
const Site = preload("stations.gd")
const Works = Site.Works
const Career = Works.Duty.Career
const JOBS := {
	"ore_sorted": ["Hopper rollers", "Open terminal 04 south of the press. Scan the press display. Match the sorter to the free stock."],
	"order_milled": ["Set the die", "Scan the centre pin on the gallery, then the press display. Fit one die for a stock run or a plate casting."],
	"shaft_secured": ["Crane supports", "Scan both outer pins on the gallery. Set the guides for carriage travel or a heavy lift."],
	"plant_restarted": ["Hot restart", "Scan the park meter, open terminal 04 and scan the press. Choose where to keep the heat."],
	"dock_drive": ["Dock drives", "Open terminal 04 south of the press. Scan the copper breaker by the west bank. Tune the berth or the carriers."],
	"load_repair": ["Feeder bypass", "Scan the meter and the copper and teal breakers. Compare the two live loads before routing the bypass."],
	"plant_commissioned": ["Heat exchanger", "Scan the red valve on the west tower and the load meter. Route heat to the baths or cool the press."],
	"grid_restored": ["Inverter pair", "Scan the west and east battery displays, then the meter. Trim losses on charge or discharge."]
}
const SETTINGS := {
	"idle": ["Coast between feeds", "Stop the empty rollers between stock runs. Save 3 kW, including during plate casting."],
	"feed": ["Match the feed", "Synchronise the rollers with the sample hopper. Save 7 kW on stock runs."],
	"stock": ["Component die", "One stock run in 30 s instead of 60. The yard still needs both inputs and a free slot. Staffed shifts go first."],
	"plate": ["Plate die", "One plate run in 30 s instead of 60. Waits for a real mould. No order is placed. Staffed shifts go first."],
	"travel": ["Align the carriage", "Set the guide spacing for a loaded trolley. Save 10 kW during stock runs."],
	"hoist": ["Brace the lift", "Lock the shaft against side thrust. Save 16 kW during plate casting."],
	"jacket": ["Seal the jacket", "Close the return loop between shifts. Save 5 kW while the press is idle."],
	"return": ["Recirculate heat", "Preheat the next stroke with the last one. Save 12 kW while the press runs."],
	"berth": ["Shore drive", "Match the shore drive to the mooring. Save 6 kW while your ship is docked."],
	"air": ["Carrier brakes", "Recover braking energy on the freight line. Save 3 kW per airborne carrier."],
	"yard": ["Bridge the yard", "Bypass the long feeder. Save 2 kW at idle and 8 kW during production."],
	"rail": ["Bridge transit", "Use the short tram feeder. Save 2 kW plus up to 10 kW as cars move."],
	"bath": ["Warm the baths", "Preheat the public baths with the water plant return. Save up to 9 kW as flow rises."],
	"coolant": ["Cool the die", "Route the cold return through the press jacket. Save up to 17 kW during production."],
	"charge": ["Day charging", "Raise charging efficiency from 92% to 96%. Keep the protected storage schedule."],
	"draw": ["Night supply", "Raise discharge efficiency from 92% to 96%, within the inverter limit. Keep the protected storage schedule."]
}


static func t(source: String) -> String:
	return Site.t(source)


static func title(job: String) -> String:
	return t(JOBS[job][0])


static func mode_name(mode: String) -> String:
	return t(SETTINGS[mode][0])


static func reading(job: String, frame: Dictionary, live: Dictionary) -> String:
	match job:
		"ore_sorted": return Site.observation("intake", frame, live)
		"order_milled": return Site.line(frame)
		"shaft_secured", "plant_restarted":
			if live.cast:
				return t("Casting plates")
			return t("Feeding samples") if live.active else t("Press idle")
		"dock_drive": return t("Docked · airborne %d" if frame.docked else "Away · airborne %d") % frame.arrivals
		"load_repair": return t("Yard %d · transit %d kW") % [roundi(live.industry_kw), roundi(live.mobility_kw)]
		"plant_commissioned": return Site.observation("valve", frame, live)
		_: return t("Charge %.1f · draw %.1f kW") % [live.charge_kw, live.draw_kw]


static func _row(job: String, name: String, status: String, body: String, measure: String,
		verb: String, operation: String, ticket: Array, mode := "") -> Dictionary:
	return {"kind": "works", "key": "works/" + job + "/" + mode, "title": name,
			"symbol": "work" if Works.track(job) == "industry" else "tune",
			"status": status, "summary": body, "measure": measure, "verb": verb,
			"disabled": operation.is_empty(), "done": false,
			"order": {"job": job, "op": operation, "mode": mode, "ticket": ticket}}


static func _job(p, job: String, frame: Dictionary, live: Dictionary, ticket: Array) -> Dictionary:
	var works: Works = p.world.harbour_works
	var mode := works.selected(job)
	var track := Works.track(job)
	var level: int = Career.Catalog.WORK[track].keys().find(job)
	var stage := Career.stage_title(track, level)
	var status := stage if mode.is_empty() else t("Set · %s") % mode_name(mode)
	var summary := t(JOBS[job][1])
	var op := "trace"
	if not Works.allowed(p.career, job):
		op = ""
		status = t("Requires %s") % stage
		if job == "dock_drive":
			status = t("Control requires %s") % stage
			summary = t("Repair the crane at a trade harbor workshop. Bring the hoist drum and connect the pipes yourself.")
	elif Site.Outfit.personal(p.gear, Site.SCANNER).is_empty():
		op = ""
		status = t("Bring a working scanner.")
	var row := _row(job, title(job), status, summary, reading(job, frame, live),
			t("Start survey") if op != "" else t("Unavailable"), op, ticket)
	row.done = mode != ""
	return row


static func _option(works: Works, job: String, mode: String, frame: Dictionary, live: Dictionary,
		ticket: Array) -> Dictionary:
	var active := mode == works.selected(job)
	var status := t("Already set") if active else t("No charge")
	var measure := Site.line(frame)
	if job == Works.DIE:
		if not active:
			status = t("Replace the fitted die") if works.selected(job) != "" else t("One die · no charge")
	else:
		var next := works.preview(frame.raw, frame.docked, frame.arrivals, job, mode)
		var before := Works.Circuit.saved(frame.raw, live)
		var after := Works.Circuit.saved(frame.raw, next)
		measure = t("Saving %.1f → %.1f kW") % [before, after]
		if not active:
			status = t("Standby %.1f → %.1f kW") % [live.reserve_kw, next.reserve_kw]
	var row := _row(job, mode_name(mode), status, t(SETTINGS[mode][1]), measure,
			t("Already set") if active else t("Review setting"), "" if active else "set", ticket, mode)
	row.done = active
	return row


static func rows(survey, h, place: String) -> Array:
	var result := []
	var owner := Site.stamp(h)
	if owner.is_empty():
		return result
	var at := Site.console(h)
	if at == "" or place != ("utility" if at == "meter" else "forge"):
		return result
	var p = h.store.pilot
	var works: Works = p.world.harbour_works
	var frame := Site.read(h)
	if frame.is_empty():
		return result
	var live := Site.bus(works, frame)
	var ticket := [owner, h.day._revision, at, survey.serial, frame]
	if survey.job != "":
		var job: String = survey.job
		var ready: bool = survey.complete() and at == Site.finish(job)
		var notes: String = survey.notes()
		var status := t("Choose a setting below.") if ready else t("Next · %s") % Site.label(survey.target())
		if not ready:
			notes += ("\n" if notes != "" else "") + t("Follow the scanner arrow.")
		result.append(_row(job, title(job), status, notes, reading(job, frame, live),
				t("End survey"), "end", ticket))
		if ready and Works.allowed(p.career, job):
			for mode: String in Works.MODES[job]:
				result.append(_option(works, job, mode, frame, live, ticket))
		return result
	for job: String in JOBS:
		if (Works.track(job) == "industry") == (place == "forge"):
			result.append(_job(p, job, frame, live, ticket))
	return result
