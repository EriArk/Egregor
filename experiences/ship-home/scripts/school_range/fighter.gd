# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Home owns input dispatch, Day owns the personal campaign, Walker supplies
## exactly one pose sample after locomotion. No second physics or save clock.
const Action = preload("../armory/action.gd")
const Catalog = Action.Catalog
const Stance = preload("../armory_pose/stance.gd")
const Traits = preload("../pilot_traits/effects.gd")
const Drill = preload("drill.gd")
const Lessons = Drill.Lessons
const Tryout = preload("tryout.gd")
const Trace = preload("trace.gd")
const Hand = preload("hand.gd")
const Controls = preload("controls.gd")
const Wheel = preload("wheel.gd")
const Coach = preload("coach.gd")
const Activity = preload("../activity_controls.gd")
const Spell = preload("res://addons/avatar/items/spell_motion.gd")
const PRACTICE := ["range","ring"]
const FIELD := ["rift","crown","wild","circuit"]
const Bridge = Trace.Bridge
const LONG_PRESS := .18

var _h
var _pilot
var _rig: Skeleton3D
var _hand := Hand.new()
var _action := Action.new()
var _pose := Stance.new()
var _controls := Controls.new()
var _wheel: Wheel
var _drill := Drill.new()
var _trace := Trace.new()
var _coach := Coach.new()
var _at := ""
var _isle
var _feet := Vector3.INF
var _engaged := false
var _put_away := false
var _bound := false
var _guard := false
var _aim := false
var _steady := 0.
var _side := 1.
var _holding := ""
var _heavy_item := ""
var _heavy_time := 0.
var _quick := -1.
var _dash := 0.
var _stride := Vector3.ZERO
var _stride_time := 0.
var _career := 0
var _shown := ""
var _driver := ""
var _armed := false
var _writing := false
var _gain := 1.
var _site := -1
var _last_tick := -1
var _recover_until := 0


func setup(h) -> void:
	if _h != h:
		if is_instance_valid(_h) and is_instance_valid(_h.echoes) and _h.echoes.channeled.is_connected(_paid_cast):
			_h.echoes.channeled.disconnect(_paid_cast)
		clear()
		if is_instance_valid(_wheel):
			_wheel.queue_free()
		_wheel = null
	_h = h
	h.day.tryout.bind(h.day)
	if not h.echoes.channeled.is_connected(_paid_cast):
		h.echoes.channeled.connect(_paid_cast)
	_controls.sync(h.desktop_input)
	if not is_instance_valid(_wheel):
		_wheel = Wheel.new()
		_wheel.name = "FieldLoadout"
		h.kit.get_parent().add_child(_wheel)


# This is a routing guard for old damage paths, not permission to fight.
func managed() -> bool:
	return is_instance_valid(_h) and (_h.day.pilot != null or _h.store.pilot != null)


# The island owns the trail and the shared conversation. These queries
# never select a pin, lend equipment or advance the course.
func range_target() -> Dictionary:
	if not _owned() or not _h.day.ashore():
		return {}
	var isle = _h.day.grounds()
	if not isle:
		return {}
	var target := Lessons.guidance(_h.day.pilot.course,isle.origin.to_local(_h.walker.global_position))
	if target.get("place") == "yard":
		target.look = isle.trail.staff("yard")+Vector3.UP*.86
	return target


func dialogue(id: String, chat: Dictionary) -> void:
	if not _owned() or not _h.day.ashore() or chat.is_empty():
		return
	var line := Lessons.instructor(_h.day.pilot.course,id)
	if not line.is_empty():
		chat.pages = [line]


func _owned() -> bool:
	if not is_instance_valid(_h) or not _h.day.ready() or not is_instance_valid(_h.walker):
		return false
	var p = _h.day.pilot
	return _h.store.pilot == p and p.profile == _h.profile and not p.actor.is_empty() \
			and _h.walker.avatar_owner in ["",p.profile] and not _h.crew.bridge.guest \
			and not _h.flight.remote_helm and p.course.completed("rise")


func _free(power_chord := false) -> bool:
	if _writing or not _h.cabin_ready or _h.closing or _h.suspended_for_focus or _h.transit_locked \
			or _h.paused or not _h.outside or _h.day.opening.busy() or not _h._free_look():
		return false
	var w = _h.walker
	return w.vitals.health > 0. and w.can_explore() and not w.seated and not w.stationary \
			and not w.transfer.active and not w.helm_transfer.active and not w.diving \
			and not _h.quick.visible and not _h.menu.visible and not _h.speech.visible \
			and not _h.comms.visible and not _h.companion.panel.visible and not _h.crew.panel.visible \
			and not _h.crew.seat and not _h.lift_passage.active and not _h.riding \
			and not _h.frontier.active and not _h.harbour.active and not _h.bay.active and not _h.clan_visit \
			and not _h.fighter.active and not _h.eva.active and not _h.rover.driving \
			and not _h.editing and not _h.foot.wheel and (power_chord or not _h.foot.ability_held) \
			and not _h.contact_ring.visible and not is_instance_valid(_h.leisure) \
			and not (_h.flight.market and _h.flight.market.modal) \
			and not (_h.market_sheet and _h.market_sheet.visible) \
			and not (_h.lantern_visit and _h.lantern_visit.optics.active) \
			and (_wheel.visible or not w.gear_open and (not w.pad_overlay or power_chord and _h.foot.ability_held)) \
			and _h.kit.available()


