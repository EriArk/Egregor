# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read-only text for the existing sight. Never take focus or steer.
const Orders = preload("orders.gd")
const R = Orders.R
const TRAVEL := 20.0


static func outer(id: int) -> float:
	# Even at the inner edge there is room outside the island footprint.
	# Prism arrival is 228 m from the relay, outside its reading band.
	return 190.0 if id == 7 else 350.0


static func limit(id: int) -> float:
	return 10.0 if id in [19, 20] else 22.0


static func line(run, f) -> String:
	var a = f.avionics
	var id: int = run.point()
	var plan: Dictionary = run.order()
	var body: Dictionary = R.CONTACTS[id]
	var head := "%d/%d · %s · " % [run.leg, plan.path.size() - 1, body.name]
	if a.sector != body.sector:
		return head + Orders.t("Jump to %s") % R.NAMES[body.sector]
	if id == R.JACKAL:
		var why := Orders.patrol(a)
		if why != "":
			return why
	if id == 7 and not a.enabled[2]:
		return Orders.t("Power the sensors for the relay.")
	if a.target != id or a.route >= 0 or f.autopilot.mark_sector >= 0:
		return head + Orders.t("Select contact")
	var distance: float = a.range_to(id)
	head += R.range_text(distance) + " · "
	if a.cruise and distance < 1000.0:
		return head + Orders.t("Leave cruise")
	if id == Orders.Rescue.POD:
		if not a.enabled[3]:
			return head + Orders.Rates.t("Power communications to hail the capsule.")
		if a.world.lark_phase() == "silent":
			return head + Orders.Rates.t("Hail within 850 m")
		return head + Orders.Rates.t("Take aboard · ≤50 m · ≤5 m/s")
	if id == R.JACKAL:
		if not run.engaged:
			return head + Orders.t("Close to <400 m in normal flight")
		if run.job == Orders.Rates.HUNT:
			return head + Orders.Rates.t("Disable Ash Jackal")
		if run.job == "corridor_secured":
			if run.defence == run.INTERCEPT:
				return head + Orders.t("Evade the next missile · >84 m")
			if run.defence == run.EVADE:
				return head + Orders.t("Intercept the next missile")
			return head + Orders.t("Intercept + evade, or disable")
		return head + Orders.t("Intercept or evade · >84 m")
	if run.final_leg() and (run.job != "convoy_protected" or run.slowed):
		if run.job == "blind_approach":
			return head + Orders.t("Simulation · Landing · precise manual dock")
		if run.job == "damaged_return":
			return head + Orders.t("Manual landing · protect hull")
		if Orders.track(run.job) == "pilot":
			return head + Orders.t("Manual · offset ≤0.2 m · drift ≤0.3 · ↓≤0.85")
		return head + Orders.t("Land with crew")
	if id == 2:
		return head + (Orders.t("Fly out beyond 875 m") if run.cleared else Orders.t("Request pad · close to 600 m"))
	var edge := outer(id)
	if distance < edge - 110.0:
		return head + Orders.t("Turn back outside %d m") % int(edge)
	return head + Orders.t("Close at ≤%d m/s · %d–%d m · %d/20 m") % [
			int(limit(id)), int(edge) - 110, int(edge), floori(run.flown)]


# The brake law in Flight.manual_drive is max(15, 1.5 * speed). Integrate
# v / deceleration over speed. This is an estimate, not a landing clearance.
static func stopping(speed: float) -> float:
	var slow := minf(speed, 10.0)
	return slow * slow / 30.0 + maxf(0.0, speed - slow) / 1.5


static func approach(f) -> String:
	var a = f.avionics
	if f.mode != f.Mode.FLYING or f.remote_helm or a.route >= 0 or f.autopilot.active() \
			or f.autopilot.mark_sector >= 0 or a.world.survey.active >= 0 or not f.guiding_to_pad():
		return ""
	var path: Vector3 = f.landing_point(f.destination) - f.location
	if path.length_squared() > 850.0 * 850.0 or path.is_zero_approx():
		return ""
	for key: String in Orders.LINES:
		var row: Dictionary = Orders.LINES[key]
		if row.has("quiet") or row.path.back() != a.target or not a.world.record.marks.has(Orders.PREFIX + key):
			continue
		var h = f.get_parent()
		if Orders.Identity.local(h).is_empty() or Orders.other_work(h):
			return ""
		var side: float = f.velocity.slide(path.normalized()).length()
		return Orders.t("Port fix · drift %.1f m/s · braking ≈%.1f m") % [side, stopping(f.velocity.length())]
	return ""
