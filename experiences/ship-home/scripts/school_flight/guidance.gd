# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Plain data for the shared lesson card. The cockpit keeps its own instruments,
## input bindings, landing errors and authority over the active course.
const Route = preload("route.gd")
const Ports = preload("../school_map/words.gd")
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
		# The shared key cap localises Hold. Orders.stand is the full
		# sentence for the instrument panel and does not fit on a key.
		if p.gamepad:
			return "Hold "+ship.instruments._pilot_button(JOY_BUTTON_A)
		return "" if p.touch else "Esc"
	if action == "course":
		return ship.instruments.shortcut("land")
	if action in ["steer", "centre"]:
		if p.gamepad:
			if action == "centre":
				return "LS ↔"
			return "RS" if ship.flight.guidance.simple else ship.instruments._pilot_button(JOY_BUTTON_LEFT_SHOULDER) + " + RS"
		if p.touch:
			return ""
		if action == "steer" and ship.get("desktop_input"):
			return L.t("Mouse", "controls")
		var axis := 2 if action == "steer" else 6
		if p.bindings:
			return p.bindings.caption(1, axis) + " / " + p.bindings.caption(1, axis + 1)
		return "A / D" if action == "steer" else "Z / X"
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
		return _step("dock", "", t("Touchdown. Wait for the clamps."))
	if pad.traffic.waiting:
		return _step("land", "", pad.t("Holding for traffic"))
	if pad.method == "manual":
		var correction: String = pad.hold
		if correction.is_empty():
			correction = pad._contact_error(f)
		if not correction.is_empty():
			var key: String = {"Brake before contact":"brake", "Align the nose":"steer",
				"Centre over the pad":"centre"}.get(correction, "")
			return _step("land", key, pad.t(correction), t("Line up all four feet before descending."))
		return _step("land", "sink", pad.t("Descend gently"))
	if pad.method == "auto":
		return _step("land", "", t("Hands off during auto-landing."), t("Steering or braking cancels it."))
	return _step("land", "", t("Let go of the controls to resume the approach."))


static func _shortage(f, plan: Dictionary) -> Dictionary:
	var a = f.avionics
	if plan.shift > a.TANK:
		return _step("fuel", "stand", t("Check both drives below deck."), t("This route exceeds tank capacity."))
	var station := Route.refuge(f)
	if station < 0:
		return _step("fuel", "stand", t("Use the splitter below deck."))
	if f.mode == f.Mode.BERTH and f.Regions.BERTH_CONTACT[f.berth] == station:
		return _step("fuel", "", t("The shipyard covers fuel at stations."), t("Save failed. Open Start to retry."))
	var name := Ports.port_name(station)
	var note := t("Even on empty, thrusters can get you to a local station. Boost runs on engine charge.")
	if f.mode == f.Mode.BERTH:
		return _step("fuel", "land", t("Launch for %s.") % name, note)
	if f.autopilot.destination == station:
		return _step("fuel", "", t("Approaching %s.") % name, note)
	if f.guiding_to_pad() and a.target == station and a.permit != station:
		return _step("fuel", "land", t("Request a pad at %s.") % name, note)
	if f.landing.offer(f) and a.target == station:
		return _step("fuel", "land", t("Dock at %s.") % name, note)
	return _step("fuel", "chart", t("Fly on autopilot to %s.") % name, note)


static func _plot(f, id: int, direct: bool, note := "") -> Dictionary:
	var a = f.avionics
	var name := Ports.port_name(id)
	# Offer the school shortcut at the default gate, or to re-accept this
	# exact course after a reload. A custom marker, another trip and active
	# contact actions retain their normal controls.
	# Lantern presets Echo Orchard after a stop. Offer a deliberate course
	# home here too. Never plot it without the pilot's own helm action.
	var returning: bool = id == Route.HOME and a.sector == Route.LANTERN
	var initial: bool = a.route < 0 and (a.target == a.Regions.GATE_CONTACT[a.sector] \
		or (returning and f.berth >= 0 and f.berth < a.Regions.BERTH_CONTACT.size() \
			and f.autopilot.service_port(f,a.Regions.BERTH_CONTACT[f.berth]) and a.target == a.dock_target(f.berth)))
	if direct and (initial or Route.on_course(f, id)) and f.autopilot.mark_sector < 0 \
			and not a.itinerary.active() and a.incoming <= 0 and f.guidance.contact_intent(f).is_empty() \
			and not f.landing.offer(f):
		var row := _step("heading", "course", t("Set course for %s.") % name, note)
		row["contact"] = id
		return row
	return _step("heading", "chart", t("Atlas → %s") % name, note)


