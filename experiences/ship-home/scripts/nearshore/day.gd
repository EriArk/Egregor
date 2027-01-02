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
const Reception = preload("reception.gd")
const Intake = preload("../academy_day/intake.gd")
const Opening = preload("opening.gd")
const Traits = preload("../pilot_traits/effects.gd")
const PREFIX := "academy/"
const TALK_RANGE := 2.22
const Targets = preload("targets.gd")
const Attention = preload("attention.gd")
var walk := preload("campus_walk.gd").new()
var _towards := ""
var _seek_in := 0.

var h
var pilot: Pilot
var desk := Desk.new()
var deck := Deck.new()
var boarding := preload("gangway.gd").new()
var trial := Trial.new()
var tryout := preload("../school_range/tryout.gd").new()
var _restore_watch := false
var _service_berth := -1
var admission := preload("admission.gd").new()
var _report_tried := false
var _ring_wait := 0.
var _manual_scan := false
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
var _previous := 0
var _shown_revision := -1
var _welcome := false
var _ves_stage := ""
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
	walk.reset()
	_towards = ""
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
	h.fitting.equipped_set = pilot.card.uniform
	if not desk.dressing.install(self):
		h.notify(Intake.t("Your look is still saved. We couldn’t load it this time."))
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
	walk.reset()
	_towards = ""
	tryout.reset()
	_restore_watch = false
	_service_berth = -1
	trial.leave()
	deck.detach()
	boarding.detach()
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
	desk.dressing.wearer.clear()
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

func grounds() -> Grounds:
	var isle: Grounds = h.flight.nearshore
	if isle and isle.ready and is_instance_valid(isle.origin) and not isle.origin.is_queued_for_deletion():
		return isle
	return null

func ashore() -> bool:
	return h.outside and h.flight.mode == h.flight.Mode.BERTH and h.visit_berth() == Channel.BERTH

func parked() -> bool:
	return h.flight.mode == h.flight.Mode.BERTH and h.flight.berth == Channel.BERTH

# Called only after the world, paid work order, berth, navigation and
# passenger state have been restored. Rejoining a visit never binds the
# host's ship to our own reserve. A graduate keeps the independent flight.
func _personal_return() -> bool:
	if not in_school() or not ready() or h.flight.remote_helm or h.crew.bridge.guest or h.outside \
			or h.store.shore_berth >= 0 or not h.store.recall.is_empty():
		return false
	var passage: Dictionary = pilot.world.passage
	if not passage.is_empty() and passage.get("phase","") != "booked":
		return false
	if pilot.course.carried("badge") and pilot.course.carried("reach"):
		if pilot.recover_previous():
			_refresh()
	if can_board():
		return false
	var unsafe := not parked() or pilot.anchor in ["deck","flight"]
	if not unsafe:
		return false
	# A discontinued 84 test flight has no right to operate the vessel.
	# Dock the real hull before placing its occupant on the public apron.
	# reset() clears drift/AP, without cargo transfer, refuelling, landing
	# proceeds, a lesson, or a new work order.
	if not Deck.Route.at_yard(h.flight):
		h.flight.reset(Channel.BERTH)
		h.store.berth = Channel.BERTH
		h.sync_corridor()
	return true


func enter() -> void:
	var recovered := _personal_return()
	if not in_school() or not ready() or not parked() or h.outside or h.store.shore_berth >= 0 \
			or not h.store.recall.is_empty():
		return
	var inside := pilot.anchor in ["deck","flight"]
	if inside and not recovered and can_board():
		return
	h._outside(true)
	var isle := grounds()
	if not isle:
		h._outside(false)
		return
	h.studio.set_exit_height(h.flight.GROUND_Y)
	_setup_island(isle)
	var home: String = pilot.anchor
	if recovered or inside:
		home = "yard"
	elif admission.locks.has(home) and not admission.granted(home):
		# An early chat in an older save may refer to a now closed room.
		home = "reception" if pilot.course.completed("rise") else "portal"
	opening.arrive(h,isle,pilot,home)
	if (opening.previewing() or opening.mode == Opening.CHUTE) and h.speech.is_inside_tree():
		var layer: Node = h.speech.get_parent()
		opening.roll.cover(layer)
		# Home's retry and exit pages use this same canvas layer.
		layer.move_child(opening.roll.fade,h.speech.get_index())
	if home != pilot.anchor or recovered:
		if pilot.safe_footing(home):
			h.notify(Intake.t("The yard crew brought you back to the quay. Your order is safe.") if recovered else h.day.pilot.course.current().hint)
		refresh_guide()
	_ves_stage = ""
	_welcome = not pilot.course.completed("rise")
	# The returning walker has just been moved to the recorded anchor.
	if not _welcome and not chosen.is_empty():
		_guiding = false