# Legacy Arc/Frost is called from the ability chord, including while it
# owns the pad. Do not intercept the chord, shield or jet controls.
func allows_magic() -> bool:
	return _owned() and _free(true) and not _wheel.opened() and _h.day.pilot.course.has_wand() \
			and _h.day.pilot.gear.carries_wand() \
			and Trace.Field.where(_h) in ["rift","crown"]


func active() -> bool:
	return _armed and _bound and _engaged and _owned() and _h.day.pilot == _pilot and _hand.valid(_pilot) \
			and _free() and not _wheel.visible


func snapshot() -> Array:
	if not _engaged or not _owned() or _h.day.pilot != _pilot or not _hand.valid(_pilot) \
			or not _free() or _wheel.visible:
		return []
	return _pose.project()


func _unhold() -> void:
	_controls.cancel()
	_guard = false
	_heavy_item = ""
	_quick = -1.
	_holding = ""
	_aim = false
	_steady = 0.
	_stride = Vector3.ZERO
	_stride_time = 0.


func _cancel() -> void:
	if is_instance_valid(_wheel) and _wheel.opened():
		_wheel.finish(true)
	_unhold()
	_action.cancel()
	_hand.forget()
	_trace.clear(false)
	_drill.stop()
	if is_instance_valid(_h):
		_h.sound.quay.tension({})


func suspend() -> void:
	if not _engaged and not _armed and not (is_instance_valid(_wheel) and _wheel.opened()):
		return
	_cancel()
	_pose.stow()
	_coach.hide(_h)
	_armed = false
	_engaged = false
	_shown = ""


func clear() -> void:
	suspend()
	var restore := _drill.leave()
	if restore >= 0 and _owned() and _h.day.pilot == _pilot and _hand.valid(_pilot):
		_hand.restore_slot(_h,restore)
	_pose.unbind()
	_trace.clear()
	_action = Action.new()
	_hand = Hand.new()
	_pilot = null
	_rig = null
	_bound = false
	_put_away = false
	_at = ""
	_site = -1
	_feet = Vector3.INF
	_isle = null
	_career = 0
	_dash = 0.
	_side = 1.
	_last_tick = -1
	_recover_until = 0
	_coach.reset()
	_driver = ""


func begin_frame() -> void:
	_pose.begin_frame()
	if not is_instance_valid(_h) or not is_instance_valid(_h.walker):
		return
	var w = _h.walker
	if w.seated or w.stationary or w.helm_transfer.active or w.transfer.active \
			or not w.walking or not is_instance_valid(w.skeleton):
		suspend()
		if _pilot and (_h.day.pilot != _pilot or not _h.outside or not _owned()):
			clear()


func _bind(p) -> void:
	if _pilot != p or not _hand.valid(p):
		clear()
		_pilot = p
		_hand.bind(p.gear,p.actor)
		if not _hand.valid(p):
			return
		_action.bind(p.gear)
	if _career != p.career.get_instance_id():
		_career = p.career.get_instance_id()
		_action.set_ground(Traits.ground(p.career))
	if _rig != _h.walker.skeleton or not is_instance_valid(_rig) or not _bound:
		suspend()
		_rig = _h.walker.skeleton
		_bound = is_instance_valid(_rig) and _pose.bind(_rig,_h.walker.behavior)


func _exit_zone() -> void:
	_driver = ""
	_put_away = false
	suspend()
	var slot := _drill.leave()
	if _at in FIELD and _hand.valid(_pilot):
		# Session effects (marks, coating, pending paths and target identities)
		# must not follow a pilot to another encounter. Keep recovery on a
		# quick exit/re-entry so the boundary is not a faster trigger.
		var old := _action.state()
		var remaining := maxf(old.lock,old.stagger)
		_recover_until = maxi(_recover_until,Time.get_ticks_msec()+ceili(remaining*1000.))
		_action.bind(_hand.gear)
		_career = 0
	if slot >= 0 and _owned() and _pilot == _h.day.pilot:
		_hand.restore_slot(_h,slot)
	_trace.clear()
	_coach.reset()
	_at = ""
	_isle = null
	_site = -1
	_dash = 0.


