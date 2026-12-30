# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Additional rows for the existing on-foot book. All labels, focus and
## actions use its normal tour list and inspector, including disabled hints.
const Site = preload("stations.gd")
const Works = Site.Works
const Career = Works.Duty.Career
const JOBS := {
	"ore_sorted": ["Hopper rollers", "Open terminal 04 south of the press. Scan the press display. Leave reserved stock out when setting the sorter."],
	"order_milled": ["Set the die", "Scan the gallery’s centre pin, then the press display. Fit a die for one batch from samples or melted plates."],
	"shaft_secured": ["Crane supports", "Scan the gallery’s end pins, west first, then east. Set the guides for moving the carriage or lifting plates."],
	"plant_restarted": ["Hot restart", "Scan the park meter, open terminal 04, then scan the press. Keep it warm at idle or reuse heat on each stroke?"],
	"dock_drive": ["Dock drives", "Open terminal 04 south of the press. Scan the copper breaker by the west battery. Shore drive or carrier brakes?"],
	"load_repair": ["Feeder bypass", "Scan the meter, then the copper and teal breakers. Compare the loads. Which line gets the bypass, yard or tram?"],
	"plant_commissioned": ["Heat exchanger", "Scan the red valve on the west tower, then the load meter. We can heat the public baths or cool the press."],
	"grid_restored": ["Inverter pair", "Scan both battery displays, west to east, then the meter. Cut losses on charge or discharge?"]
}
const SETTINGS := {
	"idle": ["Coast between feeds", "Why spin empty rollers? Stop them between sample runs. Save 3 kW, even when the press is working with plates."],
	"feed": ["Match the feed", "Match roller speed to the sample hopper. Save 7 kW when making components from samples."],
	"stock": ["Component die", "One batch in 30 s instead of 60. Have provisions, samples and storage space ready. A crew on shift takes priority."],
	"plate": ["Plate die", "Order the casting separately. Once the mould is ready, assemble one batch in 30 s instead of 60. Crews go first."],
	"travel": ["Align the carriage", "Space the guides for a loaded carriage. Save 10 kW on batches made from samples."],
	"hoist": ["Brace the lift", "Brace the shaft against sideways movement. Save 16 kW while the press works a batch from plates."],
	"jacket": ["Seal the jacket", "Close the return loop to keep the jacket warm between shifts. Save 5 kW while the press is idle."],
	"return": ["Recirculate heat", "Use the heat left over from one stroke to preheat the next. Save 12 kW while the press runs."],
	"berth": ["Shore drive", "Tune the shore drive for your mooring. We save 6 kW for as long as your ship is tied up."],
	"air": ["Carrier brakes", "Feed braking energy back into the freight line. Each carrier in the air saves 3 kW."],
	"yard": ["Bridge the yard", "Switch the yard to the short feeder. Save 2 kW with the press idle and 8 kW when it’s running."],
	"rail": ["Bridge transit", "The short tram feeder saves 2 kW even at a standstill. Once the cars move, save up to 10 kW more."],
	"bath": ["Warm the baths", "Warm the public baths with return water from the desalination plant. Higher flow saves more, up to 9 kW."],
	"coolant": ["Cool the die", "Run the cold return through the press jacket. We save up to 17 kW while the press is working."],
	"charge": ["Day charging", "Charging efficiency rises from 92% to 96%. Same schedule, same reserve at dawn."],
	"draw": ["Night supply", "Discharge efficiency rises from 92% to 96%. The inverter limit, schedule and dawn reserve stay the same."]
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
			summary = t("A courier can take the hoist drum to the trade harbor workshop. Connect the crane pipes yourself.")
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