func _setup_island(isle: Grounds) -> void:
	if _ward != isle.get_instance_id():
		walk.reset()
		_towards = ""
		_temporary = false
	_guiding = false
	_ward = isle.get_instance_id()
	fixtures.bind(isle)
	admission.bind(isle)
	_report_tried = false
	_ring_wait = 0.
	_manual_scan = false
	h.sound.quay.locate(isle.portal,isle.yard.points)
	_refresh()
	_present(isle)

func refresh_guide() -> void:
	if not ready():
		return
	if _temporary and not _receipt_visit() and chosen == pilot.anchor and not tryout.leads(pilot.actor,chosen):
		_temporary = false
	_refresh()
	var isle := grounds()
	if isle:
		_present(isle)

func _refresh() -> void:
	if pilot.active():
		Traits.sync(h.walker.vitals,Traits.current(h))
	admission.refresh(pilot if ready() else null)
	_seek_in = 0.
	_previous = pilot.course.get_instance_id()
	_shown_revision = _revision
	_page = pilot.course.current()
	_story = Story.heading(_page, pilot.course) if not _page.is_empty() else {}
	if not _temporary and not _guiding:
		chosen = pilot.destination()

func _present(isle: Grounds) -> void:
	var order: Dictionary = pilot.world.keel.display(pilot.actor)
	isle.update_order(pilot.world,order,parked())
	boarding.present(self,order)
	isle.lab.sync(pilot.course,h.study.carried(),pilot.career)
	if ashore():
		_resume_route(isle)

static func _destination(goal: String) -> bool:
	return goal in Site.BUILDINGS or goal in Site.OUTDOORS or goal in Site.District.ENTRIES

func showing_path() -> bool:
	return ready() and not _temporary and pilot.following()

# Keep the return address only until the next walking route is resolved.
# A request from aboard must survive island setup, never a change of pilot.
var _card_landing := {}

func show_path(enabled: bool) -> bool:
	var isle := grounds()
	if not ready() or not ashore() or not isle or opening.busy() or _ward != isle.get_instance_id() \
			or not pilot.follow_lesson(enabled):
		return false
	_card_landing = {}
	_temporary = false
	_untrack(isle)
	h.region_session.shore.campus.resume()
	_resume_route(isle)
	return true

func _receipt_visit() -> bool:
	return _temporary and chosen in ["dorm","reception"]

func marker() -> String:
	return chosen if not ready() or (_temporary and not _receipt_visit()) else pilot.route.get("stop","")

func _untrack(isle: Grounds) -> void:
	_towards = ""
	_seek_in = 0.
	isle.trail.clear_course()
	isle.trail.destination = -1
	isle.trail.remaining = 0.
	isle.trail.next_step = Vector3.INF

func _resume_route(isle: Grounds, closed := "") -> void:
	if opening.busy() or not pilot.course.completed("rise") or not ready():
		return
	if not _card_landing.is_empty():
		var request := _card_landing
		_card_landing = {}
		if request.pilot == pilot.get_instance_id() and is_same(request.route,pilot.route) \
				and pilot.course.completed("settle") and not _temporary and isle.trail.stops.has(request.stop):
			_temporary = true
			chosen = request.stop
			_untrack(isle)
	var stop: String = pilot.route.get("stop","")
	if not stop.is_empty() and (stop == closed or not _destination(stop) or not isle.trail.stops.has(stop) \
			or stop == "deck" and not parked()):
		pilot.route = {}
	if not _temporary:
		chosen = pilot.destination()
	# A reused trail may still point at the right stop from the wrong
	# starting position. Recompute its first leg once on returning ashore.
	if not _guiding and not chosen.is_empty():
		_untrack(isle)
	_guiding = true
	if not chosen.is_empty():
		guide(isle,chosen)
	else:
		# The lesson only owns an ephemeral walking cue, never a map pin.
		_untrack(isle)

