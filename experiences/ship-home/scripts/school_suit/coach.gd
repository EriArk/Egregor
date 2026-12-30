# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One device-aware action in the existing lesson ribbon. No second HUD.
const Language = preload("../game_language.gd")
const Briefing = preload("briefing.gd")
const Outfit = preload("outfit.gd")
const Example = preload("example.gd")
const Plan = preload("../practice_art/layout.gd")
const P = Plan.POINTS
const ARROWS := ["↑","↗","→","↘","↓","↙","←","↖"]
var _message := ""
var _charge := Vector2i.ZERO
var _left := 0.
var _finger := -1
var _capture := ""
var _offered := ""
var tapped := false


static func text(words: String) -> String:
	var line := Language.t(words,"school-suit")
	return Briefing.t(words) if line == words else line


func reset() -> void:
	cancel_pointer()
	_offered = ""
	_left = 0.
	_message = ""


func advance(dt: float) -> void:
	_left = maxf(0.,_left-dt)


func notice(line: String) -> void:
	_message = line
	_left = 1.65


func charge(value: Vector2i) -> void:
	_charge = value
	notice("Battery %d / %d")


func has_notice() -> bool:
	return _left > 0.


func success(id: String) -> void:
	_left = 0.
	match id:
		"equip": notice("Suit fastened")
		"tool": notice("Tool in hand")
		"touchdown": notice("Landed inside the ring")
		"return_pad": notice("Back at the start")


func cancel_pointer() -> void:
	_finger = -1
	_capture = ""
	tapped = false


func pointer(e: InputEvent, ribbon: Control, action: String) -> bool:
	tapped = false
	var mouse := e is InputEventMouseButton
	if mouse and (e.button_index != MOUSE_BUTTON_LEFT or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			or e.device == InputEvent.DEVICE_ID_EMULATION):
		return false
	var finger: int = -2 if mouse else e.index
	var over: bool = ribbon.is_visible_in_tree() and ribbon.get_global_rect().has_point(e.position)
	if e is InputEventScreenDrag:
		if _finger != finger:
			return false
		if not over:
			_capture = ""
		return true
	if e.pressed:
		if not over or _finger != -1 or action.is_empty() or action != _offered:
			return false
		_finger = finger
		_capture = action
		return true
	if _finger != finger:
		return false
	tapped = over and not e.canceled and not _capture.is_empty() and _capture == action and action == _offered
	_capture = ""
	_finger = -1
	return true


static func target(goal: String, p: Vector3, locked: bool, hooked: bool, grounded := false) -> String:
	if hooked:
		return "anchor"
	if locked:
		if Plan.boot_distance(p) < Plan.RUN+Plan.ARC+.25:
			return "reverse"
		return "landing" if goal in ["glide","touchdown"] else ""
	match goal:
		"equip","power","tool","return_pad":
			return "start"
		"grapple":
			# The chase lens stops at +.45 rad. Suggest a sightline there
			# only while the actual camera and hand have no lock.
			return "start" if p.x >= P.anchor.x-5.3 or absf(p.z-P.start.z) > 3. else "anchor"
		"boots","invert":
			return "boots"
		"takeoff":
			return "catch_mat"
		"glide","touchdown":
			var d: Vector3 = p-P.landing
			if grounded and absf(d.y) < .1 and maxf(absf(d.x),absf(d.z)) <= Plan.LAND_HALF:
				return "catch_mat"
			return "landing"
	return ""


static func _arrow(w, frame: Node3D, goal: Vector3) -> String:
	var v: Vector3 = frame.to_global(goal)-w.global_position
	var flat := v.slide(w.up_direction)
	if flat.length_squared() < .4:
		return ""
	var view: Basis = w.pivot.global_basis
	var front := (-view.z).slide(w.up_direction).normalized()
	var bearing := atan2(flat.dot(view.x),flat.dot(front))
	return ARROWS[posmod(roundi(bearing*4./PI),8)]+" "


static func _jet(h) -> String:
	if not h.prompts.gamepad:
		return h.desktop_input.caption(0,8) if h.desktop_input else h.prompts.glyph("field_jet")
	# FootControls maps both halves of the power chord in group 2.
	var shoulder: int = JOY_BUTTON_RIGHT_SHOULDER
	var jet: int = JOY_BUTTON_A
	if h.desktop_input:
		shoulder = h.desktop_input.physical(2,shoulder)
		jet = h.desktop_input.physical(2,jet)
	return h.prompts.button_name(shoulder)+" + "+h.prompts.button_name(jet)


static func _charge_line(w, line: String) -> String:
	# A passive display never writes a charge_checked receipt.
	var sample := Outfit.battery(w)
	return line if sample.x < 0 else line+" · "+text("Battery %d / %d") % [sample.x,sample.y]