func _locate() -> bool:
	if not _owned():
		if _pilot: clear()
		return false
	var p = _h.day.pilot
	if _pilot and (_pilot != p or not _hand.valid(p)):
		clear()
	if not _h.outside or _h.walker.vitals.health <= 0. or _h.flight.mode != _h.flight.Mode.BERTH:
		if _at != "": _exit_zone()
		return false
	var isle = _h.day.grounds() if _h.day.ashore() else null
	var position: Vector3 = _h.walker.global_position
	var feet: Vector3 = isle.origin.to_local(position) if isle else Vector3.INF
	var place := ""
	if isle:
		place = Drill.place(feet)
	elif _h.flight.get("machines") and _h.flight.trails.get(_h.visit_berth()) is Bridge.Machine \
			and _h.flight.trails[_h.visit_berth()] in _h.flight.machines:
		var m = _h.flight.trails[_h.visit_berth()]
		if Bridge.nearby(_h,m) and (not _driver.is_empty() or Bridge.permitted(_h,m)):
			place = "circuit"
	else:
		place = Trace.Field.where(_h)
	if place == "wild" and _h.kit.slot not in [3,4]:
		place = ""
	var site: int = _h.visit_berth()
	if _at != "" and (_at != place or _site != site or _isle != isle \
			or (_at in PRACTICE and _drill.owns(p.gear) and not Lessons.admits(p.course,_at)) \
			or _drill.invalidated(p.gear) or _drill.owns(p.gear) and not _drill.here(p.gear,isle,place)):
		# Finish the fitting only on an actual walk out of the marked yard.
		# A map change, a different pilot, or a ship transfer wins.
		var slip = _h.day.get("tryout")
		var back_to_shop: bool = slip != null and isle != null and isle == _isle and _site == site \
				and place != _at and _h.day.chosen == _at and slip.return_due(p.actor,_at)
		_exit_zone()
		if back_to_shop:
			_h.day.set_destination("smith")
	if place.is_empty() or (p.gear.in_range() and not _drill.owns(p.gear)):
		return false
	if _at.is_empty() and place in FIELD and _h.kit.slot in [1,2,_h.kit.WAND] \
			and (_h.kit.held or _h.kit.charging or _h.walker.field_aiming):
		return false
	_bind(p)
	if not _hand.valid(p):
		clear()
		return false
	if _at.is_empty():
		_hand.arrived()
	_feet = feet
	_at = place
	_site = site
	_isle = isle
	return true


func _ready() -> bool:
	if not _locate() or not _free() or not _bound:
		suspend()
		return false
	if not _engaged:
		_controls.wait_for_release()
		# Re-establish only the visible hand after a menu, never a pending hit.
		if _at in PRACTICE and _drill.owns(_hand.gear):
			_drill.expect()
	_engaged = true
	_controls.sync(_h.desktop_input)
	_gain = clampf(float(_h.preferences.values.get("Effect intensity",100.))*.01,0.,1.)
	if _at in PRACTICE and not _wheel.opened():
		_offer_lesson()
	return true


func _offer_lesson() -> void:
	# Input may precede the first pose sample at the line. Issue the same
	# loan on either path, without synthesising Aim, Fire or a draw receipt.
	if not Drill.station_at(_at,_feet):
		_put_away = false
		return
	var w = _h.walker
	if _put_away or _hand.gear.in_range() or not Lessons.teaching(_pilot.course,_at) \
			or w.require_neutral or not w.is_on_floor() or w.motor.gait in ["roll","bullet_jump","jetpack"] \
			or _h.kit.held or _h.kit.charging:
		return
	_borrow(0,Drill.first_slot(_at))


func _fail_save() -> void:
	suspend()
	_coach.notice("save")


func _commit_choice(changed: bool) -> bool:
	if changed and _at in FIELD:
		_writing = true
		var saved := _hand.publish(_h)
		_writing = false
		if not saved:
			_fail_save()
			return false
	_hand.forget()
	if changed:
		_selected()
	return changed


func _selected() -> void:
	_h.kit.cancel_use()
	_aim = false
	_steady = 0.
	_hand.show_item(_h,true)
	_drill.expect()
	if _at in PRACTICE:
		_coach.request_round(_pilot.course,_at)
	_h.sound.quay.prepare(_hand.gear.current().sku)
	_coach.notice("")


func _borrow(page: int, index: int) -> bool:
	if _at not in PRACTICE or not _isle or not _owned() or _h.day.pilot != _pilot \
			or not _hand.valid(_pilot) or not _free() or _h.kit.held or _h.kit.charging:
		return false
	var previous := _action.state() if _drill.owns(_hand.gear) else {}
	if not _drill.borrow(_hand.gear,_isle,_at,page,index,_h.kit.slot,_pilot.world,_h.day):
		return false
	if not previous.is_empty():
		# The wheel cancels the move before opening. Scrolling may switch
		# between the two rounds of a burst, before cancellation.
		var remaining := maxf(previous.lock,previous.stagger)
		if previous.phase in ["active","recovery"] and not previous.move.is_empty():
			remaining = maxf(remaining,previous.move.duration-previous.elapsed)
		_recover_until = maxi(_recover_until,Time.get_ticks_msec()+ceili(remaining*1000.))
	_put_away = false
	_trace.clear(false)
	_action.set_ground(Traits.ground(_pilot.career))
	if not _drill.comparison and not _drill.carbine_only:
		_drill.start_work(_action)
	_selected()
	return true


func _selection(tap: bool, index: int, page: int, changed := false) -> void:
	var kit := _hand.gear
	if _at == "circuit":
		# Arriving with a driver in the belt must never displace an active
		# scanner. Draw it only on a tap or a selection from the wheel.
		if tap and not _driver.is_empty():
			_driver = ""
			suspend()
			return
		if tap:
			_hand.checkpoint()
			changed = kit.choose(Bridge.equipped(kit))
		var draw := tap or index >= 0
		if changed and not _commit_choice(true):
			return
		_hand.forget()
		if draw and kit.current().sku == "ion" and kit.hand() in kit.slots():
			_driver = kit.hand()
			if not changed:
				_selected()
		return
	if _at in PRACTICE and (not _drill.owns(kit) or _drill.page != page \
			or (_drill.carbine_only and (tap or index > 0))):
		if tap:
			var sample := Tryout.suggested(_h.day,_at)
			page = sample.get("page",0)
			index = sample.get("index",2 if _drill.carbine_only else Drill.first_slot(_at))
		if index >= 0:
			_borrow(page,index)
		return
	if tap:
		_hand.checkpoint()
		changed = kit.swap()
		if not changed:
			var fallback := 0 if kit.current().sku not in Drill.GUN else 2
			changed = kit.select_slot(fallback)
	elif _at in PRACTICE and index >= 0:
		changed = kit.select_slot(index)
		# Pointing back at the current weapon is an explicit practice
		# request too. Centre/cancel never reaches a selected slot.
		if not changed and index < kit.slots().size() and kit.slots()[index] == kit.hand():
			_coach.request_round(_pilot.course,_at)
	_commit_choice(changed)