func _seek(isle: Grounds, feet: Vector3, dt: float) -> void:
	var trail := isle.trail
	var visit := _receipt_visit()
	var lesson := chosen.is_empty() and not _page.is_empty() and showing_path()
	if not feet.is_finite() or not (lesson or (visit and ready())) \
			or opening.busy() or h.paused or h.speech.visible or h.riding:
		trail.clear_course()
		_seek_in = 0.
		if not chosen.is_empty() or _page.is_empty(): _towards = ""
		return
	# Advancing the current line is continuous. Only re-survey a moving
	# contact and its availability ten times per second or on a new result.
	_seek_in -= dt
	if _seek_in > 0.: return
	_seek_in = .1
	var aim := Targets.current(self,nearby(),chosen if visit else "")
	if visit and aim.get("available",false):
		_temporary = false
		_resume_route(isle)
		return
	if not visit and _page.get("id") == "reach" and not aim.is_empty() and not aim.available:
		var stop := walk.target(self,isle,feet)
		if not stop.is_empty():
			aim = stop
	_towards = aim.get("id","")
	if aim.is_empty():
		trail.clear_course()
	else:
		trail.guide_course(aim.stop,aim.target,aim.landmark,feet,aim.available)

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
	_card_landing = {}
	if goal in ["reception","dorm"]:
		# Once settled, the key and pass lead back independently of class.
		if pilot.course.completed("settle"):
			_card_landing = {"pilot":pilot.get_instance_id(),"route":pilot.route,"stop":goal}
			_temporary = false
			h.region_session.shore.campus.resume()
			var isle := grounds()
			if ashore() and isle:
				_resume_route(isle)
			else:
				_point_home()
			return
		# The current intake action uses the journal's Show path. A failed
		# save must leave the old pin active, without a building fallback.
		var page := pilot.course.current()
		if page.get("place") == goal and page.get("id") in ["register","badge","settle"]:
			if ashore():
				show_path(true)
			elif pilot.follow_lesson(true):
				_temporary = false
				chosen = ""
				h.region_session.shore.campus.resume()
				_point_home()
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
	_point_home()

func _point_home() -> void:
	if not parked():
		h.flight.avionics.focus_contact(Channel.HOME)
	h.notify(Pilot.Course.Guide.text("Threshold Isle"))

func guide(isle: Grounds, place: String) -> void:
	if _receipt_visit():
		return
	if place == "lamp":
		place = "lab"
	var trail := isle.trail
	if not trail.stops.has(place):
		return
	var where: int = trail.stops[place]
	_towards = ""
	if trail.guiding_course() or trail.destination != where:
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
	if id.is_empty() or not point.is_finite() or clear != (marker() == id):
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
	if not pilot.course.completed("settle") or h.paused or h.suspended_for_focus or h.speech.visible \
			or h.riding or isle.tram.riding() or not h.walker.is_on_floor():
		return
	var feet: Vector3 = isle.origin.to_local(h.walker.global_position)
	if not admission.entered("academy",feet):
		_reach_retry = 0.
		return
	_reach_retry = maxf(0.,_reach_retry-dt)
	if _reach_retry == 0.:
		if note("reach","academy","door_reached"):
			walk.arrived(self,isle)
		else:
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

# Never infer entitlement from an anchor, a map marker, or a visible tag.
func can_board() -> bool:
	return not in_school() or (ready() and h.store.model == h.flight.Fleet.HOME \
		and h.flight.hull_type == h.store.model and not h.art.trim.industrial and pilot.course.completed("clearance") \
		and pilot.course.completed("match_hull") and Deck.order_matches(pilot,pilot.course.serial()))

func yard_lift() -> bool:
	return pilot != null and not h.crew.bridge.guest and (in_school() \
		or (h.store.model == h.flight.Fleet.HOME and h.visit_berth() == Channel.BERTH))

func board_at_lift() -> bool:
	if h.crew.bridge.guest:
		return false
	if not yard_lift():
		return true
	var reason := boarding.denial(self,h.studio.dock_gate)
	if reason.is_empty():
		return true
	h.notify(reason)
	return false

func _at_call_box() -> bool:
	return in_school() and ready() and ashore() and parked() and not h.riding and not h.lift_passage.active \
		and pilot.course.available("clearance") and not pilot.course.completed("clearance") \
		and boarding._reachable(h,h.studio.dock_gate) and deck.assigned_at_yard(pilot)

