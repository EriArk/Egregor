# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The academy is a port in the existing game. Home retains input ownership,
## the walker's locomotion, station lookup, talk pages, pause and save signals.
const Pilot = preload("profile.gd")
const Deck = preload("../school_deck/inspection.gd")
const Trial = preload("../school_flight/trial.gd")
const Grounds = preload("grounds.gd")
const Recess = preload("../campus_break/recess.gd")
const Visits = preload("../threshold_life/studio_visits.gd")
const Channel = Pilot.Channel
const Site = Grounds.Site
const AcademyWalls = preload("../nearshore_arch/walls.gd")
const Guide = Pilot.Course.Guide
const Story = preload("../academy_day/chapter.gd")
const Link = preload("../nearshore_net/link.gd")
const Desk = preload("desk.gd")
const Presentation = preload("../pilot_card/presentation.gd")
const Opening = preload("opening.gd")
const Traits = preload("../pilot_traits/effects.gd")
const PREFIX := "academy/"
const TALK_RANGE := 2.22

var h
var pilot: Pilot
var desk := Desk.new()
var deck := Deck.new()
var trial := Trial.new()
var tryout := preload("../school_range/tryout.gd").new()
var _restore_watch := false
var fixtures := preload("fixtures.gd").new()
var chosen := ""
var _temporary := false
var _guiding := false
var _reach_retry := 0.
var suit := preload("../school_suit/practice.gd").new()
var opening := Opening.new()
var _sync_in := 0.
var _ward := 0
var _page := {}
var _story := {}
var _onboard_story := {}
var _previous := 0
var _next_route := ""
var _welcome := false
var _cast := {}
var _revision := 0

func setup(home) -> void:
	h = home
	desk.bind(h)
	deck.setup(h)
	deck.accepted.connect(_ship_proof)
	trial.direct_controls = true
	trial.accepted.connect(_ship_proof)
	deck.save_failed.connect(_ship_retry)
	trial.save_failed.connect(_ship_retry)
	h.flight.landing.clamped.connect(trial.clamped)
	h.flight.yard_interlock = launch_interlock
	if h.sound.enabled:
		h.sound.quay.bind(h.sound)

func bind_pilot() -> void:
	tryout.reset()
	_temporary = false
	_guiding = false
	chosen = ""
	var link := Link.new()
	link.arm(h.avatar_client)
	if not h.store.bind_pilot(h.flight.avionics.world,link):
		link.arm(null)
		Traits.sync(h.walker.vitals,null)
		return
	pilot = h.store.pilot
	pilot.authorized = owns
	pilot.commit = _save
	h.fitting.uniform_save = pilot.change_uniform
	if pilot.course.completed("register"):
		h.fitting.equipped_set = pilot.card.uniform
	_sync_in = .45
	_restore_watch = true
	suit.bind(self)
	h.walker.school_suit = suit
	_refresh()

func ready() -> bool:
	return pilot != null and pilot.active()

func in_school() -> bool:
	return pilot != null and not pilot.course.graduated and not h.crew.bridge.guest

func owns(profile: String, actor: String) -> bool:
	if not pilot or not is_instance_valid(h) or h.profile != profile or pilot != h.store.pilot \
			or not h.store.writable or pilot.world != h.flight.avionics.world \
			or h.flight.remote_helm or h.crew.bridge.guest:
		return false
	return Pilot.identity(h.avatar_client,profile) == actor

func _save() -> bool:
	if not owns(pilot.profile,pilot.actor):
		return false
	if not h.store.save(h.rows):
		h.notify(h.store.error)
		return false
	_revision += 1
	return true

func detach() -> void:
	tryout.reset()
	_restore_watch = false
	trial.leave()
	deck.detach()
	if is_instance_valid(h) and h.get("kit") and h.kit.get("works"):
		h.kit.works.clear()
	if not pilot:
		return
	var isle := grounds()
	if isle:
		isle.tram.cancel()
	suit.detach()
	h.walker.school_suit = null
	h.fitting.uniform_save = Callable()
	desk.clear()
	chosen = ""
	_temporary = false
	_guiding = false
	_reach_retry = 0.
	opening.leave(h,grounds())
	if pilot.gear.in_range():
		pilot.gear.end_range()
	if pilot.link:
		pilot.link.arm(null)
	pilot.authorized = Callable()
	pilot.commit = Callable()
	pilot = null
	_welcome = false
	_previous = 0
	_ward = 0
	_revision = 0
	_cast.clear()
	_page.clear()
	_story.clear()
	_onboard_story.clear()
	_next_route = ""

func grounds() -> Grounds:
	var isle: Grounds = h.flight.nearshore
	if isle and isle.ready and is_instance_valid(isle.origin) and not isle.origin.is_queued_for_deletion():
		return isle
	return null

