# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two ways to reach the approach window on the last local leg. No inputs,
## progress, speech, changes to the drive or flight commands originate here.
const Route = preload("route.gd")
const Fleet = preload("../fleet.gd")
const L = preload("../game_language.gd")
# EgregoreFlight.manual_drive. The speed drop after toggling off is much
# slower than a deliberate brake. The kilometre cue is for a *manual* brake.
const Regions = preload("../egregore_regions.gd")
const NORMAL := Regions.NORMAL_SPEED
const CRUISE_ACCEL := 55.0
const BRAKE_AT := Regions.CRUISE_BRAKE_AT


static func t(source: String) -> String:
	return L.t(source, "school-cruise")


static func clock(seconds: float) -> String:
	var whole := ceili(maxf(0.0, seconds))
	return "%d:%02d" % [floori(whole / 60.0), whole % 60]


# Full forward input, from the actual closing speed along this leg. Also
# handles an early exit with residual speed and a short accelerating leg.
static func seconds(span: float, closing: float, limit: float, acceleration: float) -> float:
	if span <= 0.0:
		return 0.0
	var ramp := absf(limit - closing) / acceleration
	var run := (limit + closing) * ramp * 0.5
	if span >= run:
		return ramp + (span - run) / limit
	var rate := acceleration if closing < limit else -acceleration
	return (sqrt(maxf(0.0, closing * closing + 2.0 * rate * span)) - closing) / rate


static func estimate(f, plan: Dictionary) -> Dictionary:
	var a = f.avionics
	var power := minf(a.drive_output(), a.sustained_drive())
	var span: float = plan.span
	if not is_finite(power) or power <= 0.0 or not is_finite(span) or span <= BRAKE_AT:
		return {}
	var axis: Vector3 = (f.landing_point(Route.BERTH) - f.location).slide(Vector3.UP).normalized()
	var closing: float = f.velocity.dot(axis)
	var normal := NORMAL * power
	var fast: float = f.Regions.CRUISE_SPEED * power
	var rate: float = 8.0 * Fleet.MODELS[f.hull_type].thrust
	var tail: float = BRAKE_AT - f.ASSIST_WINDOW.x
	var plain := seconds(span - f.ASSIST_WINDOW.x, closing, normal, rate)
	var powered := seconds(span - BRAKE_AT, closing, fast, CRUISE_ACCEL)
	# At the mark hold brake down to normal speed, then fly on thrusters.
	# manual_drive uses max(15, 1.5*v), changing law below 10 m/s.
	var entry := clampf(closing + powered * CRUISE_ACCEL, normal, fast)
	var upper := maxf(10.0, entry)
	var lower := maxf(10.0, normal)
	var lo := minf(10.0, normal)
	var hi := minf(10.0, entry)
	var braking := log(upper / lower) / 1.5 + (hi - lo) / 15.0
	var drift := (upper - lower) / 1.5 + (hi * hi - lo * lo) / 30.0
	var quick := powered + braking + maxf(0.0, tail - drift) / normal
	var fuel := ceilf(powered * a.cruise_burn(1.0) * 10.0) / 10.0
	return {"normal": plain, "cruise": quick, "fuel": fuel,
			"safe": plan.enough and a.fuel >= fuel + f.autopilot.RESERVE}


static func _show(row: Dictionary, action: String, hint: String) -> void:
	row.action = action
	row.hint = hint


