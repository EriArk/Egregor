# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Plain data for the shared lesson card. The cockpit keeps its own instruments,
## input bindings, landing errors and authority over the active course.
const Route = preload("route.gd")
const Lesson = preload("../academy_day/guide.gd")
const Orders = preload("../helm_orders.gd")
const L = preload("../game_language.gd")
const THRUST := 3.0
const BRAKE := 1.0


static func t(source: String) -> String:
	return L.t(source, "school-flight")


static func _key(ship, action: String) -> String:
	if action.is_empty() or action == "retry":
		return ""
	var p = ship.prompts
	if action == "stand":
		return Orders.stand(ship.instruments)
	if action in ["lift", "sink", "thrust", "brake"]:
		if p.gamepad:
			match action:
				"lift": return "LS ↑"
				"sink": return "LS ↓"
				"thrust": return p.trigger(true)
				"brake": return ship.instruments._pilot_button(JOY_BUTTON_RIGHT_SHOULDER)
		if p.touch:
			return ""
		var index: int = {"lift": 8, "sink": 9, "thrust": 12, "brake": 13}[action]
		if p.bindings:
			return p.bindings.caption(1, index)
		return {"lift": "R", "sink": "C", "thrust": "]", "brake": "Tab"}[action]
	return ship.instruments.shortcut(action)


static func _step(id: String, action: String, hint := "", mistake := "") -> Dictionary:
	var notes: Array = Lesson.NOTES[id]
	return {"id": id, "action": action, "hint": hint if hint else Lesson.text(notes[0]),
		"explanation": Lesson.text(notes[1]), "mistake": mistake}


static func _final(f) -> Dictionary:
	var pad = f.landing
	if pad.stage == pad.CAPTURE:
		return _step("dock", "", t("Contact. Let the clamps close."))
	if pad.traffic.waiting:
		return _step("land", "", pad.t("Holding for traffic"))
	if pad.method == "manual":
		var correction: String = pad.hold
		if correction.is_empty():
			correction = pad._contact_error(f)
		if not correction.is_empty():
			return _step("land", "brake" if correction == "Brake before contact" else "",
				pad.t(correction), t("Line up all four feet before descending."))
		return _step("land", "sink", pad.t("Descend gently"))
	if pad.method == "auto":
		return _step("land", "", t("Hands off during auto-landing."), t("Steering or braking cancels it."))
	return _step("land", "", t("Release the controls to resume guidance."))


static func _shortage(f, plan: Dictionary) -> Dictionary:
	var a = f.avionics
	if not plan.possible:
		return _step("fuel", "stand", t("Check both drives below deck."), t("This route exceeds tank capacity."))
	var station := Route.refuge(f)
	if station < 0:
		return _step("fuel", "stand", t("Use the splitter below deck."))
	if f.mode == f.Mode.BERTH and f.Regions.BERTH_CONTACT[f.berth] == station:
		return _step("fuel", "", t("Services · refuel before launch."), t("Empty wallet and low fuel? Try a dock shift."))
	var note := t("Thrusters reach a local station on empty. Boost uses engine charge.")
	if f.mode == f.Mode.BERTH:
		return _step("fuel", "land", t("Launch for %s.") % a.CATALOG[station].name, note)
	if f.autopilot.destination == station:
		return _step("fuel", "", t("Approaching %s.") % a.CATALOG[station].name, note)
	if f.guiding_to_pad() and a.target == station and a.permit != station:
		return _step("fuel", "land", t("Request a pad at %s.") % a.CATALOG[station].name, note)
	if f.landing.offer(f) and a.target == station:
		return _step("fuel", "land", t("Dock at %s.") % a.CATALOG[station].name, note)
	return _step("fuel", "chart", t("Fly on autopilot to %s.") % a.CATALOG[station].name, note)