func ashore() -> bool:
	return h.outside and h.flight.mode == h.flight.Mode.BERTH and h.visit_berth() == Channel.BERTH

func parked() -> bool:
	return h.flight.mode == h.flight.Mode.BERTH and h.flight.berth == Channel.BERTH

func enter() -> void:
	if not in_school() or not ready() or not parked() or h.outside or h.store.shore_berth >= 0 \
			or not h.store.recall.is_empty() or pilot.anchor in ["deck","flight"]:
		return
	h._outside(true)
	var isle := grounds()
	if not isle:
		h._outside(false)
		return
	h.studio.set_exit_height(h.flight.GROUND_Y)
	_setup_island(isle)
	opening.arrive(h,isle,pilot)
	_welcome = not pilot.course.completed("rise")
	# The returning walker has just been moved to the recorded anchor.
	if not _welcome and not chosen.is_empty():
		_guiding = false

func _setup_island(isle: Grounds) -> void:
	if _ward != isle.get_instance_id():
		_temporary = false
	_guiding = false
	_ward = isle.get_instance_id()
	fixtures.bind(isle)
	h.sound.quay.locate(isle.portal,isle.yard.points)
	_refresh()
	_present(isle)

func refresh_guide() -> void:
	if not ready():
		return
	if _temporary and chosen == pilot.anchor and not tryout.leads(pilot.actor,chosen):
		_temporary = false
	_refresh()
	var isle := grounds()
	if isle:
		_present(isle)

func _refresh() -> void:
	if pilot.active():
		Traits.sync(h.walker.vitals,Traits.current(h))
	_previous = pilot.course.get_instance_id()
	_page = pilot.course.current()
	_story = Story.heading(_page, pilot.course) if not _page.is_empty() else {}
	_onboard_story = _story
	if not _story.is_empty() and pilot.course.completed("match_hull") and not pilot.course.chapter_done("pilot"):
		_onboard_story = Story.heading({"chapter":"ship", "landmark":Guide.text(Guide.LANDMARKS.flight)}, pilot.course)
	_next_route = _page.get("place","")
	if not _temporary and not _guiding:
		chosen = pilot.route.get("stop","")

func _present(isle: Grounds) -> void:
	isle.update_order(pilot.world,pilot.world.keel.display(pilot.actor),parked())
	isle.lab.sync(pilot.course,h.study.carried(),pilot.career)
	if ashore():
		_resume_route(isle)

static func _destination(goal: String) -> bool:
	return goal in Site.BUILDINGS or goal in Site.OUTDOORS or goal in Site.District.ENTRIES

func _untrack(isle: Grounds) -> void:
	isle.trail.destination = -1
	isle.trail.next_step = Vector3.INF

func _resume_route(isle: Grounds, closed := "") -> void:
	if opening.busy() or not pilot.course.completed("rise") or not ready():
		return
	var previous := chosen
	var stop: String = pilot.route.get("stop","")
	if not stop.is_empty() and (stop == closed or not _destination(stop) or not isle.trail.stops.has(stop) \
			or stop == "deck" and not parked()):
		pilot.route = {}
		closed = stop
	if not _temporary:
		chosen = pilot.route.get("stop","")
	# A reused trail may still point at the right stop from the wrong
	# starting position. Recompute its first leg once on returning ashore.
	if not _guiding and not chosen.is_empty():
		_untrack(isle)
	_guiding = true
	if not chosen.is_empty():
		guide(isle,chosen)
	elif pilot.route.has("cleared") or _page.get("goal") == "campus" or (not closed.is_empty() and _next_route == closed):
		_untrack(isle)
	elif in_school() and (_next_route == "lamp" or isle.trail.stops.has(_next_route)):
		guide(isle,_next_route)
	elif not previous.is_empty():
		_untrack(isle)

# A chart can retire a point while the street beneath it still exists.
func unavailable_stop(id: String) -> void:
	var isle := grounds()
	if not isle or isle.get_instance_id() != _ward or not ashore() or not ready() \
			or id.is_empty() or chosen != id:
		return
	_temporary = false
	_resume_route(isle,id)

func set_destination(place: String) -> void:
	if not ready():
		return
	var goal := "deck" if place == "flight" else place
	if not _destination(goal):
		return
	# Rusk's outbound and return legs belong to the current visit. The
	# chart can still replace either leg explicitly, including with Clear.
	var returning := _temporary and goal == "smith" and chosen in ["ring","range"]
	_temporary = returning or tryout.leads(pilot.actor,goal)
	if not _temporary:
		pilot.select_stop(goal)
	h.region_session.shore.campus.resume()
	chosen = goal
	if ashore() and grounds():
		guide(grounds(),goal)
		return
	if not parked():
		h.flight.avionics.focus_contact(Channel.HOME)
	h.notify(Pilot.Course.Guide.text("Threshold Isle"))