func _cycle(direction: int) -> void:
	var kit := _hand.gear
	if _at in PRACTICE and _drill.carbine_only:
		if Lessons.phase(_pilot.course) != "shot":
			_borrow(0,1 if direction > 0 else Drill.RACKS[0].size()-1)
		return
	if _at in PRACTICE and not _drill.owns(kit):
		_borrow(0,Drill.first_slot(_at))
		return
	var slots := kit.slots()
	var current := slots.find(kit.hand())
	for step in slots.size():
		var next := posmod(current+direction*(step+1),slots.size())
		if slots[next] == "" or slots[next] == kit.hand():
			continue
		# Even a round trip between two physics ticks ends the old press.
		_heavy_item = ""
		_action.cancel()
		_trace.clear(false)
		_hand.checkpoint()
		_commit_choice(kit.select_slot(next))
		return


func _open(e: InputEvent) -> void:
	if _at in PRACTICE and Lessons.phase(_pilot.course) == "shot":
		# One issued gun. Only a completely spent loan can be exchanged
		# here. A partial magazine still uses the real reload action.
		if not _drill.owns(_hand.gear) or (_drill.exhausted() and _action.state().phase == "idle"):
			_borrow(0,0)
		return
	if _action.state().quick:
		_stay()
		return
	_action.cancel()
	_trace.clear(false)
	_hand.forget()
	_h.kit.cancel_use()
	_h.sound.quay.tension({})
	_aim = false
	_heavy_item = ""
	_holding = ""
	_guard = false
	_stride_time = 0.
	_drill.spar(false)
	var sample := Tryout.suggested(_h.day,_at) if _at in PRACTICE else {}
	_wheel.begin(_h,e,_at if _at in PRACTICE else "",sample.get("page",_drill.page),_controls,
		"ion" if _at == "circuit" else "")