func call_master() -> bool:
	if not _at_call_box():
		return false
	if not _talk("yard",false,true):
		_order_error(boarding.WRONG)
	return true

func board_caption() -> String:
	if not h.outside or not yard_lift():
		return ""
	if not pilot.course.completed("clearance") or not pilot.course.completed("hull"):
		return Guide.route("Call Brin" if _at_call_box() else "Check lift access")
	return ""

func _order_error(message: String) -> bool:
	h.notify(Guide.route(message))
	return false

func _yard_funds(action: String) -> bool:
	var order: Dictionary = pilot.world.keel.display(pilot.actor)
	var i := Pilot.Fund.Rules.ACTIONS.find(action)
	if order.get("fund",{}).get("cash",0) < Pilot.Fund.Rules.price(i):
		return _order_error("The yard fund can’t cover the cost yet. Check deliveries with Brin and try again.")
	return true

func _release(serial: String, radio: bool) -> void:
	if not ready() or not in_school() or not ashore() or not parked() or not grounds() \
			or not pilot.course.available("clearance") or pilot.course.completed("clearance") \
			or not _cast.has("yard") or not h.walker.is_on_floor() \
			or not deck.assigned_at_yard(pilot):
		return
	if radio:
		if not _at_call_box():
			return
	elif not _in(grounds(),"yard") or not is_instance_valid(_cast.yard) \
			or _cast.yard.global_position.distance_to(h.walker.global_position) > TALK_RANGE:
		return
	if not boarding.bound(self,h.studio.dock_gate,serial):
		_order_error(boarding.WRONG)
		return
	if not pilot.course.recorded("hull") and not _yard_funds("frame"):
		return
	if not pilot.release_trial(serial):
		_order_error("Couldn’t save your trial clearance. Ask Brin to try again.")
		return
	_refresh()
	_present(grounds())
	h.notify(Guide.route("Brin · %s, that’s her. Lift’s open. Up you go.") % serial)

func launch_interlock() -> String:
	if not in_school() or (ready() and trial.active()):
		return ""
	return pilot.course.current().hint

# A service station refills the yard's test ship in kind. The pilot
# cannot cash this out, claim a receipt or keep using it after handover.
func refuel_trial() -> String:
	var f = h.flight
	var a = f.avionics
	if not in_school() or f.mode != f.Mode.BERTH or a.fuel >= a.TANK \
			or pilot.course.completed("dock") or not deck.trial_berth(pilot) \
			or not (parked() or f.autopilot.service_port(f,h.passage_site())):
		return ""
	var before: float = a.fuel
	var systems: Dictionary = h.store.systems
	a.fuel = a.TANK
	if not _save():
		a.fuel = before
		h.store.systems = systems
		return ""
	return Trial.Guide.t("Tank full. The shipyard covered the fuel.")


func _check_tank() -> void:
	var message := refuel_trial()
	if not message.is_empty():
		h.notify(message)


func take_watch() -> void:
	if not ready() or not in_school() or not h.walker.seated:
		return
	_restore_watch = false
	deck.refresh()
	var serial := deck.helm_ready()
	if not serial.is_empty():
		_check_tank()
		trial.enter(h,serial)

func can_examine(isle: Grounds) -> bool:
	return ready() and ashore() and isle == grounds() and _ward == isle.get_instance_id() \
		and not h.riding and not h.walker.seated and not h.comms.visible \
		and not pilot.course.completed("stabilize") and pilot.course.available("stabilize") \
		and pilot.course.examined("scanner_brief") and fixtures.in_reader(isle.origin.to_local(h.walker.global_position))


func _start_reading(isle: Grounds) -> void:
	if not opening.examine(h,isle,"stabilize"):
		_scan_cancelled()
	elif h.message == Intake.t("Scan interrupted. Stand in the ring and start again."):
		h.message = ""
		h.message_time = 0.


func _scan_cancelled() -> void:
	_ring_wait = 0.
	_manual_scan = true
	h.notify(Intake.t("Scan interrupted. Stand in the ring and start again."))