func guide(isle: Grounds, place: String) -> void:
	if place == "lamp":
		place = "lab"
	var trail := isle.trail
	if not trail.stops.has(place):
		return
	var where: int = trail.stops[place]
	if trail.destination != where:
		trail.track(where,isle.origin.to_local(h.walker.global_position))

func _at_smith() -> void:
	var isle := grounds()
	if isle and _temporary and chosen == "smith":
		_temporary = false
		_resume_route(isle)

# Only pressing the command on a real chart changes a manual mark. The
# lesson guide has no path to this callback, even for the same destination.
func _place(isle: Grounds) -> String:
	var foot: Vector3 = isle.origin.to_local(h.walker.global_position)
	var nearest := ""
	var best := INF
	for id: String in Pilot.Plan.ON_FOOT:
		var at := Site.at(id)
		var d := at.distance_squared_to(foot)
		if d < best:
			best = d
			nearest = id
	return nearest

func _in(isle: Grounds, id: String) -> bool:
	var point: Vector3 = Site.frame(id).affine_inverse() * isle.origin.to_local(h.walker.global_position)
	return absf(point.y) < 1. and maxf(absf(point.x),absf(point.z)) < 4.87

func pin(command: String, id: String, point: Vector3) -> bool:
	var isle := grounds()
	if not ready() or not ashore() or not isle or command not in ["pin","clear","repin"]:
		return false
	var clear := command == "clear"
	if id.is_empty() or not point.is_finite() or clear != (chosen == id):
		return false
	if id == "lamp":
		if not clear:
			var receipt := isle.lab.pin(point)
			if not receipt.ok:
				return false
			if not receipt.event.is_empty():
				if receipt.event != "mark" or receipt.detail.actor != pilot.actor or not h.study.at_bench():
					return false
				if not note("mark",receipt.detail.place,receipt.detail.proof):
					return false
				h.study.cue("glass",point)
			elif not receipt.get("repeat",false):
				return false
	elif not isle.trail.stops.has(id) or not point.is_equal_approx(Site.stop(id)):
		return false
	# A shortcut from the passport can guide someone to class before they
	# have ever pinned the Academy themselves. Clearing that suggestion is
	# always possible, but it cannot count as removing their own pin.
	var shortcut := clear and not pilot.course.completed("pin")
	if id == "academy" and not shortcut and not pilot.course.completed(command):
		var here := _place(isle)
		if not note(command,here,Pilot.Plan.STEPS[command].proof):
			return false
	# A lamp is a live laboratory point. Never restore one from a stop
	# name or synthesize a new laboratory receipt on load.
	_temporary = id == "lamp" and not clear
	if _temporary:
		pilot.route = {}
	else:
		pilot.select_stop("" if clear else id)
	if clear:
		chosen = ""
		_untrack(isle)
	else:
		chosen = id
		guide(isle,id)
	h.region_session.shore.campus.resume()
	return true

func inspected(section: String, packet: Dictionary) -> void:
	var isle := grounds()
	if not ready() or not ashore() or not isle or packet.is_empty():
		return
	# SchoolMap emits only after presenting an entry and re-reading the
	# corresponding live order, port or ferry schedule.
	match section:
		"port":
			if packet.get("sector",-1) < 0 or packet.sector == Channel.SECTOR:
				return
			for place: String in ["council","academy","quay"]:
				if _in(isle,place):
					note("atlas",place,"neighbor_located")
					return
		"offer":
			if _in(isle,"council") and not str(packet.get("id","")).is_empty() and packet.has("source"):
				note("contracts","council","job_inspected")
		"ferry":
			if _in(isle,"quay") and packet.get("source") == Channel.HOME and packet.get("leave",-1) >= pilot.world.now:
				note("harbor","quay","passenger_line")

func _threshold(isle: Grounds, dt: float) -> void:
	# A saved walker can already be on the inside of either flush sill.
	# The chart has no say in whether their feet reached the Academy.
	if not pilot.course.completed("rise") or h.paused or h.suspended_for_focus or h.speech.visible \
			or h.riding or isle.tram.riding() or not h.walker.is_on_floor():
		return
	var at: Vector3 = Site.frame("academy").affine_inverse() * isle.origin.to_local(h.walker.global_position)
	var limit := AcademyWalls.DEPTH - .12
	var inside := maxf(absf(at.z),absf(at.x)) < AcademyWalls.DEPTH - .58
	var front := at.z >= 0. and at.z < limit and absf(at.x) < AcademyWalls.opening(0) - .14
	var side := at.x >= 0. and at.x < limit and absf(at.z) < AcademyWalls.opening(1) - .14
	if absf(at.y) > .54 or not (inside or front or side):
		_reach_retry = 0.
		return
	_reach_retry = maxf(0.,_reach_retry-dt)
	if _reach_retry == 0. and not note("reach","academy","door_reached"):
		_reach_retry = 3.