static func _next(f, day, plan: Dictionary, picked: int) -> Dictionary:
	var a = f.avionics
	var id: int = plan.contact
	var name: String = a.CATALOG[id].name
	var local_leg: bool = id == Route.HOME and a.sector == Route.SECTOR
	var selected: bool = Route.selected(f) == id
	var here := Route.at_yard(f)
	if f.mode == f.Mode.LANDING:
		if f.landing.site == Route.BERTH:
			return _final(f)
		return _step("approach", "", f.landing.status(f), t("Only pad 33 is the yard."))
	if f.mode == f.Mode.DEPARTING:
		return _step("undock", "", t("Wait until clear of the pad."))
	if a.transit > 0.0:
		return _step("transit", "", t("Crossing to %s.") % a.SECTORS[a.route])
	if a.charge > 0.0:
		return _step("transit", "", t("Charging for %s.") % a.SECTORS[a.route],
			t("Use Jump again to cancel before fuel is spent."))
	if here and day.completed("dock") and day.completed("assist") and _skills_done(day):
		if day.ready_to_graduate():
			return _step("graduate", "stand", t("Return to Brin at the yard."))
		var remaining: Dictionary = day.current()
		return _step(remaining.id, "stand", remaining.hint)
	if f.mode == f.Mode.BERTH:
		var blocker: String = f.launch_blocker()
		if not blocker.is_empty():
			return _step("start", "systems", Orders.feedback(blocker))
		if not plan.enough and (not here or not local_leg or not day.completed("cruise")):
			return _shortage(f, plan)
		if not local_leg and (not selected or (not day.completed("fuel") and picked != id)):
			return _step("fuel", "chart", t("Atlas → %s") % name, t("Keep fuel for the flight back to the yard."))
		if local_leg and here:
			return _step("start", "land", t("Launch for a local retry."), t("The crossing already counts."))
		return _step("start", "land", t("Launch · fuel %.1f / %d needed") % [a.fuel, plan.need])
	if a.deployed:
		return _step("cruise", "arms", f.landing.t("Stow hardpoints"))
	var nearby := Route.local_recovery(f, plan)
	if not a.enabled[0] or (not a.enabled[4] and not nearby):
		return _step("start", "systems", Orders.feedback("Power thrusters" if not a.enabled[0] else "Power shift drive"))
	if local_leg and selected and f.in_approach(Route.BERTH) and not f.autopilot.active():
		if f.landing.busy(f, f.landing_point(Route.BERTH)):
			return _step("approach", "brake", f.landing.t("Pad occupied. Hold clear and call again."))
		if a.cruise or f.velocity.length() > 2.5:
			return _step("approach", "brake", t("Slow to 2.5 m/s over the pad."))
		if f.landing.offer(f) and (nearby or not day.completed("dock") or _skills_done(day)):
			return _step("assist" if not day.completed("assist") else "approach", "land",
				t("Pad 33 · choose a landing mode."), t("Manual · within 8 m, height up to 9 m."))
	if nearby:
		if not selected:
			return _step("heading", "chart", t("Atlas → %s") % name)
		return _step("approach", "", t("Use thrusters to reach pad 33."), t("Boost draws on the engine charge."))
	if not plan.enough:
		return _shortage(f, plan)
	if f.autopilot.active():
		if f.autopilot.destination != id:
			return _step("heading", "land", t("Take the helm for %s.") % name)
		return _step("approach" if local_leg else "transit", "", t("Heading for %s.") % name,
			t("Steer or brake to take over."))
	if not local_leg and not selected:
		return _step("heading", "chart", t("Atlas → %s") % name, t("No need to dock at Lantern."))
	if a.mass_locked() and (not local_leg or (day.completed("undock") and not _skills_done(day))):
		return _step("heading", "lift", t("Climb out of the mass shadow."), t("Rise first to clear the rooftops."))
	if day.completed("undock") and not day.completed("thrust"):
		return _step("thrust", "thrust", t("Accelerate past %d m/s.") % int(THRUST))
	if day.completed("undock") and not day.completed("brake"):
		if f.velocity.length() < BRAKE:
			return _step("brake", "thrust", t("Build speed before braking."))
		return _step("brake", "brake", t("Brake while moving."), t("Coasting alone does not use the brake."))
	if not selected or (picked != id and (not day.completed("heading") or not day.completed("fuel"))):
		return _step("heading", "chart", t("Atlas → %s") % name)
	if not local_leg:
		var issue: String = a.blocker("jump")
		if issue.is_empty():
			return _step("transit", "jump", t("Jump to %s.") % a.SECTORS[a.route])
		if f.guidance.simple and f.guidance.action(f) == "Autopilot":
			return _step("heading", "land", t("Let autopilot line up."), Orders.feedback(issue))
		return _step("heading", "", Orders.feedback(issue), t("Choose autopilot in the drive checklist."))
	if day.completed("undock") and not day.completed("cruise"):
		if not a.cruise:
			return _step("cruise", "cruise", t("Engage cruise in clear space."))
		return _step("cruise", "thrust", t("Apply thrust in cruise."), t("Boost draws on the engine charge."))
	if day.completed("undock") and (not day.completed("heading") or not day.completed("fuel")):
		return _step("heading", "thrust", t("Follow the pad marker."))
	if f.guidance.simple and f.guidance.action(f) == "Autopilot":
		return _step("approach", "land", t("Autopilot → %s") % name)
	return _step("approach", "systems", t("Fly to %s.") % name, t("Choose autopilot in the drive checklist."))


static func _skills_done(day) -> bool:
	return day.completed("thrust") and day.completed("brake") and day.completed("cruise") \
		and day.completed("heading") and day.completed("fuel")


static func card(ship, day, failed: String, picked: int) -> Dictionary:
	var f = ship.flight
	if f.expedition.away() or f.expedition.pending >= 0 or f.avionics.raid.pulling:
		return {}
	var plan := Route.quote(f, Route.next_contact(f, day))
	if plan.is_empty():
		return {}
	var row: Dictionary
	if not failed.is_empty():
		row = _step(failed, "retry", t("Save failed. Retry in Training."))
	else:
		row = _next(f, day, plan, picked)
	row["plan"] = plan
	row["key"] = _key(ship, row.action)
	row["progress"] = day.progress()
	return row