static func _approach(ship, row: Dictionary, plan: Dictionary) -> void:
	var f = ship.flight
	var a = f.avionics
	var pad = f.landing
	var delta: Vector3 = f.landing_point(Route.BERTH) - f.location
	if row.action == "brake" and (not a.cruise or f.in_approach(Route.BERTH)):
		return # Occupied pad takes priority.
	if a.cruise or f.velocity.length() > NORMAL + 1.0:
		_show(row, "brake", t("Brake to 22 m/s · pad 33 ahead"))
		return
	if pad.offer(f):
		_show(row, "land", t("Pad 33 · choose landing aid\nManual ≤8 m · height ≤9 m · ≤2.5 m/s"))
		return
	if row.action in ["sink", "lift"]:
		return
	# A missed approach needs no new jump. Advertise assistance only when
	# this very helm key resolves to Autopilot and the drive can accept it.
	# The waypoint is below the corridor. Judge turns and overshoot in
	# the pad plane, leaving height corrections to the existing guide.
	var bearing := delta.slide(Vector3.UP).normalized()
	var forward: Vector3 = (-f.attitude.z).slide(Vector3.UP).normalized()
	var away: bool = f.velocity.dot(bearing) < -0.5
	if away and f.velocity.length() > 2.5:
		_show(row, "brake", t("Brake · turn back to pad 33"))
	elif forward.dot(bearing) < 0.95 or away:
		if plan.enough and a.blocker("cruise").is_empty() and f.guidance.action(f) == "Autopilot":
			_show(row, "land", t("Another approach · autopilot to 33"))
		else:
			_show(row, "steer", t("Turn back to the pad 33 marker"))
	else:
		_show(row, "thrust", t("Follow the pad 33 marker · %d m") % ceili(plan.span))


# Called only from the existing trial card, before device-specific key lookup.
static func refine(ship, day, row: Dictionary, plan: Dictionary, key: Callable) -> void:
	var f = ship.flight
	var a = f.avionics
	if plan.contact != Route.HOME or a.sector != Route.SECTOR or a.target != Route.HOME \
			or f.destination != Route.BERTH or a.route >= 0 or f.autopilot.mark_sector >= 0 \
			or not day.completed("transit") or row.action == "retry":
		return
	if f.mode == f.Mode.LANDING:
		var pad = f.landing
		if pad.site == Route.BERTH and pad.method == "manual" and pad.stage == pad.DESCEND \
				and not pad.traffic.waiting and pad.supports.size() == 4:
			row.hint = t("%s · align all four feet") % row.hint
		return
	if f.mode != f.Mode.FLYING or row.id != "approach" or a.deployed or a.charge > 0 or a.transit > 0:
		return
	if f.autopilot.active():
		if f.autopilot.destination == Route.HOME and f.autopilot.phase == "Cruising":
			var slow := roundi(f.Regions.CRUISE_SPEED * f.Regions.CRUISE_SPEED / 28.0)
			row.hint = t("Autopilot · brakes at %d m") % slow if plan.span > slow \
					else t("Autopilot · slowing for pad 33")
		return
	if plan.span <= BRAKE_AT:
		_approach(ship, row, plan)
		return
	if a.boost > 0.0:
		return
	var touch: bool = ship.prompts.touch and not ship.prompts.gamepad
	var toggle: String = ship.instruments.shortcut("cruise").trim_suffix(" ·")
	var thrust: String = key.call(ship, "thrust")
	if a.cruise:
		if not plan.enough:
			_show(row, "brake", t("Brake now · keep the fuel reserve"))
		elif f.throttle <= 0.0:
			_show(row, "thrust", t("Apply thrust · %s exits cruise") % toggle)
		elif row.action == "steer":
			_show(row, "brake", t("Brake · turn back to pad 33"))
		else:
			_show(row, "cruise", (toggle + " · " if touch else "") + t("Exit cruise\nBrake at 1 km from pad 33"))
		return
	if row.action != "thrust" or f.velocity.length() > NORMAL + 1.0:
		return
	var block: String = a.blocker("cruise")
	if not plan.enough or a.fuel < f.autopilot.RESERVE:
		_show(row, "thrust", t("Low fuel · use normal thrust to 33"))
		return
	if not block.is_empty() or a.mass_locked() or day.completed("cruise") or plan.span < BRAKE_AT * 2.0:
		return
	var q := estimate(f, plan)
	if q.is_empty():
		return
	if not q.safe:
		_show(row, "thrust", t("Low fuel · use normal thrust to 33"))
		return
	var fuel := "%.1f" % q.fuel
	if L.current() in ["ru", "es", "pt_BR"]:
		fuel = fuel.replace(".", ",")
	var first := t("Faster · cruise ≈%s · %s fuel") % [clock(q.cruise), fuel]
	var other := t("Normal ≈%s · 0 fuel") % clock(q.normal)
	if touch:
		first = toggle + " · " + t("Cruise ≈%s · %s fuel") % [clock(q.cruise), fuel]
	elif not thrust.is_empty():
		other = thrust + " · " + other
	_show(row, "cruise", first + "\n" + other)