# All proofs have a physical caller. No generic "finish current lesson" action.
func note(event: String, at: String, proof: String, plate := "") -> bool:
	if not pilot or not pilot.witness(event,at,proof,plate):
		return false
	if at == chosen:
		_temporary = tryout.leads(pilot.actor,at)
	_refresh()
	var isle := grounds()
	if isle:
		_present(isle)
	return true

func _ship_proof(_step: String) -> void:
	if ready():
		_refresh()

func _ship_retry(step: String) -> void:
	if trial.has_pending():
		h.notify(Trial.Guide.t("Save failed. Open Start to retry."))
	elif ready() and h.store.error.is_empty():
		h.notify(pilot.course.lesson(step).hint)

# Pure query. Only using the actual lift or reading the plate may spend
# yard funds. Each acknowledged step survives a failed subsequent save.
func can_board() -> bool:
	return not in_school() or (ready() and pilot.course.completed("match_hull") \
			and Deck.order_matches(pilot,pilot.course.serial()))

func board_at_lift() -> bool:
	if not in_school():
		return true
	var isle := grounds()
	if not isle or not ready() or not ashore() or not parked() \
			or not h.lift_passage.available(h.studio.dock_gate,h.walker.position):
		return false
	return _check_order(isle,isle.slip.gangway_order())

func _order_error(message: String) -> bool:
	h.notify(Guide.route(message))
	return false

func _yard_funds(action: String) -> bool:
	var order: Dictionary = pilot.world.keel.display(pilot.actor)
	var i := Pilot.Fund.Rules.ACTIONS.find(action)
	if order.get("fund",{}).get("cash",0) < Pilot.Fund.Rules.price(i):
		return _order_error("The yard fund is short. Check deliveries with Brin, then retry.")
	return true

func _check_order(isle: Grounds, serial: String) -> bool:
	if not pilot.course.completed("badge"):
		h.notify(pilot.course.current().hint)
		return false
	if not deck.at_gangway(pilot):
		return _order_error("Only the assigned pilot can board for trials. Return to your own Wayfarer.")
	if serial.is_empty() or serial != isle.slip.gangway_order() or not Deck.order_matches(pilot,serial):
		return _order_error("Order mismatch. Check your number with Brin by the crane.")
	if pilot.course.completed("match_hull"):
		return true
	if not pilot.course.completed("hull"):
		if not _yard_funds("frame"):
			return false
		if not note("hull","yard","frame_number",serial):
			return _order_error("Order not saved. Retry here at the lift.")
	if not _yard_funds("paint"):
		return false
	if not deck.match_plate(serial):
		return _order_error("Order not saved. Retry here at the lift.")
	refresh_guide()
	h.notify(Guide.route("Brin · %s checks out. The lift is yours.") % serial)
	return can_board()

func launch_interlock() -> String:
	if not in_school() or (ready() and trial.active()):
		return ""
	return pilot.course.lesson("helm" if pilot.course.completed("match_hull") else "match_hull").hint

func take_watch() -> void:
	if not ready() or not in_school() or not h.walker.seated:
		return
	_restore_watch = false
	deck.refresh()
	var serial := deck.helm_ready()
	if not serial.is_empty():
		trial.enter(h,serial)

func tick(dt: float) -> void:
	if not pilot or not h.cabin_ready or h.transit_locked or h.suspended_for_focus or h.closing:
		return
	var isle := grounds()
	desk.step(dt)
	deck.tick(dt)
	if h.flight.remote_helm or h.crew.bridge.guest:
		trial.leave()
		_restore_watch = true
	elif _restore_watch and ready() and not h.walker.helm_transfer.active:
		_restore_watch = false
		if h.walker.seated:
			take_watch()
	suit.tick(dt)
	var here := ashore() and isle != null
	if not here and _guiding:
		_guiding = false
		_temporary = false
		chosen = pilot.route.get("stop","")
	if not here and opening.busy():
		opening.leave(h,isle)
		desk.cancel_report()
	if not h.crew.bridge.guest and not h.flight.remote_helm and not opening.busy():
		_sync_in -= dt
		if _sync_in <= 0.:
			_sync_in = 1.
			if pilot.sync():
				_refresh()
				if isle: _present(isle)
	if not isle:
		return
	if _ward != isle.get_instance_id():
		_setup_island(isle)
	if pilot.course.get_instance_id() != _previous:
		_refresh()
		_present(isle)
	if here and not _guiding:
		_resume_route(isle)
	var gain := clampf(float(h.preferences.values.get("Effect intensity",100.))*.01,0.,1.)
	isle.med.set_intensity(gain)
	var point: Vector3 = h.walker.global_position if here else Vector3.INF
	if here and isle.tram.riding() and not h.paused and not h.suspended_for_focus:
		isle.tram.look(Input.get_vector("look_left","look_right","look_up","look_down",.2)*dt*1.92)
	var blow := isle.step(h.art,pilot.world,pilot.actor,dt,point,gain <= .35,parked(),
			here and _welcome,pilot.course.graduated,h.walker if here else null,h.sound if here else null)
	if not blow.is_empty():
		h.weapons.receive(blow)
	if not here:
		_cast.clear()
		return
	if ready() and not opening.busy() and not pilot.course.completed("reach"):
		_threshold(isle,dt)
	_cast.clear()
	for member: Dictionary in isle.company.points():
		if member.post:
			_cast[member.id] = member.actor
	if opening.busy():
		var result := opening.step(h,isle,dt)
		match result:
			"landed":
				if not pilot.course.completed("fall"):
					_welcome = note("fall","portal","mat_contact")
			"stable":
				note("stabilize","clinic","stable_reading")
			"treated":
				desk.report()
			"stood":
				_welcome = false
				if not note("rise","portal","stood_up") and ready() and not pilot.course.completed("rise"):
					opening.arrive(h,isle,pilot)
	if _welcome and opening.waiting() and not h.speech.visible and _cast.has("portal"):
		_welcome = not _talk("portal",true)