func _rest_in_ring(isle: Grounds, dt: float) -> void:
	if not can_examine(isle):
		_manual_scan = false
		_ring_wait = 0.
		return
	if _manual_scan or h.speech.visible or h.paused or h.walker.velocity.length_squared() > .04:
		_ring_wait = 0.
		return
	_ring_wait += dt
	if _ring_wait >= .36:
		_ring_wait = 0.
		_start_reading(isle)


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
	# A late dispatch response can restore a dock after the profile opens.
	# Recheck once per stop. A failed save can be retried at the helm.
	if h.flight.mode != h.flight.Mode.BERTH or not in_school() or h.flight.remote_helm:
		_service_berth = -1
	elif _service_berth != h.flight.berth and ready() and h.store.berth == h.flight.berth:
		_service_berth = h.flight.berth
		_check_tank()
	suit.tick(dt)
	var here := ashore() and isle != null
	if not here and _guiding:
		if is_instance_valid(boarding.panel):
			boarding.panel.hide()
		_guiding = false
		_temporary = false
		chosen = pilot.destination()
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
	elif _page.get("id") == "scan" and _shown_revision != _revision:
		# Taking or storing a scanner writes the kit, not a new proof.
		_refresh()
	if here and not _guiding:
		boarding.present(self,pilot.world.keel.display(pilot.actor))
		_resume_route(isle)
	var gain := clampf(float(h.preferences.values.get("Effect intensity",100.))*.01,0.,1.)
	isle.med.set_intensity(gain)
	var point: Vector3 = h.walker.global_position if here else Vector3.INF
	var feet: Vector3 = isle.origin.to_local(point) if here and ready() else Vector3.INF
	if here and isle.tram.riding() and not h.paused and not h.suspended_for_focus:
		isle.tram.look(Input.get_vector("look_left","look_right","look_up","look_down",.2)*dt*1.92)
	var blow := isle.step(h.art,pilot.world,pilot.actor,dt,point,gain <= .35,parked(),
			here and (opening.waiting() or (_welcome and not opening.previewing())),pilot.course.graduated,h.walker if here else null,h.sound if here else null)
	admission.step(self,isle,dt,feet,gain <= .35)
	if not blow.is_empty():
		h.weapons.receive(blow)
	if not here:
		_cast.clear()
		isle.trail.clear_course()
		walk.reset()
		_towards = ""
		return
	_cast.clear()
	for member: Dictionary in isle.company.points():
		if member.post:
			_cast[member.id] = member.actor
	walk.step(self,isle,dt,feet)
	if ready() and not opening.busy() and pilot.course.completed("settle") and not pilot.course.completed("reach"):
		_threshold(isle,dt)
	if not opening.busy() and ready() and pilot.course.completed("register") and not pilot.course.completed("stabilize"):
		_rest_in_ring(isle,dt)
	elif opening.busy():
		var result := opening.step(h,isle,dt)
		match result:
			"landed":
				if not pilot.course.completed("fall"):
					_welcome = note("fall","portal","mat_contact")
			"interrupted":
				_scan_cancelled()
			"stable":
				_manual_scan = true
				if can_examine(isle) and pilot.complete_intake():
					refresh_guide()
					_report_tried = _talk("clinic",false)
				elif ready() and h.store.error.is_empty():
					h.notify(fixtures.text("Reading not saved. Stand still in the ring and try again."))
			"treated":
				desk.report()
			"stood":
				_welcome = false
				if not note("rise","portal","stood_up") and ready() and not pilot.course.completed("rise"):
					opening.arrive(h,isle,pilot)
	# A lost connection between the reading and the answer must not
	# require another scan. Never reopen a dismissed answer each frame.
	if not _report_tried and not opening.busy() and not h.speech.visible and not h.paused \
			and pilot.anchor == "clinic" and pilot.course.completed("stabilize") \
			and not pilot.course.completed("allot") and not pilot.course.examined("stable_report") \
			and _in(isle,"clinic"):
		_report_tried = _talk("clinic",false)
	if _welcome and opening.waiting() and not h.speech.visible and _cast.has("portal"):
		_welcome = not _talk("portal",true)
	_seek(isle,feet,dt)

