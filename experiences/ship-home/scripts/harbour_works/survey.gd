# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Owned by FieldKit. No scene references or save data survive a survey.
## Home, Desk and the normal on-foot book keep ownership of pause and input.
const Orders = preload("orders.gd")
const Site = Orders.Site
const Works = Site.Works
var job := ""
var serial := 0
var _owner := []
var _readings := []
var _aim := ""
var _frame := -1
var _busy := false


func clear() -> void:
	job = ""
	_owner = []
	_readings.clear()
	_aim = ""
	_frame = -1
	serial += 1


func complete() -> bool:
	return job != "" and _readings.size() == Site.ROUTES[job].size()


func target() -> String:
	if job.is_empty():
		return ""
	return Site.finish(job) if complete() else Site.ROUTES[job][_readings.size()]


func notes() -> String:
	var lines := PackedStringArray()
	for row: Dictionary in _readings:
		lines.append(Site.observation(row.id, row.frame, row.live))
	return "\n".join(lines)


func _same(h) -> bool:
	if job.is_empty():
		return false
	var stamp := Site.stamp(h)
	if stamp.is_empty():
		return false
	if stamp != _owner or not Works.allowed(h.store.pilot.career, job):
		clear()
		return false
	return true


func rows(h, place: String) -> Array:
	if place not in ["utility", "forge"]:
		return []
	if job != "":
		_same(h)
	return Orders.rows(self, h, place)


func _reply(message: String, focus := "", close := false) -> Dictionary:
	return {"message": Site.t(message), "focus": focus, "close": close}


# Rebuild the offer from the current station and meter frame. A stale row
# cannot choose the job, point, mode, epoch or pilot for the next session.
func activate(h, order: Dictionary) -> Dictionary:
	var stale := _reply("Readings changed. Check again.")
	if _busy or not h.paused or not Works.MODES.has(order.get("job")):
		return stale
	var key: String = order.job
	var place := "forge" if Works.track(key) == "industry" else "utility"
	if Site.stamp(h).is_empty():
		return stale
	# It is also possible to abandon a survey from the other console.
	if order.get("op") == "end":
		place = "utility" if Site.console(h) == "meter" else "forge"
	var current := false
	for row: Dictionary in rows(h, place):
		if not row.disabled and order == row.order:
			current = true
			break
	if not current:
		return stale
	var focus := "works/" + key + "/"
	match order.op:
		"trace":
			_owner = Site.stamp(h)
			job = key
			serial += 1
			return _reply("Select the scanner to follow the arrow.", focus, true)
		"end":
			clear()
			return _reply("Survey ended.", focus if place == ("forge" if Works.track(key) == "industry" else "utility") else place)
		"set":
			if not _same(h) or job != key or not complete() or Site.console(h) != Site.finish(key):
				return stale
			_busy = true
			var installed: bool = h.store.pilot.world.harbour_works.install(h, key, order.mode)
			_busy = false
			if not installed:
				return _reply("Not saved. Check and retry.", focus)
			clear()
			return _reply("Die fitted for one run." if key == Works.DIE else "Setting saved.", focus)
	return stale


func _take(h, id: String) -> void:
	var frame := Site.read(h)
	if frame.is_empty():
		h.notify(Site.t("Readings changed. Check again."))
		return
	var live := Site.bus(h.store.pilot.world.harbour_works, frame)
	_readings.append({"id": id, "frame": frame, "live": live})
	_aim = ""
	serial += 1
	var next := Site.t("Return to %s") if complete() else Site.t("Next · %s")
	h.notify(Site.observation(id, frame, live) + "\n" + next % Site.label(target()))


# Called synchronously after Freight.use opens its existing 04 detail.
# The bill may close on the very next camera update. Do not poll later.
func manifest(h, key: String) -> void:
	if key != Site.Lane.IDS[3] or job == "" or target() != "intake" or not _same(h) or h.paused:
		return
	var freight = h.day.grounds().freight
	if freight._selected == 3 and freight.nearby(h.walker) == key:
		_take(h, "intake")


func _release(k) -> void:
	if _aim == "":
		return
	_aim = ""
	k.progress = 0.
	k.held = false
	k.finger_scan = ""


func _touch_key() -> String:
	return "harbour/" + str(serial) + "/" + _aim


func prompt(k) -> bool:
	if _aim.is_empty() or k.slot != 1 or Engine.get_physics_frames() - _frame > 1:
		return false
	k.home.prompts.show_focus(_touch_key(), Site.t("Hold to measure"), "tool_primary", true)
	return true


# Only the chosen target uses the scanner. Lab, wildlife, group observations
# and safety warnings keep priority. Guidance leaves the manual pin intact.
func scan(k, dt: float, focused: String) -> bool:
	if job.is_empty() or k.slot != 1:
		_release(k)
		return false
	var h = k.home
	if focused != "" or k.current_warning or h.foot.ability_held or not h._free_look() \
			or h.quick.visible or h.companion.panel.visible or h.contact_ring.visible \
			or h.walker.gear_open or h.crew.panel.visible or h.crew.seat or h.lift_passage.active \
			or not _same(h) or not Site.Outfit.presented(h, Site.SCANNER):
		_release(k)
		return false
	var id := target()
	var at: Vector3 = h.day.grounds().origin.to_global(Site.point(id))
	var frame := Engine.get_physics_frames()
	# Use the walker's ancestry, not the island root (which includes every
	# intervening wall). The common scanner tests range, view cone and glass.
	if complete() or id == "intake" or k.aim(id, at, h.walker) == "":
		_release(k)
		k.show_bearing(at, Site.label(id))
		k.queue_redraw()
		return false
	if Site.Outfit.personal(h.store.pilot.gear, Site.SCANNER).is_empty():
		_release(k)
		return false
	if _aim != id or frame > _frame + 1:
		_release(k)
		if k.finger_scan != "":
			k.held = false
			k.finger_scan = ""
		_aim = id
		k.progress = 0.
		k.locked = ""
		k.weather_icon = ""
		k.signs.clear()
		k.readout.offset_left = -180
		k.queue_redraw()
	k.current_mark = Vector2.INF
	k.current_action = ""
	if frame == _frame:
		return true
	_frame = frame
	var finger := _touch_key()
	if k.finger_scan != "" and not h.prompts.holding(finger):
		k.finger_scan = ""
		k.held = false
	if not k.held and h.prompts.holding(finger) and h.walker.equipment.use_item():
		k.finger_scan = finger
	var duration: float = 1.10 if "scanner" in h.flight.avionics.installed else k.SCAN_SECONDS
	if k.held:
		if k.progress == 0.:
			h.walker.react("concentrate")
		k.progress += dt
	else:
		k.progress = 0.
	var fraction := clampf(k.progress / duration, 0., 1.)
	var percent := roundi(fraction * 100.)
	h.walker.sight.level = fraction
	k.readout.text = Site.label(id) + (" · %d%%" % percent if k.held else "")
	if not k.reticle or k.display_progress != percent:
		k.reticle = true
		k.display_progress = percent
		k.queue_redraw()
	if fraction >= 1.:
		_release(k)
		_take(h, id)
	return true