func hint(ribbon) -> bool:
	if not ready() or h.speech.visible or h.menu.visible:
		return false
	if trial.active():
		var row := trial.card()
		if row.is_empty():
			return false
		var why: String = row.mistake if not row.mistake.is_empty() else row.explanation
		ribbon._hint(row.key,row.hint,why,true,row.hint)
		return true
	if not h.outside:
		var aboard := deck.card()
		if aboard.is_empty():
			return false
		if aboard.key.is_empty() and not _onboard_story.is_empty():
			_show_story(ribbon,_onboard_story)
		else:
			ribbon._hint(aboard.key,aboard.hint,aboard.explanation,true,aboard.landmark)
		return true
	if suit.hint(ribbon):
		return true
	if suit.quiet() and _page.get("chapter", "") == "suit":
		return false
	if _page.is_empty() or h.speech.visible or h.menu.visible:
		return false
	if opening.waiting():
		var rise := pilot.course.lesson("rise")
		ribbon._hint(h.prompts.action_symbol(),rise.hint,rise.explanation)
		return true
	if opening.busy():
		return false
	if _story.is_empty():
		return false
	_show_story(ribbon,_story)
	return true

func _show_story(ribbon,story: Dictionary) -> void:
	ribbon._hint("",story.hint,story.note,true,story.hint,story)

func _rise() -> void:
	if pilot.course.completed("fall") or note("fall","portal","mat_contact"):
		opening.stand(h)

func in_tram() -> bool:
	if not pilot or not h.outside:
		return false
	var isle := grounds()
	return isle != null and isle.tram.riding()

func _ride_event(event: InputEvent) -> bool:
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		grounds().tram.look(event.relative*.004)
		return true
	# Touch and pointer presses go to the single existing world prompt.
	# Neither them nor the release can be a second call to the dispatcher.
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		return false
	if event.is_action_pressed("field_interact") or event.is_action_pressed("interact"):
		h._use_nearby()
	return true

func handle(event: InputEvent) -> bool:
	if not pilot or event.is_action("pause_ship"):
		return false
	if desk.resting():
		return desk.rest_input(event)
	if in_tram():
		return _ride_event(event)
	if not opening.busy():
		return suit.handle(event)
	if opening.waiting() and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		opening.look(event.relative * .004)
		return true
	var confirm := event.is_action_pressed("field_interact") or event.is_action_pressed("interact")
	if event is InputEventJoypadButton:
		var south: bool = h.get_node("/root/GameDisplay").south_accept(event.device)
		confirm = confirm or event.pressed and event.button_index == (JOY_BUTTON_A if south else JOY_BUTTON_B)
	elif event is InputEventScreenTouch:
		confirm = event.pressed
	else:
		confirm = confirm or event.is_action_pressed("ui_accept") or event.is_action_pressed("confirm_place")
	if confirm and opening.waiting():
		_rise()
	elif not opening.waiting() and (confirm or event.is_action_pressed("cancel_ship")):
		opening.skip()
	return true

# The master and gangway both read the actual dies on the loaded order.
# Looking at a number does not change ownership or any store value.
func _plaque(isle: Grounds) -> String:
	if not parked() or not pilot.course.completed("register") or not h.walker.is_on_floor():
		return ""
	var feet: Vector3 = isle.origin.to_local(h.walker.global_position)
	var forward: Vector3 = isle.origin.global_basis.inverse() * -h.walker.camera.global_basis.z
	if isle.slip.legible("frame",feet,forward) and not pilot.course.completed("hull"):
		return "frame"
	if isle.slip.legible("plate",feet,forward) and not pilot.course.completed("match_hull"):
		return "plate"
	return ""