static func _launch(f, day, plan: Dictionary) -> Dictionary:
	var a = f.avionics
	var here := Route.at_yard(f)
	if here and day.completed("dock"):
		return _step("graduate", "stand", t("Return to Brin at the yard."))
	if not Route.allowed_leg(f, day):
		return _plot(f, plan.contact, false)
	var blocker: String = f.launch_blocker()
	if not blocker.is_empty():
		var action := "land" if not a.world.devices.missing_power().is_empty() else "systems"
		return _step("start", action, Orders.feedback(blocker))
	if a.drive_output() <= 0.0:
		return _step("start", "stand", t("Check both drives below deck."))
	if not plan.can_shift:
		return _shortage(f, plan)
	if plan.jumps > 0 and not a.enabled[4]:
		return _step("start", "systems", Orders.feedback("Power shift drive"))
	var mode: String = f.landing.t("Assisted" if f.assisted else "Manual")
	var note := t("No need to repeat the crossing.") if here and day.completed("transit") \
			else t("Keep fuel for the flight back to the yard.")
	return _step("start", "land", t("Launch · %.1f fuel · %s · return to 33") % [a.fuel, mode], note)


static func _next(f, day, plan: Dictionary, picked: int, direct := false) -> Dictionary:
	var a = f.avionics
	var id: int = plan.contact
	if a.sector == Route.LANTERN and Route.on_course(f, Route.selected(f)):
		id = Route.selected(f)
	var local_leg: bool = id == Route.HOME and a.sector == Route.SECTOR
	var selected := Route.on_course(f, id)
	var name := Ports.port_name(id)
	if f.mode == f.Mode.LANDING:
		if f.landing.site == Route.BERTH:
			return _final(f)
		return _step("approach", "", f.landing.status(f), t("For the trial, dock on pad 33."))
	if f.mode == f.Mode.DEPARTING:
		return _step("undock", "", t("Wait until the ship clears the pad."))
	if a.transit > 0.0:
		return _step("transit", "", t("Crossing to %s.") % Ports.name_of(a.SECTORS[a.route]))
	if a.charge > 0.0:
		return _step("transit", "", t("Charging for %s.") % Ports.name_of(a.SECTORS[a.route]),
			t("Use Jump again to cancel before fuel is spent."))
	if f.mode == f.Mode.BERTH:
		return _launch(f, day, plan)
	if a.deployed:
		return _step("heading", "arms", f.landing.t("Stow hardpoints"))
	if not a.enabled[0] or (plan.jumps > 0 and not a.enabled[4]):
		return _step("start", "systems", Orders.feedback("Power thrusters" if not a.enabled[0] else "Power shift drive"))
	if a.drive_output() <= 0.0:
		return _step("start", "stand", t("Check both drives below deck."))
	var speed_due: bool = day.completed("undock") and (not day.completed("thrust") or not day.completed("brake"))
	if local_leg and selected and f.in_approach(Route.BERTH) and not f.autopilot.active():
		if f.landing.busy(f, f.landing_point(Route.BERTH)):
			return _step("approach", "brake", f.landing.t("Pad occupied. Hold clear and call again."))
		# Only manual landing needs the tighter speed and height window.
		# Both assisted modes own their braking and levelling.
		if f.landing.offer(f):
			return _step("approach", "land", t("Pad 33 · choose how to land."), t("Manual · within 8 m, height up to 9 m."))
	if not plan.can_shift:
		return _shortage(f, plan)
	if f.autopilot.active():
		if f.autopilot.destination != id or (picked != id and not day.completed("transit")):
			return _step("heading", "land", t("Take the helm for %s.") % name)
		return _step("approach" if local_leg else "transit", "", t("Heading for %s.") % name,
			t("Steer or brake to take over."))
	if a.mass_locked() and (not local_leg or speed_due):
		return _step("undock" if speed_due else "heading", "lift", t("Climb out of the mass shadow."),
			t("Rise first to clear the rooftops."))
	if speed_due:
		if not day.completed("thrust"):
			return _step("thrust", "thrust", t("Reach at least %d m/s.") % int(THRUST))
		if f.velocity.length() < BRAKE:
			return _step("brake", "thrust", t("Reach 1 m/s before braking."))
		return _step("brake", "brake", t("Brake while moving."), t("A drop in speed is enough."))
	# A pilot can accept an early selection by actually charging the
	# aligned drive now. Do not loop on an already selected chart row.
	if not selected:
		return _plot(f, id, direct, t("You can turn back without docking in Lantern Reach.") if Route.outbound(f, id) else "")
	if not local_leg:
		var issue: String = a.blocker("jump")
		if issue.is_empty():
			return _step("transit", "jump", t("Jump to %s.") % Ports.name_of(a.SECTORS[a.route]))
		if issue == "Align with the course diamond":
			var aid: bool = plan.enough and f.guidance.simple and f.guidance.action(f) == "Autopilot"
			return _step("heading", "steer", Orders.feedback(issue), t("Autopilot can line up the nose.") if aid else "")
		return _step("heading", "", Orders.feedback(issue))
	if f.guiding_to_pad():
		if a.cruise:
			return _step("approach", "brake", t("Slow to 2.5 m/s over the pad."))
		var delta: Vector3 = f.location - f.landing_point(Route.BERTH)
		if delta.y < f.ASSIST_WINDOW.y:
			return _step("approach", "lift", f.pad_step())
		if delta.slide(Vector3.UP).length() <= f.ASSIST_WINDOW.x and delta.y > f.ASSIST_WINDOW.z:
			return _step("approach", "sink", f.landing.t("Descend gently"))
	if (-f.attitude.z).dot(a.course_vector().normalized()) < 0.95:
		return _step("approach", "steer", t("Follow the pad marker."))
	if Route.local_recovery(f, plan):
		return _step("approach", "thrust", t("Use thrusters to reach pad 33."), t("Boost draws on the engine charge."))
	return _step("approach", "thrust", t("Follow the pad marker."))