func show(ribbon, h, goal: String, action: String, p: Vector3, locked: bool,
		hooked: bool, aiming: bool, flying: bool, demo: Example, taut: bool, dash_due: bool,
		blocked: bool) -> bool:
	var key := ""
	var line := ""
	var w = h.walker
	var frame: Node3D = h.day.grounds().origin
	var use: String = h.prompts.glyph("field_interact")
	_offered = ""
	if action == "retry":
		line = text("Save failed. Retry")
		key = use
	elif hooked:
		line = text("Release the line") if taut else text("Keep the line clear")
		key = use if taut else ""
	elif locked:
		if Plan.boot_distance(p) < Plan.RUN+Plan.ARC+.25:
			var next := Plan.boot_frame(Plan.boot_distance(p)+1.,p.z)
			line = _arrow(w,frame,next.origin)+text("Follow the curve")
		elif goal in ["glide","touchdown"] and not h.prompts.touch:
			# Walker releases the soles on this same thrust request.
			line = _arrow(w,frame,P.landing)+text("Short bursts toward the high ring")
			key = _jet(h)
		else:
			line = text("Release boots")
			if goal in ["glide","touchdown"]:
				line = _arrow(w,frame,P.landing)+text("Face the high ring. Release boots")
			key = use
	elif action == "grapple" and aiming:
		key = use
		line = text("Hook the orange hub")
	elif has_notice() and not flying and (w.is_on_floor() or goal not in ["jump","dash"]):
		line = text(_message)
		if _message == "Battery %d / %d":
			line = line % [_charge.x,_charge.y]
		elif _message == "Suit fastened":
			line = _charge_line(w,line)
		elif _message == "Down the ramp to the lab":
			line = _arrow(w,frame,P.ramp_foot)+line
	elif not demo.id.is_empty() and demo.focus().is_finite():
		line = _arrow(w,frame,demo.focus())+text("Watch the orange suit")
		if demo.id == "power":
			# The demonstration can show the pilot's actual visor value.
			# Only a subsequent independent reading reaches the recorder.
			var sample := Outfit.reading(h)
			if sample.x >= 0:
				line = text("Battery %d / %d") % [sample.x,sample.y]
	elif action == "tavi":
		line = Briefing.t("Ask Tavi for a suit")
	elif action == "clear":
		line = text("Step clear of the instructor")
	elif action == "equip":
		key = use
		line = Briefing.t("Put on Tavi’s suit")
	elif goal == "equip":
		line = _arrow(w,frame,P.start)+Briefing.t("Find Tavi by the gold ring")
	elif action == "power" and (goal == "power" or w.pitch < -.65):
		key = use
		line = text("Read the battery gauge")
	elif action == "tool" and (goal == "tool" or w.pitch < -.65):
		key = use
		line = text("Draw a tool or choose one in Inventory")
	elif action == "boots" and goal not in ["glide","touchdown"]:
		if w.motor.crouched:
			line = text("Stand tall on the blue strip")
		else:
			key = use
			line = text("Lock your boots")
	elif goal in ["jump","dash"]:
		if w.motor.gait == "jetpack":
			line = Briefing.t("Release thrust to jump or dash")
		elif w.is_on_floor():
			key = h.prompts.glyph("field_jump")
			line = text("Jump and air dash") if dash_due else text("Jump from the ground")
		elif dash_due and not w.parkour.dash_used and w.field_aiming:
			line = Briefing.t("Stop aiming to dash")
		elif dash_due and not w.parkour.dash_used and w._sprint_was_down and not h.prompts.gamepad:
			line = Briefing.t("Release sprint, then tap it again")
		elif dash_due and not w.parkour.dash_used:
			key = h.prompts.glyph("eva_boost")
			line = text("Dash now")
		else:
			line = text("Set both feet down")
		line = _charge_line(w,line)
	elif goal == "grapple":
		if w.motor.crouched:
			line = text("Stand up to cast the hook")
		elif blocked:
			line = text("Line blocked. Step sideways")
		elif target(goal,p,false,false) == "start":
			line = _arrow(w,frame,P.start)+text("Aim from the gold ring")
		else:
			line = _arrow(w,frame,P.anchor)+text("Look up at the orange hub")
	elif goal in ["boots","invert"]:
		line = _arrow(w,frame,P.boots)+text("Stand on the blue strip")
	elif goal == "takeoff":
		line = _arrow(w,frame,P.catch_mat)+text("Take off from the blue mat")
	elif goal in ["glide","touchdown"]:
		var along := _arrow(w,frame,P.landing)
		var d: Vector3 = p-P.landing
		if w.motor.gait == "jetpack" and w.is_on_ceiling():
			line = along+text("Low ceiling. Fly out from under it")
		elif not flying and target(goal,p,false,false,w.is_on_floor()) == "catch_mat":
			line = _arrow(w,frame,P.catch_mat)+text("Take off from the blue mat")
		elif flying and w.velocity.y < -6. and d.y > .1:
			# Give room to slow down before the hard-landing threshold.
			key = _jet(h)
			line = along+text("Slow your fall with thrust")
		elif flying and Vector2(d.x,d.z).length() <= Plan.LAND_HALF-.3 and d.y > -.05:
			line = text("Stop thrust and land")
		elif flying and d.y > .25:
			key = _jet(h)
			line = along+text("Short bursts toward the high ring")
		else:
			key = _jet(h)
			line = along+text("Hold thrust toward the high ring")
	elif goal == "return_pad":
		line = _arrow(w,frame,P.start)+text("Return to the gold ring")
	elif goal in ["power","tool"]:
		line = text("Set both feet down")
	else:
		return false
	if not key.is_empty() and key == use:
		_offered = action
	ribbon._hint("" if h.prompts.touch else key,line,"",true,line)
	return true