func _read_plate(key: String) -> void:
	var isle := grounds()
	if not isle or key != _plaque(isle):
		return
	var feet: Vector3 = isle.origin.to_local(h.walker.global_position)
	var forward: Vector3 = isle.origin.global_basis.inverse() * -h.walker.camera.global_basis.z
	var serial := isle.slip.identify(key,feet,forward)
	if serial.is_empty():
		return
	if key == "frame" and _yard_funds("frame"):
		if note("hull","yard","frame_number",serial):
			h.notify("Wayfarer · "+serial)
		else:
			_order_error("Order not saved. Retry here at the lift.")
	elif key == "plate":
		_check_order(isle,serial)

func _sign(serial: String) -> void:
	if not ready() or not parked() or not ashore() or not pilot.course.ready_to_graduate() \
			or not grounds() or not _in(grounds(),"yard") or pilot.course.serial() != serial:
		return
	var order: Dictionary = pilot.world.keel.display(pilot.actor)
	if order.get("stage") != "trial" or order.get("owner") != "yard" or order.get("serial") != serial \
			or h.store.model != h.flight.Fleet.HOME or h.flight.hull_type != h.store.model:
		return
	if not pilot.handover(serial):
		return
	h.training.trip.story.on_handover()
	trial.leave()
	deck.refresh()
	chosen = ""
	_temporary = false
	_untrack(grounds())
	refresh_guide()
	desk.open("card")

func nearby() -> String:
	if desk.resting():
		return ""
	if pilot and not h.outside:
		var compartment := deck.station()
		if not compartment.is_empty():
			return PREFIX + compartment
	if not pilot or not ashore() or opening.busy() or h.walker.seated \
			or h.speech.visible or h.riding or not ready():
		return ""
	var isle := grounds()
	if isle:
		var gate := isle.tram.nearby(h.walker)
		if not gate.is_empty() or isle.tram.riding():
			return PREFIX + gate if not gate.is_empty() else ""
	var feet: Vector3 = h.walker.global_position
	var best := TALK_RANGE * TALK_RANGE
	var name := ""
	for id: String in _cast:
		var who: Node3D = _cast[id]
		if not is_instance_valid(who) or not who.is_visible_in_tree():
			continue
		var distance := feet.distance_squared_to(who.global_position)
		if distance < best and absf(feet.y - who.global_position.y) < 1.:
			best = distance
			name = PREFIX + id
	if isle and _ward == isle.get_instance_id():
		var tablet := _plaque(isle)
		if not tablet.is_empty():
			return PREFIX + tablet
		var contact := fixtures.nearest(isle.origin.to_local(feet),pilot.course,best)
		contact = Recess.nearest(self,isle,best,contact)
		if not contact.is_empty():
			return PREFIX + contact
		if name.is_empty():
			var cargo := isle.freight.nearby(h.walker)
			if not cargo.is_empty():
				return PREFIX + cargo
			var resident := Visits.nearby(isle.company,feet)
			if not resident.is_empty():
				return PREFIX + resident
	return name

func target(station: String) -> Variant:
	var id := station.trim_prefix(PREFIX)
	if Visits.owns(id) and grounds():
		return Visits.target(grounds().company,id)
	if id.begins_with(Deck.PREFIX):
		return deck.target(id)
	if Recess.owns(id) and grounds():
		return grounds().origin.to_global(Recess.focus(id))
	if id.begins_with("tram/") and grounds():
		return grounds().tram.target(id)
	if id.begins_with("freight/") and grounds():
		return grounds().freight.target(id)
	if id in ["frame","plate"] and grounds():
		return grounds().origin.to_global(grounds().yard.points[id])
	if fixtures.objects.has(id) and grounds():
		return grounds().origin.to_global(fixtures.focus(id))
	var who: Node3D = _cast.get(id)
	return who.global_position + Vector3.UP*.86 if is_instance_valid(who) else null

func caption(station: String) -> String:
	var id := station.trim_prefix(PREFIX)
	if Visits.owns(id):
		return Visits.caption(id)
	if id.begins_with(Deck.PREFIX):
		return deck.caption(id)
	if Recess.owns(id):
		return Recess.caption(id)
	if id.begins_with("tram/") and grounds():
		return grounds().tram.caption(id)
	if id.begins_with("freight/") and grounds():
		return grounds().freight.caption(id)
	if id in ["frame","plate"]:
		return fixtures.text("Read the frame number" if id == "frame" else "Check the gangway plate")
	if fixtures.objects.has(id):
		return fixtures.caption(id)
	var person: Dictionary = Pilot.Course.Voices.PEOPLE.get(id,{})
	return Pilot.Course.Voices._text(person.name) if not person.is_empty() else id