# Presentation only. The course, booklet and controls keep the original card.
static func ribbon(ship, row: Dictionary) -> String:
	var f = ship.flight
	var a = f.avionics
	if row.action.is_empty():
		if row.id == "undock" and f.mode == f.Mode.DEPARTING:
			return ""
		if row.id == "transit" and (a.transit > 0.0 or a.charge > 0.0):
			return ""
		if f.autopilot.active() and row.id in ["approach", "transit"] and f.mode == f.Mode.FLYING:
			return ""
	if row.id == "approach" and row.action == "cruise":
		if a.cruise:
			return ""
		var km := "%.1f" % (row.plan.span / 1000.0)
		if L.current() in ["ru", "es", "pt_BR"]:
			km = km.replace(".", ",")
		var line := L.t("%s km to yard · Engage cruise", "quiet-flight") % km
		return row.key + " " + line if ship.prompts.touch and not ship.prompts.gamepad else line
	if row.id == "approach" and row.action == "thrust" and a.cruise and f.throttle <= 0.0 and row.plan.enough:
		return L.t("Apply thrust", "quiet-flight")
	if row.id == "approach" and row.action == "brake":
		return row.hint.get_slice("\n", 0)
	return row.hint


static func card(ship, day, failed: String, picked: int, direct := false) -> Dictionary:
	var f = ship.flight
	var a = f.avionics
	if f.expedition.away() or f.expedition.pending >= 0 or a.raid.pulling or a.incoming > 0 \
			or a.airlock_busy or a.plant.deployed:
		return {}
	var plan := Route.quote(f, Route.next_contact(f, day, picked))
	if plan.is_empty():
		return {}
	var row: Dictionary
	if not failed.is_empty() and f.mode != f.Mode.LANDING and a.charge <= 0.0 and a.transit <= 0.0:
		row = _step(failed, "retry", t("Save failed. Open Start to retry."))
	else:
		row = _next(f, day, plan, picked, direct and a.raid.block().is_empty())
	preload("cruise_choice.gd").refine(ship, day, row, plan, _key)
	if row.id == "heading" and plan.contact == Route.HOME and a.sector == Route.LANTERN:
		row.explanation = t("Return to the shipyard on pad 33.")
	row["plan"] = plan
	row["key"] = _key(ship, row.action)
	row["progress"] = day.progress()
	return row