func _wheel_input(e: InputEvent) -> bool:
	if e.is_action("pause_ship") or e.is_action("quick_ship") or e.is_action("personal_inventory"):
		suspend()
		return false
	if not _wheel.accepts(e):
		return true
	if _wheel.source_matches(e) and not e.is_pressed():
		var at := _at if _at in PRACTICE else ""
		var canceled: bool = (e is InputEventScreenTouch or e is InputEventMouseButton) and e.canceled
		var valid := not canceled and _wheel.valid(_hand.gear,at)
		if valid and at == "":
			_hand.checkpoint()
		var result := _wheel.finish(not valid,valid and at == "")
		_controls.cancel()
		_controls.wait_for_release()
		if valid:
			_selection(result.tap,result.index,result.page,result.changed)
		return true
	var cancel := e is InputEventKey and (e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"))
	if e is InputEventJoypadButton and e.pressed:
		cancel = _h.prompts.button_name(e.button_index) == _h.prompts.menu_key(false)
	if cancel:
		_wheel.finish(true)
		_controls.cancel()
		_controls.wait_for_release()
		return true
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		_wheel.motion(e)
		return _wheel.visible
	if _wheel.visible and e.is_pressed() and not e.is_echo():
		match _controls.identify(e):
			"previous","side": _wheel.turn(-1)
			"next","dodge": _wheel.turn(1)
	return true


func _context(held := false) -> Dictionary:
	var w = _h.walker
	var moving := clampf(w.motor.actual_speed/maxf(.1,w.motor.run_speed),0.,1.)
	return {"zone":"range" if _at in PRACTICE else "field","aiming":_aim,
		"airborne":not w.is_on_floor(),"motion":moving,"dashing":_dash > 0.,
		"sliding":w.motor.gait == "slide","steady":_steady,"held":held,
		"energy":100. if _at in PRACTICE else w.vitals.energy}


func _permitted(command: String, sku: String) -> bool:
	if _at == "circuit":
		var kit := _hand.gear
		return sku == "ion" and not kit.in_range() and _driver == kit.hand() and _driver in kit.slots() \
				and (command == "reload" or command == "alt" and Bridge.permitted(_h,_h.island_trail()))
	if _at in FIELD:
		return not _hand.gear.in_range() and (_at != "wild" or (sku in ["pulse","prism"] \
				and command in ["primary","alt","reload"] and not (sku == "prism" and command == "alt")))
	if not _drill.here(_hand.gear,_isle,_at) or not Lessons.admits(_pilot.course,_at):
		_coach.notice("borrow")
		return false
	if _drill.carbine_only and command in ["quick","dodge"]:
		return false
	var blade := command == "quick" or Catalog.profile(sku).family == "melee"
	if command == "dodge":
		blade = true
	if blade:
		if _at == "ring" and Drill.on_mat(_feet):
			return true
		if _at == "range" and not _drill.comparison and _h.walker.is_on_floor() \
				and Drill.Contact.at_pivot(_feet) and command in ["quick","light","primary"]:
			var kit := _hand.gear
			var edge: String = kit.item(kit.quick_id()).get("sku","") if command == "quick" else sku
			if edge in Drill.STEEL:
				return true
		_coach.notice("mat")
		return false
	if _at == "range" and Drill.Contact.at_line(_feet) and _h.walker.is_on_floor():
		return true
	_coach.notice("line")
	return false


func _stay() -> void:
	_hand.checkpoint()
	if _action.stay():
		_quick = -1.
		_commit_choice(true)


func _start(command: String, owner := "") -> bool:
	var kit := _hand.gear
	var item := kit.current()
	if not _permitted(command,item.sku):
		return false
	if (_at in FIELD or _at in PRACTICE) and Time.get_ticks_msec() < _recover_until:
		_coach.notice("stagger")
		return false
	if not _armed and item.sku != "hands" and command != "quick" and _at not in PRACTICE:
		return false
	if _guard and command != "block":
		_action.cancel()
		_guard = false
	if _at in FIELD:
		_hand.checkpoint()
	if not _action.begin(command,_context(owner != "")):
		if _action.reason not in ["busy","recovery"]:
			_coach.notice("reserve" if _at in PRACTICE and _action.reason == "no_reserve" else _action.reason)
		return false
	_coach.notice("")
	if _at in PRACTICE:
		_coach.request_round(_pilot.course,_at)
		# A rejected draw can be witnessed on the next real action. Never
		# retry a write every tick or replay the previous contact.
		_drill.expect()
	if _at == "ring":
		_drill.spar(true)
	_holding = owner
	_guard = command == "block"
	if command == "quick" and _action.state().quick:
		_quick = 0.
		_h.kit.cancel_use()
		_h.sound.quay.prepare(kit.current().sku)
		_aim = false
	return true


func _down(id: String) -> void:
	var kit := _hand.gear
	var sku: String = kit.current().sku
	var gun := Catalog.profile(sku).family == "ranged"
	var state := _action.state()
	var air: bool = not _h.walker.is_on_floor()
	match id:
		"previous","next":
			_cycle(1 if id == "next" else -1)
		"aim":
			if gun:
				_aim = true
				if _at == "range":
					_coach.request_round(_pilot.course,_at)
			else:
				_start("block",id)
		"fire":
			if gun:
				_start("primary",id)
			elif state.riposte > 0.:
				_start("riposte")
			elif _guard:
				_start("lunge")
			elif _dash > 0. or _h.walker.motor.gait == "slide":
				_start("dash")
			else:
				_start("air" if air else "light")
		"strike":
			if gun or sku in Catalog.TOOLS:
				_start("quick")
			elif state.quick:
				_start("light")
			else:
				_start("launch" if _guard else "alt")
		"heavy":
			if gun:
				_start("alt",id)
			elif air:
				_start("plunge")
			elif _guard:
				_start("finish")
			else:
				_heavy_item = kit.hand()
				_heavy_time = 0.
		"reload":
			_start("reload" if gun else "parry")
		"dodge":
			_start("dodge")
		"side":
			_side = -_side


# A quick blade can return to a bow before the tap/hold decision. Never
# reinterpret the blade's button as a charge on the restored weapon.
func _pending_heavy() -> bool:
	if _heavy_item != "" and _heavy_item != _hand.gear.hand():
		_heavy_item = ""
	return _heavy_item != ""


func _up(id: String) -> void:
	if id == "aim":
		_aim = false
		if _guard:
			_guard = false
			_action.cancel()
	if id == "strike":
		_quick = -1.
	if id == "heavy" and _pending_heavy():
		_heavy_item = ""
		_start("heavy")
	if id == _holding:
		_action.release()
		_holding = ""


func _route(id: String, e: InputEvent) -> bool:
	if id == "":
		return false
	var kit := _hand.gear
	var loan := _drill.owns(kit)
	if _at == "circuit" and not _controls.held.has(id):
		if id == "swap":
			if _h.kit.charging or _h.kit.held:
				return false
		elif _driver.is_empty() or id not in ["aim","heavy","reload","side","fire"]:
			return false
	if _at == "wild" and id not in ["fire","aim","heavy","reload","side"]:
		return false
	var tool: bool = kit.current().sku in Catalog.TOOLS
	if id == "reload" and not _controls.held.has(id) and e is InputEventJoypadButton and _h._station() != "":
		return false
	if id in ["swap","previous","next"]:
		if tool and (_h.kit.charging or _h.kit.held):
			return false
	elif not _controls.held.has(id):
		if _at in PRACTICE and not loan:
			return false
		if tool and (id != "strike" or _h.kit.charging or _h.kit.held):
			return false
		if _at == "wild" and kit.current().sku not in ["pulse","prism"]:
			return false
		if not _armed and not loan and kit.hand() != "hands" and not tool:
			return true
	var edge := _controls.edge(id,e)
	if id == "fire" and (edge < 0 or not e.is_pressed() and not _controls.held.has(id)):
		# The previous SDK tool may have latched this same physical trigger.
		_h.kit.trigger_latched = false
	if edge < 0:
		_up(id)
	elif edge > 0 and not _h.walker.require_neutral:
		if id == "swap":
			_open(e)
		else:
			_down(id)
	# A ribbon swap normally gives its release to the wheel. Exchanging
	# the empty lesson gun is immediate, so no wheel will clear this press.
	if _at in PRACTICE and id == "swap" and edge > 0 and not _wheel.opened() \
			and (e is InputEventScreenTouch or e is InputEventMouseButton):
		_controls.held.erase(id)
	return true


func handle(event: InputEvent) -> bool:
	if not is_instance_valid(_h) or not is_instance_valid(_wheel):
		return false
	if event.is_action("pause_ship"):
		suspend()
		return false
	if not _wheel.opened() and not (event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventScreenTouch or Controls.pad_event(event)):
		return false
	if event is InputEventJoypadMotion and event.axis not in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		return false
	if not _ready():
		return false
	if _wheel.opened():
		return _wheel_input(event)
	if _at in PRACTICE and (not Lessons.admits(_pilot.course,_at) \
			or (not _drill.owns(_hand.gear) and not Drill.station_at(_at,_feet))):
		return false
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event is InputEventMouseButton:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return false
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				var scroll := Activity.wheel(event)
				if scroll and _at not in ["wild","circuit"] and (_at in FIELD or _drill.owns(_hand.gear)):
					_cycle(scroll)
					return true
				return _route(_controls.identify(event),event)
			if event.button_index != MOUSE_BUTTON_LEFT:
				return false
		if _at != "wild" and event.pressed and _h.kit.badge.is_visible_in_tree() \
				and _h.kit.badge.get_global_rect().has_point(event.position):
			_open(event)
			return true
		return _route(_coach.pointer(event,_h.training),event)
	return _route(_controls.identify(event),event)


func shortcut(id: String) -> bool:
	if id not in ["reload","fire"] or not _ready() or not active() or _wheel.opened() \
			or _h.kit.slot != 3 or _hand.gear.current().sku != "pulse" or _at not in FIELD:
		return false
	if id == "fire" and _aim:
		return _start("primary")
	if id == "reload" and _h._station() == "":
		return _start("reload")
	return false


# Day forwards the result of its single local Grounds.step. The practice
# partner also checks that reply() belongs to that exact physics tick.
func receive(blow: Dictionary) -> void:
	if _engaged and _at == "ring" and _free() and _owned() and _hand.valid(_h.day.pilot):
		_drill.receive(blow)


# This is for a real hostile strike that has passed the encounter's distance,
# line-of-sight and mobility tests. The encounter remains the owner of damage.
func defend(origin: Vector3, power: float) -> float:
	if not active() or _at not in ["rift","crown"] or not _owned() or _hand.gear.in_range() \
			or not origin.is_finite() or not is_finite(power) or power <= 0. \
			or Trace.Field.where(_h) != _at:
		return power
	var w = _h.walker
	var angle := Drill.angle(-w.camera.global_basis.z,w.up_direction,origin-w.global_position)
	var result := _action.defend(angle,power)
	if result.ok:
		_feedback(result,w.global_position+w.up_direction*.91)
		return result.received
	if power >= 30.:
		_action.stagger(.24)
		_trace.clear(false)
		_unhold()
	return power


# EchoEncounter emits only after Combat accepted channel and assigned the
# local cast. Mixed elements and unconfirmed network requests grant no coat.
func _paid_cast(form: int, charge: int) -> void:
	if not _engaged or _at != "rift" or not _owned() or not _hand.valid(_h.day.pilot):
		return
	var encounter = _h.echoes
	if encounter.shared() or encounter.on_crown():
		return
	var cast: Spell = encounter.local_spell
	if not cast or cast.form != form or cast.charge != charge or cast.element < 0 \
			or cast.element >= Spell.ELEMENTS.size():
		return
	coat(Spell.ELEMENTS[cast.element].to_lower(),Spell.Fields.LIFE*Spell.STEP)


func coat(element: String, seconds: float) -> bool:
	return _ready() and _at in ["rift","crown"] and _pilot.course.has_wand() \
			and _hand.gear.current().sku == "wand" and _h.kit.slot == _h.kit.WAND \
			and _action.coat(element,seconds)


func _buzz(strength: float, duration: float) -> void:
	var pad := _controls.device
	if _gain <= 0. or strength <= 0. or pad < 0 or not _h.prompts.gamepad \
			or pad not in Input.get_connected_joypads():
		return
	var level := clampf(strength*_gain,0.,1.)
	Input.start_joy_vibration(pad,level*.68,level*.42,duration)


func _feedback(result: Dictionary, at: Vector3) -> void:
	if result.get("ok",false):
		_h.sound.quay.practice(result,at)
		_buzz(.55,.074)
		_coach.notice(result.reaction)
	elif result.get("reason") in ["timing","angle"]:
		_coach.notice(result.reason)


func _wind(dt: float) -> void:
	if _pending_heavy():
		_heavy_time += dt
		if _heavy_time >= LONG_PRESS:
			_heavy_item = ""
			_start("charge","heavy")
	if _quick >= 0.:
		_quick += dt
		if _quick >= LONG_PRESS:
			_quick = -1.
			if _action.state().quick:
				_stay()
	var w = _h.walker
	_steady = minf(1.,_steady+dt*2.) if _aim and w.motor.actual_speed < .18 and w.is_on_floor() else 0.
	_dash = maxf(0.,_dash-dt)
	if w.motor.gait == "slide" or w.motor.started_mobility in [&"air_dash",&"roll"]:
		_dash = .32


func _begin_stride(e: Dictionary) -> void:
	# The side pad is struck from the marked firing stance.
	if is_zero_approx(e.stride) or _at == "range":
		return
	var w = _h.walker
	var direction := Vector3.ZERO
	if e.mode == "dodge":
		# Standing evasion ducks at the waist. Moving evasion follows the
		# current travel direction and never picks an arbitrary ledge.
		direction = w.motor.ground_velocity
	else:
		direction = -w.camera.global_basis.z
	_stride_time = .26 if e.mode == "dodge" else .19
	_stride = direction.slide(w.up_direction).normalized()*e.stride/_stride_time


func _step_stride(dt: float) -> void:
	if _stride_time <= 0.:
		return
	var w = _h.walker
	var motion := _stride*minf(dt,_stride_time)
	_stride_time -= dt
	if motion.is_zero_approx() or not w.is_on_floor() or w.motor.gait in ["slide","roll"]:
		_stride_time = 0.
		return
	var next: Vector3 = w.global_position+motion
	var up: Vector3 = w.up_direction
	var floor_hit: Dictionary = _h.kit.obstruction(next+up*.28,next-up*.36)
	if floor_hit.is_empty() or floor_hit.normal.dot(up) < .75 \
			or _at == "ring" and not Drill.on_mat(_isle.origin.to_local(next)) \
			or w.move_and_collide(motion) != null:
		_stride_time = 0.


# Only a host receipt may light the hit marker for a shared weapon.
func confirmed_weapon(result: Dictionary) -> void:
	if not _engaged or _at not in ["crown","rift"] or not _owned() or not _hand.valid(_h.day.pilot): return
	if result.ok:
		_buzz(result.feedback,.062)
		_coach.impact(result)
	else:
		_coach.notice(result.reason)


func _events(events: Array, state: Dictionary, before: Dictionary, old_move: Dictionary,
		pulse: Dictionary) -> void:
	var kit := _hand.gear
	var w = _h.walker
	var audio = _h.sound.quay
	var actual := _pose.actual()
	if actual.get("raise_weight",0.) >= .999 and actual.sku == kit.current().sku:
		if _shown != kit.hand():
			_shown = kit.hand()
			audio.practice({"kind":"draw","sku":actual.sku})
			if _at in PRACTICE and _drill.owns(kit) and _h.day.get("tryout") \
					and _h.day.chosen == _at and Tryout.allowed(_pilot.course,actual.sku):
				_h.day.tryout.shown(_pilot.actor,_at,_drill.page,kit.current())
		_drill.raised(_h.day,_feet,actual)
	for e: Dictionary in events:
		audio.practice(e)
		match e.kind:
			"guard","release":
				if e.sku == "pulse" and _at in FIELD and _h.hare.is_visible_in_tree() \
						and _h.hare.animal.visible and w.global_position.distance_to(_h.hare.animal.global_position) < 7.:
					_h.hare.spook()
				_begin_stride(e)
				if e.mode == "sweep":
					_buzz(.21 if e.effect != "breaker" else .52,.065)
			"shot","sweep","flight":
				if e.kind == "shot" and e.pellet == 0:
					if _at == "range":
						_drill.fired(_h.day,_feet,e)
					_buzz(e.feedback,.054)
				var result := _trace.discharge(_h,e,pulse,_gain) if _at == "circuit" else \
						_trace.resolve(_h,_action,_pose,_drill,_feet,e,old_move,_isle,_at,_gain)
				if result.get("ok",false):
					_buzz(result.feedback,.062)
					_coach.impact(result)
				elif result.get("reason","") in ["blocked","range","stance","weak_point","authority"]:
					_coach.notice(result.reason)
			"reload":
				if _at == "range":
					_drill.loaded(_h.day,_feet,e,before)
				_coach.notice("loaded")
			"stop":
				_coach.notice(e.reason)
			"stay","return":
				_quick = -1.
				_drill.expect()
			"ready":
				if _trace.hit(e.swing):
					continue
				if e.mode == "sweep" and _at == "ring":
					_coach.miss()
				elif _at == "range" and e.mode not in ["reload","projectile","return"] \
						and e.sku in Catalog.IDS and _action.reason not in ["hot","empty"]:
					_coach.miss(true)
	if _at == "ring":
		var r := _drill.defend(_h.day,_action,_feet,-w.camera.global_basis.z,actual)
		if not r.is_empty():
			_feedback(r,r.get("position",w.global_position))
	if _at in PRACTICE and _drill.take_save_failure():
		_coach.notice("save")
	audio.tension(state)


func _action_step(dt: float) -> bool:
	var kit := _hand.gear
	var w = _h.walker
	var previous := _action.state()
	# Powering a lift changes the target to the next floor. The released
	# single ray cannot strike twice. Finish recovery without dropping Aim.
	var following: bool = _at == "circuit" and previous.move.get("effect") == "bridge" \
			and previous.phase in ["active","recovery"]
	if not previous.move.is_empty() and not following and not _permitted(previous.move.command,previous.move.sku):
		_cancel()
		previous = _action.state()
	if not previous.move.is_empty() and _at in FIELD:
		_hand.checkpoint()
	var before := kit.current() if previous.phase == "reload" else {}
	var motion := _context()
	var shared: bool = _at in ["rift","crown"] and (_h.echoes.on_crown() or _h.echoes.shared())
	if shared and not _trace.field.relay.prepare(_h,_action,previous,motion):
		_coach.notice("limit")
		return true
	var events := _action.advance(dt,motion)
	_writing = true
	# A bridge is a single instantaneous ray. Its release pose is needed
	# before committing so the cell and the remote link save as one.
	var emission := {}
	if _at == "circuit":
		for e: Dictionary in events:
			if e.kind == "shot":
				emission = e
	var saved := not emission.is_empty() or _hand.settle(_h,events)
	_writing = false
	if not saved:
		_fail_save()
		return false
	var state := _action.state()
	if state.move.is_empty():
		if emission.is_empty():
			_hand.forget()
		_holding = ""
		_guard = false
	_hand.show_item(_h)
	var item := kit.current()
	var weapon: bool = item.sku not in Catalog.TOOLS and (item.sku != "hands" or not state.move.is_empty())
	if not weapon and events.is_empty() and _at == "wild":
		_coach.hide(_h)
		_pose.stow()
		return false
	var ranged := Catalog.profile(item.sku).family == "ranged"
	var aiming := _aim and ranged
	if weapon:
		_coach.view(_h,item,state,aiming,_side,dt)
	var camera: Transform3D = w.camera.get_camera_transform()
	var target := Trace.sight(_h,_isle,_at,camera) if ranged else Vector3.INF
	var occupied := _pose.update(dt,kit,state,events,-camera.basis.z,w.up_direction,
		{"target":target,"side":_side,"aiming":aiming,"camera":w.camera if w.sight.active else null})
	var pulse := {}
	if not emission.is_empty():
		pulse = _trace.probe(_h,_action,_pose,emission)
		_writing = true
		if pulse.result.ok:
			saved = _h.island_trail().connect_relay(_h,pulse.index,_hand.settle.bind(_h,events))
		else:
			# As in the gallery, a shot that misses is still a shot.
			saved = _hand.settle(_h,events)
		_writing = false
		if not saved:
			_hand._rollback(_h,0.)
			_fail_save()
			return false
	if shared:
		_trace.field.relay.settled(_h,_pose,events,Trace._covered)
	_events(events,state,before,previous.move,pulse)
	if occupied:
		w.sight.hide()
		_coach.readout(_h,item,state,_controls)
	else:
		_shown = ""
		_coach.hide(_h)
	return occupied


# One call from the carry branch in Walker, never twice in Home and Walker.
func tick(delta: float) -> bool:
	if not is_finite(delta) or delta <= 0.:
		return false
	var frame := Engine.get_physics_frames()
	if _last_tick == frame:
		return active()
	if not _ready():
		return false
	_last_tick = frame
	_controls.neutral()
	if _controls.device >= 0 and _controls.device not in Input.get_connected_joypads():
		suspend()
		return false
	var w = _h.walker
	if w.motor.gait in ["roll","bullet_jump","jetpack"] or delta > .32:
		suspend()
		return false
	if w.require_neutral:
		# The stock ring waits for both sticks. Preserve an explicit selection
		# until it can actually be drawn, without advancing a held attack.
		if _armed or not _action.state().move.is_empty():
			suspend()
		return false
	_coach.tick(delta)
	_trace.tick(delta)
	if _wheel.opened():
		_wheel.tick(delta)
		if _wheel.visible:
			_coach.hide(_h)
			_drill.spar(false)
			_pose.stow()
			_armed = false
			return false
	if _at in PRACTICE:
		if not _drill.owns(_hand.gear):
			return false
		if _h.kit.slot != 0:
			# A deliberate selection in the stock utilities ring (D-pad Down)
			# takes the hands back. Keep the tool just chosen, not the older one.
			suspend()
			_drill.leave()
			_put_away = true
			return false
		if _at == "ring" and not Drill.on_mat(_feet):
			_drill.spar(false)
		elif _at == "ring" and not _drill.awaiting_blow() and Drill.at_guard(_feet) \
				and Lessons.phase(_pilot.course) == "guard" and w.is_on_floor():
			# Returning from a menu or another visit starts a fresh visible
			# wind-up. No second cut or preliminary block is required.
			_drill.spar(true)
	elif _at == "circuit":
		if _driver.is_empty():
			return false
		if _h.kit.slot != 0 or _driver != _hand.gear.hand() or _driver not in _hand.gear.slots():
			_driver = ""
			suspend()
			return false
	elif not _hand.sync_sdk(_h,_at == "wild"):
		_fail_save()
		return false
	_wind(delta)
	if not _engaged:
		return false
	var shifted := _stride_time > 0.
	_step_stride(delta)
	if _isle:
		_feet = _isle.origin.to_local(w.global_position)
	if _at in FIELD and shifted and Trace.Field.where(_h) != _at:
		_exit_zone()
		return false
	_armed = _action_step(delta)
	return _armed


func hint(ribbon) -> bool:
	if not _engaged or not _owned() or not _free() or _wheel.visible or _at == "wild" \
			or not _hand.valid(_h.day.pilot) or not _bound:
		return false
	if _at == "circuit":
		if _h._station() != "" or _h.kit.held or _h.kit.charging:
			return false
		return _coach.socket_hint(ribbon,_h,_controls,_driver.is_empty())
	if _at in FIELD and not active():
		return false
	return _coach.hint(ribbon,_h,_controls,_at,_feet,_drill,_action.state())