func use(id: String) -> void:
	if id.is_empty() or id != nearby():
		return
	var key := id.trim_prefix(PREFIX)
	if Visits.owns(key):
		if grounds():
			Visits.begin(grounds().company,key,h.walker,h.speech)
		return
	if Recess.use(self,key):
		return
	if key.begins_with(Deck.PREFIX):
		deck.interact(key)
		return
	if key.begins_with("tram/"):
		grounds().tram.use(key,h.walker,pilot.actor)
		return
	if key.begins_with("freight/"):
		if grounds().freight.use(key,h.walker):
			h.kit.works.manifest(h,key)
		return
	match key:
		"frame","plate": _read_plate(key)
		"old_mat","pass_tray": _inspect(key)
		"flight_pod","service_pod": h.menu.open_studio(key)
		"steel_case","gun_case":
			_at_smith()
			desk.open("smith",key)
		"mirror": desk.open("mirror")
		"reader":
			if pilot.course.completed("stabilize"):
				desk.open("clinic")
			else:
				opening.examine(h,grounds(),"stabilize")
		"chamber": desk.open("capsules")
		"board": desk.open("council")
		"timetable": desk.open_map("work","alder")
		"load_meter": desk.open_map("tour","utility")
		"press","fastener": desk.open_map("tour","forge")
		"collar":
			if not pilot.course.completed("casting") and not note("casting","yard","early_joint"):
				return
			desk.open_map("tour","forge")
		"offers": desk.open_map("work")
		_: _talk(key,false)

# Talk hides the station while the player reads. Check reach then, and
# resolve the live station again when Talk releases it on the last reply.
func _at_object(visit: Dictionary) -> bool:
	if visit.is_empty() or not ready() or not ashore() or opening.busy() or h.riding or h.walker.seated \
			or h.paused or h.closing or h.transit_locked or h.suspended_for_focus or h.comms.visible \
			or pilot.get_instance_id() != visit.pilot or pilot.course.get_instance_id() != visit.course:
		return false
	var isle := grounds()
	return isle != null and isle.get_instance_id() == visit.ward and _ward == visit.ward \
			and not isle.tram.riding() and fixtures.reaches(visit.key,isle.origin.to_local(h.walker.global_position))

func _inspect(key: String) -> void:
	var visit := {"key":key,"ward":_ward,"pilot":pilot.get_instance_id(),"course":pilot.course.get_instance_id()}
	if not _at_object(visit):
		return
	if key == "pass_tray" and pilot.course.completed("badge"):
		_pass_at_reception()
		return
	var options := {"camera":false,"blocked":true,"alive":_at_object.bind(visit),"done":_object_answer.bind(visit)}
	var pages: Array[String] = []
	var action := "Collect my things"
	if key == "old_mat":
		pages.append(fixtures.text("The boards stop short. A stone bird shows through the gap."))
		if pilot.course.completed("sketch"):
			pages.append(fixtures.text("The path ends here. Ves might know why the sketch mentions a dry blanket."))
		else:
			pages.append(fixtures.text("Olin keeps the first sketch of this shore in the archive."))
		action = "Note the find" if not pilot.course.examined("old_mat") else ""
	else:
		pages.append(fixtures.text("A folded uniform, a room key and a temporary pass are ready for you."))
	if not action.is_empty():
		options.choices = [
			{"id":"accept","title":fixtures.text(action)},
			{"id":"later","title":fixtures.text("Come back later")},
		]
	h.speech.begin("academy_day/"+key,fixtures.caption(key),pages,null,options)

func _object_answer(answer: String, visit: Dictionary) -> void:
	var key: String = visit.get("key","")
	var accepted := answer == "accept" and _at_object(visit) and nearby() == PREFIX + key
	visit.clear()
	if not accepted:
		return
	if key == "pass_tray":
		_pass_at_reception()
	elif key == "old_mat" and not pilot.course.examined(key):
		if pilot.visit("portal",key):
			h.notify(fixtures.text("Noted the stone bird at the first landing."))
		elif h.store.error.is_empty():
			h.notify(fixtures.text("Couldn’t save the note. Inspect the boards again."))

func _pass_at_reception() -> void:
	if not pilot.course.completed("register") or not pilot.course.completed("stabilize"):
		return
	if not pilot.course.completed("badge") and not note("badge","reception","kit_issued"):
		if h.store.error.is_empty():
			h.notify(fixtures.text("Couldn’t issue the pass. Try the tray again or ask Orri."))
		return
	desk.open("card")