func hint(ribbon) -> bool:
	if not ready() or h.speech.visible or h.menu.visible:
		return false
	if trial.active():
		var row := trial.card()
		if row.is_empty():
			return false
		var why: String = row.mistake if not row.mistake.is_empty() else row.explanation
		var brief := Trial.Guide.ribbon(h, row)
		if brief.is_empty():
			return false
		ribbon._hint(row.key,row.hint,why,true,brief)
		return true
	if not h.outside:
		var aboard := deck.card()
		if aboard.is_empty():
			return false
		# A quiet key means the pilot is still looking for the lift or
		# seat. Keep the deck's direction until that action is in reach.
		ribbon._hint(aboard.key,aboard.hint,aboard.explanation,true,aboard.landmark)
		return true
	if in_school() and not parked() and deck.trial_berth(pilot):
		var lift := Trial.Guide.t("Take the lift back aboard.")
		ribbon._hint("",lift,Trial.Guide.t("The shipyard covers fuel at stations."),true,lift)
		return true
	if suit.hint(ribbon):
		return true
	if suit.quiet() and _page.get("chapter", "") == "suit":
		return false
	if _page.is_empty() or h.speech.visible or h.menu.visible:
		return false
	if opening.waiting():
		var ves: Dictionary = Pilot.Course.Voices.PEOPLE.portal
		ribbon._hint(h.prompts.action_symbol(),Pilot.Course.Voices._text(ves.prompt),Pilot.Course.Voices._text(ves.ease))
		return true
	if opening.busy():
		return false
	if ashore():
		var line := Guide.walk_hint(_page,pilot.course.completed("allot"))
		if not line.is_empty():
			# The visible world action already owns its device glyph. A nearby
			# target alone does not mean that its prompt is on screen.
			if h.prompts.bubble.is_visible_in_tree():
				return false
			ribbon._hint("",line,"",true,line)
			return true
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
	if not pilot: return false
	if opening.mode in [Opening.WATCH,Opening.CHUTE]:
		opening.roll.handle(event)
		return true
	if event.is_action("pause_ship"):
		return false
	if desk.resting():
		return desk.rest_input(event)
	if in_tram():
		return _ride_event(event)
	if not opening.busy():
		return suit.handle(event)
	if opening.examining():
		if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):
			opening.leave(h,grounds())
			_scan_cancelled()
		return true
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
		if not pilot.course.completed("fall") and not note("fall","portal","mat_contact"):
			return true
		_talk("portal",true,false,_ves_stage)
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
	h.notify("Wayfarer · " + serial + "  ·  " + Guide.route(boarding.OPEN if pilot.course.completed("clearance") else boarding.CLOSED))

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
	desk.open("card","handover")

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
	if isle and _ward == isle.get_instance_id():
		var tablet := _plaque(isle)
		if not tablet.is_empty():
			return PREFIX + tablet
		var contact := Attention.pick(self,isle,feet,_towards)
		if not contact.is_empty():
			return PREFIX + contact
		var cargo := isle.freight.nearby(h.walker)
		if not cargo.is_empty():
			return PREFIX + cargo
		var resident := Visits.nearby(isle.company,feet)
		if not resident.is_empty():
			return PREFIX + resident
	return ""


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
		return fixtures.text("Read the hull number" if id == "frame" else "Check the gangway plate")
	if id == "reader" and not pilot.course.completed("stabilize"):
		return Intake.t("Start the scan")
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
		"old_mat": _inspect(key)
		"pass_tray": desk.open("tray")
		"flight_pod","service_pod": h.menu.open_studio(key)
		"steel_case","gun_case":
			_at_smith()
			desk.open("smith",key)
		"mirror": desk.open("mirror")
		"reader":
			if pilot.course.completed("stabilize"):
				desk.open("clinic")
			else:
				_start_reading(grounds())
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
	if key != "old_mat":
		return
	var options := {"camera":false,"blocked":true,"alive":_at_object.bind(visit),"done":_object_answer.bind(visit)}
	var pages: Array[String] = []
	pages.append(fixtures.text("These boards are a little shorter than the rest. A little stone bird peeks through the gap."))
	if pilot.course.completed("sketch"):
		pages.append(fixtures.text("This is where the path ends. But why leave a dry blanket here? Maybe Ves can explain that note on the sketch."))
	else:
		pages.append(fixtures.text("Olin keeps the first sketch of this shore in the archive."))
	var action := "Note the find" if not pilot.course.examined("old_mat") else ""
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
	if key == "old_mat" and not pilot.course.examined(key):
		if pilot.visit("portal",key):
			h.notify(fixtures.text("Stone bird by the portal · noted"))
		elif h.store.error.is_empty():
			h.notify(fixtures.text("Couldn’t save the note. Inspect the boards again."))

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


const QuayOrder = preload("quay_order.gd")

