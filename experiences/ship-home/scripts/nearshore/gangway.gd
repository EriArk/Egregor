# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One installation belongs to the hull above the external platform. The
## stamped bay, pilot order, outside car and the inner landing must agree.
const Dock = preload("../dock_access.gd")
const Deck = preload("../school_deck/inspection.gd")
const Guide = preload("../academy_day/guide.gd")
const Channel = preload("channel.gd")
const Yard = preload("../slipway_art/bench.gd")
const WRONG := "The lift can’t match this hull to your order. Check the number with Brin by the crane."
const CLOSED := "Yard tests"
const READY := "Call Brin"
const OPEN := "Trial boarding"
const OWN := "Pilot access"

var panel: Node3D
var number: Label3D
var state: Label3D
var _stamp := ""
var _installation := {}
var _pilot := ""


func detach() -> void:
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
	panel = null
	_stamp = ""
	_pilot = ""
	_installation = {}


func _label(y: float) -> Label3D:
	var line := Label3D.new()
	line.outline_size = 0
	line.font_size = 52
	line.pixel_size = .00206
	line.position = Vector3(0, y, .047)
	line.layers = 1 << 18
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.visibility_range_end = 18.
	panel.add_child(line)
	return line


func _mount(h, car) -> void:
	panel = Node3D.new()
	panel.name = "BoardingTransponder"
	h.exterior.add_child(panel)
	# Above head height and clear of the moving sleeve and the ramp.
	panel.position = Vector3(car.platform.position.x - 1.49, car.lower + 2.105, car.platform.position.z + .02)
	panel.rotation.y = -.33
	var k := Yard.new(0)
	k.begin_part()
	for side: float in Yard.SIDES:
		k.box(Vector3(.48 * side, .373, -.05), Vector3(.066, .48, .09), Yard.STEEL, Yard.METAL)
		k.box(Vector3(.684 * side, 0, 0), Vector3(.05, .326, .087), Yard.LEMON, Yard.METAL)
		k.box(Vector3(.631 * side, 0, .042), Vector3(.012, .212, .016), Yard.CYAN, Yard.LIT)
	k.box(Vector3(0,0,-.015),Vector3(1.34,.358,.095),Yard.TAR,Yard.METAL)
	var shell := k.part(panel,"DockSignal",Vector3.ZERO,0.,28.)
	shell.layers = 1 << 18
	k.root.free()
	number = _label(-.069)
	number.name = "HullNumber"
	number.modulate = Yard.MILK
	state = _label(.067)
	state.name = "Access"


func _physical(day, car) -> Dictionary:
	var h = day.h
	var isle = day.grounds()
	if not isle or not day.parked() or h.visit_berth() != Channel.BERTH or h.passage_site() != Channel.HOME \
			or not Deck.Route.at_yard(h.flight) or h.flight.hull_type != h.flight.Fleet.HOME \
			or h.store.model != h.flight.hull_type:
		return {}
	return Dock.installation(h,car,h.store.model,day.deck.fit.root,isle.get_instance_id())


func present(day, order: Dictionary) -> void:
	var h = day.h
	var car = h.studio.dock_gate
	if not day.ashore() or not day.parked() or h.crew.bridge.guest or h.store.model != h.flight.Fleet.HOME:
		if is_instance_valid(panel):
			panel.hide()
		return
	var binding := _physical(day,car)
	if binding.is_empty():
		return
	if not is_instance_valid(panel) or _pilot != day.pilot.actor or binding.site != _installation.get("site"):
		detach()
		_mount(h,car)
		_installation = binding
		_pilot = day.pilot.actor
	# A different tag during a visit is a fault. Do not silently rewrite it
	# from the profile, or authorize based on the display text alone.
	if _stamp.is_empty() and order.get("booked") and order.get("origin") == Channel.HOME:
		_stamp = order.serial
		number.text = _stamp
	var fleet: bool = day.pilot.course.graduated
	var released: bool = day.pilot.course.completed("clearance") and day.pilot.course.completed("hull")
	var message := OPEN if released else (READY if day.pilot.course.available("clearance") else CLOSED)
	state.text = Guide.route(OWN if fleet else message)
	state.modulate = Yard.CYAN if released else Yard.LEMON
	state.pixel_size = minf(.00229, 1.19 / maxf(1., ThemeDB.fallback_font.get_string_size(state.text, HORIZONTAL_ALIGNMENT_LEFT, -1, state.font_size).x))
	state.position.y = 0. if _stamp.is_empty() else .067
	panel.show()


func bound(day, car, serial: String) -> bool:
	if serial.is_empty() or _stamp != serial or _pilot != day.pilot.actor \
			or not is_instance_valid(panel) or not panel.is_visible_in_tree() or panel.get_parent() != day.h.exterior \
			or not is_instance_valid(number) or number.text != serial or not number.is_visible_in_tree() \
			or _installation != _physical(day,car):
		return false
	return day.grounds().slip.gangway_order() == serial and Deck.order_matches(day.pilot,serial)


func _reachable(h, car) -> bool:
	return h.outside and Dock.reachable(h,car)


func stop_ticket(day, car) -> Dictionary:
	var h = day.h
	if not h.outside or not day.in_school() or h.flight.berth == Channel.BERTH \
			or not day.deck.trial_berth(day.pilot):
		return {}
	var fit = day.deck.fit
	var binding := Dock.installation(h,car,h.store.model,fit.root,h.passage_site())
	if binding.is_empty():
		return {}
	return {"trial_stop": day.pilot.get_instance_id(), "pilot": day.pilot.actor, "serial": fit.number.text,
		"plate": fit.number.get_instance_id(), "installation": binding}


func denial(day, car) -> String:
	var h = day.h
	if day.in_school() and h.flight.berth != Channel.BERTH:
		if not h.paused and not h.suspended_for_focus and not h.riding and not h.lift_passage.active \
				and not h.walker.stationary and not h.walker.seated and not stop_ticket(day,car).is_empty() \
				and _reachable(h,car):
			return ""
		return day.Trial.Guide.t("Use the lift at your Wayfarer’s berth.")
	if h.crew.bridge.guest or not day.ready() or not day.ashore() or not day.parked() \
			or car != h.studio.dock_gate or not _reachable(h,car):
		return Guide.route(WRONG)
	var p = day.pilot
	if not p.course.graduated and not (p.course.completed("clearance") and p.course.completed("hull")):
		return p.course.current().hint
	if not day.deck.at_gangway(p) or not bound(day,car,_stamp):
		return Guide.route(WRONG)
	return ""


func ticket(day = null, car = null) -> Dictionary:
	if day and day.in_school() and day.h.flight.berth != Channel.BERTH:
		return stop_ticket(day,car)
	return {"installation": _installation, "serial": _stamp, "pilot": _pilot}


# Recheck after a call, including an occupied ascent. An empty car or a
# cancelled ride never spends paint or records a boarding.
func arrive(day, car, departure: Dictionary, aboard: bool) -> bool:
	if departure.has("trial_stop"):
		if departure == stop_ticket(day,car):
			return true
		day.h.notify(day.Trial.Guide.t("Use the lift at your Wayfarer’s berth."))
		return false
	if not day.ready() or not day.ashore() or departure != ticket() or not bound(day,car,_stamp) \
			or not day.deck.assigned(day.pilot):
		return day._order_error(WRONG)
	if not aboard or day.pilot.course.completed("match_hull"):
		return true
	if not day._yard_funds("paint") or not day.deck.match_plate(_stamp):
		return false
	day.refresh_guide()
	return true