# The address belongs to this opening of the card. The same post in a new
# island, a replacement actor or a rebound pilot is a different recipient.
func card_counter() -> Dictionary:
	if not ready() or not ashore() or h.closing or h.transit_locked or h.suspended_for_focus \
			or h.riding or h.walker.seated or opening.busy() or h.comms.visible:
		return {}
	var isle := grounds()
	var officer: Node3D = _cast.get("quay")
	if not isle or isle.get_instance_id() != _ward or not is_instance_valid(officer) \
			or officer.is_queued_for_deletion() or not officer.is_visible_in_tree() \
			or isle.company.actor("quay") != officer or not _in(isle,"quay"):
		return {}
	# Talk owns station input while the portrait is up. Keep testing the
	# real distance then, and resolve the full station again on reply.
	if h.speech.visible:
		var gap: Vector3 = h.walker.global_position - officer.global_position
		if h.speech.actor != officer or absf(gap.y) >= 1. or gap.length_squared() >= TALK_RANGE * TALK_RANGE:
			return {}
	elif h._station() != PREFIX + "quay":
		return {}
	return {"ward":_ward, "officer":officer.get_instance_id(), "pilot":pilot.get_instance_id(),
			"owner":pilot.actor, "revision":_revision}


func _same_counter(address: Dictionary) -> bool:
	return not address.is_empty() and address == card_counter()


func present_card(address: Dictionary, hand: int) -> bool:
	if h.paused or h.speech.visible or not _same_counter(address):
		return false
	var packet := desk.take_presentation(hand)
	var receipt := Presentation.visible_fields(packet)
	if receipt.is_empty():
		return false
	var chat := pilot.course.conversation("quay")
	if chat.is_empty():
		return false
	# No visit, school proof or automatic map action. Only the rendered
	# receipt lives in Talk, and neither callback captures the card.
	var officer = _cast.quay
	chat.options.height = officer.portrait_height()
	chat.options.note = receipt
	chat.options.choices = [
		{"id":"later", "title":Pilot.Course.Voices._text("Another time")},
		{"id":"timetable", "title":Desk.Lang.t("Read the timetable","school-map")}
	]
	chat.options.alive = _same_counter.bind(address)
	chat.options.done = _card_answer.bind(address,hand)
	return h.speech.begin(chat.identity,chat.name_tag,[Presentation.invitation(packet)],officer,chat.options)


func _card_answer(answer: String, address: Dictionary, hand: int) -> void:
	desk.put_away(hand)
	var requested := answer == "timetable" and _same_counter(address)
	address.clear()
	if not requested:
		return
	if not desk.open_timetable():
		h.notify(Presentation.t("The timetable is unavailable just now."))


func _talk(id: String, greeting: bool) -> bool:
	if not ready() or not _cast.has(id):
		return false
	var chat := pilot.course.conversation(id)
	if chat.is_empty():
		return false
	if id == "court":
		chat.options.choices = suit.choices()
	var serial := ""
	if id == "yard" and pilot.course.ready_to_graduate() and parked():
		serial = pilot.course.serial()
		chat.pages.append("Wayfarer · "+serial)
		chat.options.choices = [
			{"id":"later","title":fixtures.text("Come back later")},
			{"id":"sign","title":fixtures.text("Sign for Wayfarer")},
		]
	chat.options["done"] = _answer.bind(id,pilot.actor,_ward,greeting,serial)
	chat.options["height"] = _cast[id].portrait_height()
	h.study.dialogue(id,chat,_cast[id])
	if greeting:
		chat.options["camera"] = false
	return h.speech.begin(chat.identity,chat.name_tag,chat.pages,_cast[id],chat.options)

func _answer(answer: String, id: String, owner: String, ward: int, greeting: bool, serial: String) -> void:
	if not ready() or owner != pilot.actor or not ashore() or _ward != ward:
		return
	if greeting:
		if not answer.is_empty():
			_rise()
		return
	if answer.is_empty():
		return
	if not pilot.course.met(id):
		pilot.visit(id)
	match id:
		"portal":
			if answer == "blanket" and pilot.course.examined("old_mat") and pilot.course.completed("sketch") \
					and nearby() == PREFIX + id:
				var chat := pilot.course.conversation(id)
				chat.options.erase("choices")
				chat.options.height = _cast[id].portrait_height()
				var line := Pilot.Course.Voices._text(Pilot.Course.Voices.PEOPLE.portal.blanket)
				h.speech.begin(chat.identity,chat.name_tag,[line],_cast[id],chat.options)
		"yard":
			if answer == "sign" and not serial.is_empty():
				_sign(serial)
		"court":
			suit.answer(answer)
		"council":
			desk.open_map("work")
		"quay":
			desk.open_map("work","alder")
		"academy":
			if answer != "water_route":
				desk.open_map("atlas")
		"smith":
			_at_smith()
			desk.open("smith")
		"clinic":
			if not pilot.course.completed("register"):
				set_destination("reception")
			elif not pilot.course.completed("stabilize"):
				h.notify(fixtures.caption("reader"))
		"reception":
			if not pilot.course.completed("register"):
				desk.open("intake")
			elif pilot.course.completed("stabilize"):
				_pass_at_reception()