func _quay_order(chat: Dictionary) -> void:
	var address := card_counter()
	if address.is_empty():
		return
	var shown := QuayOrder.read(self)
	if shown.is_empty():
		return
	var work := shown.has("shift")
	if (work or shown.has("lot")) and chat.options.get("choices",[]).size() >= h.speech.Page.PER_SET:
		return
	if work or shown.has("lot") or shown.get("reason") in ["hold","fuel"]:
		chat.pages = []
	chat.pages.append(QuayOrder.line(h,shown))
	if not chat.options.has("choices"):
		chat.options.choices = [
			{"id":"ferry","title":Intake.t("Ferry times")},
			{"id":"later","title":Pilot.Course.Voices._text("Another time")},
		]
	if work or shown.has("lot"):
		var replies: Array = chat.options.choices
		# Both are on the same map page. Keep room for the rod and the exit.
		if work and QuayOrder.has_survey(pilot.world):
			for reply: Dictionary in replies:
				if reply.id == "ferry":
					reply.title = QuayOrder.t("Ferry times and surveys")
		var key := "quay_work" if work else "waybill"
		var title := QuayOrder.t("Show me the job") if work else QuayOrder.t("See waybill")
		replies.insert(replies.size()-1,{"id":key,"title":title})
		chat.options.alive = _same_counter.bind(address)
		chat.options.done = _quay_answer.bind(address,shown,chat.options.done)


func _quay_answer(answer: String, address: Dictionary, shown: Dictionary, ordinary: Callable) -> void:
	if answer != ("quay_work" if shown.has("shift") else "waybill"):
		ordinary.call(answer)
		return
	if h.paused or h.speech.visible or not _same_counter(address):
		return
	address.clear()
	if not pilot.course.met("quay"):
		pilot.visit("quay")
	if not QuayOrder.open(self,shown):
		h.notify(h.computer.Quay.t(h.computer,"Listing changed") if shown.has("shift") else
				QuayOrder.t("That waybill’s changed. Ask Idra for the latest."))


func _has_procedure() -> bool:
	if not pilot.course.graduated:
		return false
	var book := pilot.career
	if book.rank > book.applied:
		return true
	for field: String in Pilot.Career.Catalog.IDS:
		if book.available(field) > 0:
			return true
	return false

func _talk(id: String, greeting: bool, radio := false, phase := "") -> bool:
	if not ready() or not _cast.has(id):
		return false
	var wearing := id in ["court","academy"] and suit.outfit.wearing(h.walker)
	var chat := pilot.course.conversation(id,wearing,id == "clinic" and _has_procedure())
	if chat.is_empty():
		return false
	if greeting:
		if not opening.waiting() or id != "portal" or not pilot.course.completed("fall"):
			return false
		opening.showing_desk = not phase.is_empty()
		Reception.welcome(chat,phase)
	elif id == "reception" and not pilot.course.completed("stabilize"):
		if phase == "ship" and pilot.course.completed("register"):
			chat.pages = [Pilot.Course.Voices._text(Pilot.Course.Voices.PEOPLE.reception.wayfarer)]
		elif not Reception.prepare(self,chat):
			return false
	elif id == "court" and pilot.course.completed("reach"):
		chat.options.choices = suit.choices()
	elif id == "quay" and not pilot.gear.issued_field("rod") and not pilot.gear.in_range():
		chat.pages.append(Intake.t("Fancy a bit of fishing? Take my spare rod. I like to cast just as the ferry pulls away."))
		chat.options.choices = [
			{"id":"ferry","title":Intake.t("Ferry times")},
			{"id":"rod","title":Intake.t("Take the fishing rod")},
			{"id":"later","title":Pilot.Course.Voices._text("Another time")},
		]
	elif id == "reception" and pilot.course.completed("stabilize"):
		if not pilot.course.completed("allot"):
			if h.speech.visible or h.paused or nearby() != PREFIX + id:
				return false
			if pilot.prepare_tray():
				refresh_guide()
		Intake.at_desk(pilot,chat)
	if id == "clinic" and pilot.course.completed("stabilize") and not pilot.course.examined("stable_report"):
		# Asha stays at her post across the scanner. The player can be on
		# either side of the hoop when the result is delivered.
		chat.options["range"] = 6.25
	if id == "reception" and pilot.course.completed("pass_claim"):
		chat.options.choices = [
			{"id":"card","title":fixtures.text("View my record")},
			{"id":"later","title":Pilot.Course.Voices._text("Another time")},
		]
	var serial := ""
	if id == "yard" and parked() and not pilot.course.graduated and pilot.course.available("clearance") \
			and not pilot.course.completed("clearance"):
		serial = grounds().slip.gangway_order() if grounds() else ""
		if boarding.bound(self,h.studio.dock_gate,serial):
			chat.pages = [Guide.route("Let’s see… %s. Matches the hull. Give me the word and I’ll unlock the lift for your trial. Bring her back here and we’ll sign the papers by the crane.") % serial]
			chat.options.choices = [
				{"id":"later","title":fixtures.text("Come back later")},
				{"id":"release","title":Guide.route("Let’s take her up.")},
			]
		else:
			chat.pages = [Guide.route("Hold on. %s… I can’t match the hull over the lift to your order. I can’t let you aboard yet.") % serial]
	elif id == "yard" and pilot.course.ready_to_graduate() and parked():
		serial = pilot.course.serial()
		chat.pages.append("Wayfarer · "+serial)
		chat.options.choices = [
			{"id":"later","title":fixtures.text("Come back later")},
			{"id":"sign","title":fixtures.text("I’ll sign for Wayfarer.")},
		]
	chat.options["done"] = _answer.bind(id,pilot.actor,_ward,greeting,serial,radio)
	if radio:
		chat.options["camera"] = false
		chat.options["blocked"] = true
		chat.options["alive"] = _at_call_box
		return h.speech.begin(chat.identity,chat.name_tag,chat.pages,null,chat.options)
	chat.options["height"] = _cast[id].portrait_height()
	h.study.dialogue(id,chat,_cast[id])
	h.weapons.dialogue(id,chat)
	suit.dialogue(id,chat)
	if id == "quay" and pilot.course.graduated:
		_quay_order(chat)
	# Give Kit the first word about Tavi. The harbour recap is still
	# available on the walk and when the pilot comes back to ask Kit.
	if id == "academy" and pilot.course.met(id):
		walk.catch_up(chat,self)
	if greeting:
		chat.options["camera"] = false
	var began: bool = h.speech.begin(chat.identity,chat.name_tag,chat.pages,_cast[id],chat.options)
	if began and id in ["portal","reception"]:
		Reception.point(self,_cast[id],id,phase)
	return began

func _answer(answer: String, id: String, owner: String, ward: int, greeting: bool, serial: String, radio := false) -> void:
	if not ready() or owner != pilot.actor or not ashore() or _ward != ward:
		return
	if greeting:
		if id != "portal" or not opening.waiting():
			return
		match answer:
			"hand": _rise()
			"lost","about":
				_ves_stage = answer
				_talk("portal",true,false,answer)
			"wait":
				if not _ves_stage.is_empty():
					_ves_stage = "ready"
		return
	if answer.is_empty():
		return
	if id == "reception" and answer == "registered":
		if pilot.course.completed("register"):
			_talk(id,false)
		return
	if id == "clinic" and pilot.course.completed("register"):
		var fact := "stable_report" if pilot.course.completed("stabilize") else "scanner_brief"
		if not pilot.course.examined(fact):
			pilot.visit(id,fact)
	elif id == "reception" and pilot.course.completed("allot") and not pilot.course.examined("tray_brief"):
		pilot.visit(id,"tray_brief")
	elif not pilot.course.met(id):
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
			if answer == "release" and not serial.is_empty():
				_release(serial,radio)
			elif answer == "sign" and not serial.is_empty():
				_sign(serial)
		"court":
			suit.answer(answer)
		"council":
			desk.open_map("work")
		"quay":
			if answer == "rod":
				if nearby() == PREFIX + id and pilot.issue_field("rod","quay"):
					h.notify(Intake.t("Fishing rod · in your bag"))
				elif h.store.error.is_empty():
					h.notify(Intake.t("Ask Idra at the quay for a fishing rod."))
			elif answer != "later":
				desk.open_map("work","alder")
		"academy":
			if answer == "open_atlas":
				desk.open_map("atlas")
		"smith":
			_at_smith()
			desk.open("smith")
		"reception":
			if answer == "ship" and pilot.course.completed("register"):
				_talk(id,false,false,"ship")
			elif answer == "card" and pilot.course.completed("pass_claim"):
				desk.open("card")
