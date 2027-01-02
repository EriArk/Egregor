# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal books use Start's one modal slot. The owner supplies already
## normalised events from MenuPad, including mouse events from MenuPointer.
const Card = preload("../pilot_card/folio.gd")
const Held = preload("../pilot_card/hand_card.gd")
const Presentation = preload("../pilot_card/presentation.gd")
const Kit = preload("../kit_folio/folio.gd")
const Commission = preload("../armory/commission.gd")
const Duty = preload("../registry/duty.gd")
const Tray = preload("../intake_folio/tray.gd")
const Intake = preload("../intake_folio/folio.gd")
const Clinic = preload("../clinic_folio/folio.gd")
const BreakFolio = preload("../campus_break/folio.gd")
const Recess = preload("../campus_break/recess.gd")
const Atlas = preload("../school_map/folio.gd")
const ROOMS := {"clinic":"reader","capsules":"chamber","council":"board"}
const Portrait = preload("../inventory_portrait.gd")
const Pilot = preload("profile.gd")
const Lang = preload("../game_language.gd")
var h
var kind := ""
var source := ""
var _owner := ""
var _revision := 0
var _current
var _pass: Card
var _counter := {}
var _audience := {}
var _kit: Kit
var _payment_note := ""
var _smith_dirty := false
var _smith_ok := false
var _smith_notice := ""
var _tray: Tray
var _tray_ward := 0
var _tray_pilot := 0
var _intake: Intake
var dressing := preload("dressing.gd").new()
var _clinic: Clinic
var _map: Atlas
var _break_page: BreakFolio
var _archive_visit: Recess
var _rest: Recess
var _session := {}
var _portrait: Portrait
var _hand: BoneAttachment3D
var _hold := 0.

func bind(home) -> void:
	h = home

func _mount(view: Control) -> void:
	view.hide()
	h.menu.add_child(view)
	view.set_prompts(h.prompts)
	view.close_requested.connect(back)

func _init_pass() -> void:
	if not is_instance_valid(_pass):
		_pass = Card.new()
		_mount(_pass)
		_pass.route_requested.connect(_route)
		_pass.title_requested.connect(_title)
		_pass.show_requested.connect(_show)
		_pass.present_requested.connect(_show.bind(true))
		_pass.group_requested.connect(_show.bind(false,true))

# A tray belongs to this specific visit. A re-created reception or another
# active pilot at the very same coordinates cannot use its open sheet.
func _at_tray(p: Pilot) -> bool:
	if not p.active() or not p.course.completed("allot") or not h.day.ashore() \
			or h.riding or h.walker.seated or h.transit_locked or h.suspended_for_focus \
			or h.closing or h.comms.visible or h.day.opening.busy():
		return false
	var isle = h.day.grounds()
	return isle != null and not isle.tram.riding() and _tray_ward == h.day._ward \
			and _tray_ward == isle.get_instance_id() and _tray_pilot == p.get_instance_id() \
			and h.day.fixtures.reaches("pass_tray",isle.origin.to_local(h.walker.global_position))


func _start_tray(p: Pilot) -> bool:
	_tray_ward = h.day._ward
	_tray_pilot = p.get_instance_id()
	if not _at_tray(p):
		return false
	if not is_instance_valid(_tray):
		_tray = Tray.new()
		_mount(_tray)
		_tray.take_requested.connect(_receive)
	_current = _tray
	if not _contents(p):
		return false
	if h.sound.enabled:
		h.sound.cue("relay",-11.,.93)
	return true


func _contents(p: Pilot, error := "") -> bool:
	var bag: Array[String] = []
	for item: Dictionary in p.gear.inventory():
		if not item.on_wall:
			bag.append(Pilot.Passport.Catalog.card(item.sku).name)
	_revision = h.day._revision
	return _tray.bind_items({"items":p.remaining(),"room":p.room(),"name":p.card.name,
			"outfit":p.uniform_set(),"bag":bag},_revision,error)


func _receive(id: String, revision: int) -> void:
	if kind != "tray" or _current != _tray or revision != _revision:
		return
	if not _owned(revision):
		back()
		return
	var p: Pilot = h.day.pilot
	if not _at_tray(p):
		back()
		return
	var ok := p.collect_item(id)
	if ok:
		if h.sound.enabled:
			h.sound.cue("pier_waybill",-14.,1.17)
		h.day.refresh_guide()
	var error := "" if ok else Tray.Sheet.t("Try again or come back later.")
	if not _contents(p,error):
		back()


func _start_form(p: Pilot) -> bool:
	if not p.course.completed("settle") or not p.course.completed("register") \
			or not h.day.ashore() or not h.arrival_identity_resolved:
		return false
	if not is_instance_valid(_intake):
		_intake = Intake.new()
		_mount(_intake)
		_intake.confirm_requested.connect(_confirm)
		_intake.appearance_requested.connect(_appearance)
	_current = _intake
	return _intake.bind_models(h.walker,_personal(),h.fitting.equipped_set,true)

func _appearance(version: int) -> void:
	if kind != "mirror" or _intake != _current or not _owned(version):
		back()
		return
	_intake.hide()
	kind = "appearance"
	if not dressing.start(self,true):
		dressing._return_to_mirror(self)
		return
	_current.show()
	fit()


func _confirm(spoken: String, call: String, outfit: String, revision: int) -> void:
	if kind != "mirror" or not _owned(revision) or not h.day.ashore():
		back()
		return
	var p: Pilot = h.day.pilot
	if not p.confirm(spoken,call,outfit,true):
		if not _intake.retry(revision):
			back()
		return
	# The wardrobe and the portrait use the same on-disk selection. A failed
	# write above never changes the model or the pilot's fitted equipment.
	h.fitting.equipped_set = p.card.uniform
	h.fitting.show_set(p.card.uniform)
	back()
	h.day.refresh_guide()

func _at_room(page: String) -> bool:
	if not h.day.ashore() or not ROOMS.has(page) or h.riding or h.walker.seated:
		return false
	var isle = h.day.grounds()
	return isle != null and h.day.fixtures.reaches(ROOMS[page],isle.origin.to_local(h.walker.global_position))

func _start_visit(p: Pilot, page: String) -> bool:
	if not _at_room(page) or not p.course.completed("stabilize"):
		return false
	if not is_instance_valid(_clinic):
		_clinic = Clinic.new()
		_mount(_clinic)
		_clinic.route_requested.connect(_route)
		_clinic.action_requested.connect(_treat)
		_clinic.scan_requested.connect(_scan)
	_current = _clinic
	return _clinic.bind_pilot(p,page,_revision)

func _scan(revision: int) -> void:
	_treat({"kind":"scan"},"",revision)

func _treat(action: Dictionary, base: String, revision: int) -> void:
	if _current != _clinic or not _owned(revision) or not _at_room(kind) or not _session.is_empty():
		if _session.is_empty() and is_instance_valid(_clinic):
			_clinic.clear_profile()
		if _current == _clinic:
			back()
		return
	var ticket := _clinic.pending_id()
	if ticket <= 0:
		return
	var p: Pilot = h.day.pilot
	var film: String = {"general":"general","effect":"special","scan":"scan"}.get(action.kind,"")
	var ok := false
	if kind == "council" and action.kind == "trial":
		ok = p.accept(action,base)
	elif kind == "clinic" and action.kind == "scan" or kind == "capsules" and action.kind in ["general","effect"]:
		ok = h.day.opening.examine(h,h.day.grounds(),film)
		if ok and action.kind != "scan":
			# Confirm the exact quote once. An interrupted or skipped shot never
			# launches the transaction again. Practice and commissions have no
			# financial operation id and never enter this path.
			var op := Crypto.new().generate_random_bytes(16).hex_encode()
			ok = p.accept(action,base,op)
			if not ok:
				h.day.opening.leave(h,h.day.grounds())
	if ok and action.kind != "scan":
		h.day.refresh_guide()
	_revision = h.day._revision
	if ok and not film.is_empty():
		_session = {"page":kind,"actor":_owner,"ticket":ticket,"revision":_revision}
		h._pause(false)
	elif not _clinic.resolve(p,_revision,ticket,ok):
		_clinic.clear_profile()
		back()

func cancel_report() -> void:
	if not _session.is_empty():
		_session = {}
		if is_instance_valid(_clinic):
			_clinic.clear_profile()

func report() -> void:
	if _session.is_empty():
		return
	var next := _session
	_session = {}
	if not h.day.ready() or h.paused or h.closing or h.suspended_for_focus or not kind.is_empty() \
			or next.actor != h.day.pilot.actor or next.revision != h.day._revision or not _at_room(next.page) \
			or not _clinic.resolve(h.day.pilot,next.revision,next.ticket,true):
		_clinic.clear_profile()
		return
	_current = _clinic
	_owner = next.actor
	_revision = next.revision
	kind = next.page
	source = ""
	h._pause(true)
	h.menu.build("campus")
	_clinic.show()
	fit()

func _init_kit() -> void:
	if not is_instance_valid(_kit):
		_kit = Kit.new()
		_mount(_kit)
		_kit.proposal.connect(_proposal)
		_kit.try_requested.connect(_try_model)
		h.computer.wallet.armory.resolved.connect(_smith_resolved)
		h.computer.captain_freight.changed.connect(_smith_balance)

func _personal() -> Dictionary:
	var p: Pilot = h.day.pilot
	return p.card.form(h,p.actor,_revision)

func _issue_balance() -> void:
	if _current == _pass and kind == "card" and _owned(_revision):
		_pass.show_receipt(h.computer.wallet.handover())

func _read_pass() -> bool:
	var p: Pilot = h.day.pilot
	_counter = h.day.card_counter()
	_audience = {}
	if _counter.is_empty() and h.day.ashore():
		var shore = h.region_session.shore
		_audience = shore.campus.audience(shore)
	return _pass.bind_models(p.course,p.career,p.world.keel,_personal(),
			_portrait.texture if is_instance_valid(_portrait) else null,not _counter.is_empty(),_audience.get("others",0))

func _stock() -> Dictionary:
	var p: Pilot = h.day.pilot
	var page := _personal()
	page.merge({"wand":p.course.has_wand(),"favorites":p.card.favorites.duplicate(),
		"dorm":p.course.completed("settle")})
	if kind == "smith":
		page["can_try"] = h.day.tryout.can_request
		page["trade"] = _at_counter() and not h.computer.wallet.pending() and not p.gear.in_range()
		page["credits"] = h.computer.wallet.armory_total()
		page["materials"] = h.store.drift.stock.duplicate()
		page["gear_duty"] = {}
		for key: String in Commission.SERVICES:
			page.gear_duty[key] = Duty.why(p.world, key)
	return page

func _at_counter() -> bool:
	if not h.day.ashore() or not h.day.ready():
		return false
	var isle = h.day.grounds()
	return isle != null and h.walker.global_position.distance_squared_to(
			isle.origin.to_global(isle.trail.staff("smith"))) < 3.2*3.2

# Both fixtures address the same owner's Loadout. Recheck physical access
# on confirmation, including when a change of scene interrupted a modal.
func _at_storage(page: String) -> bool:
	if page == "wall":
		if h.day.pilot.course.graduated:
			return h.day.deck.personal_storage()
		return not h.outside and not h.walker.seated
	if page != "locker" or not h.day.ashore() or h.riding or h.walker.seated \
			or not Recess._open(Recess.LOCKER,h.day.pilot.course):
		return false
	var isle = h.day.grounds()
	return isle != null and h.day._ward == isle.get_instance_id() and is_finite(
		Recess.distance(Recess.LOCKER,isle.origin.to_local(h.walker.global_position)))

func open_map(page := "island", focus := "") -> bool:
	return open("map",page,focus)

func open_timetable() -> bool:
	if not open_map("work","alder"):
		return false
	# The board may have refreshed without a sailing. Never substitute
	# whichever contract happens to be first or inspect a lesson for them.
	var row := _map.layout()
	if row.get("key") == "alder" and row.get("kind") == "ferry":
		return true
	back()
	return false

func _start_map(page: String, focus: String) -> bool:
	if not h.day.ashore():
		return false
	if not is_instance_valid(_map):
		_map = Atlas.new()
		_mount(_map)
		_map.route_requested.connect(_pin)
		_map.inspected.connect(_saw)
		_map.works_requested.connect(_adjust_works)
	_current = _map
	return _map.bind_pilot(h,page,focus,h.day.marker())

func _adjust_works(order: Dictionary) -> void:
	if _current != _map or kind != "map" or not _owned(_revision) or not h.day.ashore():
		back()
		return
	var reply: Dictionary = h.kit.works.activate(h,order)
	_revision = h.day._revision
	if reply.close:
		back()
		h.notify(reply.message)
	else:
		_map.works_reply(reply)

func _pin(command: String, id: String, point: Vector3) -> void:
	if _current != _map or not _owned(_revision) or not h.day.ashore():
		return
	if h.day.pin(command,id,point):
		_revision = h.day._revision
		_map.set_marker(h.day.marker())

func _saw(section: String, packet: Dictionary) -> void:
	if _current != _map or not _owned(_revision) or not h.day.ashore():
		return
	h.day.inspected(section,packet)
	_revision = h.day._revision

func _begin(page: String, part: String, focus: String) -> bool:
	var p: Pilot = h.day.pilot
	_revision = h.day._revision
	_owner = p.actor
	kind = page
	match page:
		"recess":
			if not is_instance_valid(_break_page):
				_break_page = BreakFolio.new()
				_mount(_break_page)
				_break_page.stay_requested.connect(_stay)
				_break_page.lab_requested.connect(_lab_chart)
			_current = _break_page
			return _break_page.bind_models(h.day,part)
		"map":
			return _start_map(part,focus)
		"clinic","capsules","council":
			return _start_visit(p,page)
		"tray":
			return _start_tray(p)
		"mirror":
			return _start_form(p)
		"appearance":
			return dressing.start(self,false)
		"card":
			_init_pass()
			_current = _pass
			if not is_instance_valid(_portrait):
				_portrait = Portrait.new()
				h.menu.add_child(_portrait)
				_portrait.hide()
				if not _portrait.load_pilot(h.walker,h.profile):
					_portrait.free()
					_portrait = null
			if not _read_pass():
				return false
			if part == "handover" and p.course.graduated:
				h.computer.captain_freight.changed.connect(_issue_balance)
				_issue_balance()
			return true
		"inventory","smith","wall","locker":
			if page == "smith" and not _at_counter():
				return false
			if page in ["wall","locker"] and not _at_storage(page):
				return false
			_init_kit()
			_current = _kit
			var stock := _stock()
			if page == "smith":
				stock.sku = h.day.tryout.display(p.actor,part)
			if not _kit.bind_models(p.gear,stock,page):
				return false
			if page == "smith":
				h.day.tryout.recalled(p.actor,stock.sku)
				var wallet = h.computer.wallet
				_kit._status(wallet.armory.hint(wallet))
			return true
	return false

func _stay(visit: Recess) -> void:
	if kind != "recess" or _current != _break_page or not _break_page.offered(visit):
		return
	var allowed: bool = source.is_empty() and h.paused and h.menu.page == "campus" \
			and visit.current() and h.day.pilot.actor == _owner
	back()
	# Closing the book can release a profile or a room. Recheck before use.
	if allowed and not _rest and visit.settle(h):
		_rest = visit

func resting() -> bool:
	return _rest != null

func stand(animate := false) -> bool:
	if not _rest:
		return false
	var active := _rest
	_rest = null
	active.stand(h,animate)
	return true

func rest_input(e: InputEvent) -> bool:
	if e.is_action_pressed("quick_ship"):
		stand()
		h._open_walk_menu()
		return true
	if e.is_action_pressed("personal_inventory"):
		stand()
		return false
	for action in ["field_interact","interact","field_jump","cancel_ship","ui_cancel","ui_accept"]:
		if e.is_action_pressed(action):
			return stand(true)
	# Leave touch and mouse to the regular world prompt, START to StartMenu.
	return e is InputEventJoypadButton or e is InputEventJoypadMotion

func open(page: String, part := "", focus := "") -> bool:
	if not h.day.ready() or not kind.is_empty() or not _session.is_empty() or h.speech.visible or h.transit_locked \
			or h.suspended_for_focus or h.closing or h.comms.visible:
		return false
	var menu = h.menu
	var from_page: String = menu.page if h.paused else ""
	if from_page not in ["","root","inventory"]:
		return false
	# Continue after a failed quit opens the original arrival fitting.
	# Both Back and confirmation hand control to the opening sequence.
	source = "" if page == "appearance" else from_page
	if not _begin(page,part,focus):
		dismiss()
		return false
	if not h.paused:
		h._pause(true)
	menu.return_index = menu.highlighted
	menu.build("campus")
	_current.show()
	fit()
	return true

func fit() -> void:
	if is_instance_valid(_current):
		_current.fit(h.get_viewport().get_visible_rect().size)

func handle(e: InputEvent) -> void:
	# A read-only store temporarily makes ready() false. Keep this pilot's
	# private preview usable, with all writes still checked by the profile.
	if not is_instance_valid(_current) or not h.day.pilot or h.day.pilot.actor != _owner \
			or not (h.day.ready() or (kind == "appearance" and not h.store.writable and dressing._live(self))):
		back()
		return
	if not _current.handle_event(e) and e.is_action_pressed("pause_ship"):
		if kind == "appearance":
			dressing.depart(self)
		else:
			back()
	if kind == "smith":
		poll_smith()

func surface() -> String:
	if is_instance_valid(_current):
		if _current.has_method("input_surface"):
			return kind+"/"+_current.input_surface()
		if _current.has_method("layout"):
			return kind+"/"+str(_current.layout().get("page",""))
	return kind

# A chart opened from a filed survey occupies the same modal slot. It
# shows the actual port without setting a marker, course or appointment.
func _lab_chart(visit: Recess) -> void:
	if kind != "recess" or _current != _break_page or visit.key != Recess.CHART:
		return
	if not _owned(_revision) or not visit.current():
		back()
		return
	var contact := str(preload("../expedition_duty/plan.gd").LAB)
	if not _start_map("atlas",contact) or _map.layout().get("key") != contact:
		_current = _break_page
		_break_page.lab_unavailable()
		return
	_archive_visit = visit
	_break_page.hide()
	kind = "map"
	_map.show()
	fit()


func _return_to_archive() -> bool:
	var visit := _archive_visit
	_archive_visit = null
	if kind != "map" or not _owned(_revision) or not visit.current():
		return false
	if not _break_page.bind_models(h.day,Recess.CHART) or not _break_page.return_to_records():
		_break_page.clear_profile()
		return false
	_map.hide()
	_current = _break_page
	kind = "recess"
	_break_page.show()
	fit()
	return true


func back() -> void:
	if _archive_visit and _return_to_archive():
		return
	var previous := source
	dismiss()
	if not h.paused or h.menu.page != "campus":
		return
	if previous == "":
		h._pause(false)
	else:
		h.menu.build(previous)

func dismiss() -> void:
	if kind == "card" and is_instance_valid(_pass):
		if h.computer.captain_freight.changed.is_connected(_issue_balance):
			h.computer.captain_freight.changed.disconnect(_issue_balance)
		_pass.show_receipt({})
	_archive_visit = null
	_counter = {}
	_audience = {}
	if kind == "smith":
		h.computer.wallet.armory.cancel()
		_smith_dirty = false
		_smith_notice = ""
	if is_instance_valid(_tray) and _tray == _current:
		_tray.clear_profile()
	_tray_ward = 0
	_tray_pilot = 0
	if kind == "appearance":
		dressing.clear_page()
	if is_instance_valid(_intake) and (_intake == _current or kind == "appearance"):
		_intake.clear_profile()
	if is_instance_valid(_current):
		_current.hide()
	if is_instance_valid(_portrait):
		_portrait.queue_free()
	_portrait = null
	_current = null
	_owner = ""
	kind = ""
	source = ""

func clear() -> void:
	stand()
	dismiss()
	dressing.forget()
	_session = {}
	for page in [_pass,_kit,_intake,_tray,_clinic,_map,_break_page]:
		if is_instance_valid(page):
			page.clear_profile()
	_drop()

func _owned(version: int) -> bool:
	return kind != "" and h.day.ready() and _owner == h.day.pilot.actor \
			and version == _revision and _revision == h.day._revision

func _route(place: String, revision: int) -> void:
	if not _owned(revision):
		return
	dismiss()
	h._pause(false)
	h.day.set_destination(place)

func _title(id: String, revision: int) -> void:
	if not _owned(revision):
		back()
		return
	var p: Pilot = h.day.pilot
	var order := {"kind":"title","owner":p.actor,"id":id}
	var quote := p.career.preview(order,p.course.has_wand())
	if quote.ok:
		p.accept(order,quote.base)
	_revision = h.day._revision
	if not _read_pass():
		back()

func _show(data: Dictionary, revision: int, to_idra := false, to_group := false) -> void:
	if kind != "card" or _current != _pass or not h.paused or h.menu.page != "campus" \
			or not is_instance_valid(_pass) or not _pass.is_visible_in_tree():
		return
	var address := _counter
	var at_idra := not address.is_empty()
	if not _owned(revision) or not Held.valid(data) or not _pass._book or not _pass._book.current() \
			or _pass._book.at_idra != to_idra or to_idra != at_idra \
			or (to_idra and address != h.day.card_counter()):
		_pass.show_failed(Presentation.t("Nothing shown. Reopen your card."))
		return
	var w = h.walker
	if w.seated:
		_pass.show_failed(Presentation.t("Stand up and free your hands first."))
		return
	var busy := Presentation.t("You can't show your card in this pose.")
	if not w.can_explore() or h.riding or h.editing or w.helm_transfer.active or w.parkour.mode != "" \
			or not is_instance_valid(w.skeleton) or not w.pose.bones.has("hand.R"):
		_pass.show_failed(busy)
		return
	_drop()
	var bone: String = w.skeleton.get_bone_name(w.pose.bones["hand.R"])
	_hand = Held.attach(w.skeleton,bone,data)
	if not _hand:
		_pass.show_failed(busy)
		return
	if to_group:
		var shore = h.region_session.shore
		if to_idra or _pass.take_presentation(revision,true) != data \
				or not shore.campus.present(shore,_hand,_audience,data):
			_drop()
			_pass.show_failed(Presentation.t("Group changed. Nothing shared."))
			return
	h.kit.stow()
	_hold = 4.
	var hand := _hand.get_instance_id()
	dismiss()
	h._pause(false)
	if to_idra and not h.day.present_card(address,hand):
		put_away(hand)
		h.notify(Presentation.t("Idra couldn't see the card. Please try again."))

func take_presentation(hand: int) -> Dictionary:
	if not is_instance_valid(_pass) or not is_instance_valid(_hand) or _hand.get_instance_id() != hand \
			or _hand.is_queued_for_deletion() or _hand.get_parent() != h.walker.skeleton:
		return {}
	return _pass.take_presentation(h.day._revision)

func put_away(hand: int) -> void:
	if is_instance_valid(_hand) and _hand.get_instance_id() == hand:
		_drop()

func _drop() -> void:
	if is_instance_valid(_hand):
		_hand.queue_free()
	_hand = null
	_hold = 0.

func step(dt: float) -> void:
	if _rest and not _rest.occupied(h):
		stand()
	if _hold <= 0.:
		return
	_hold -= dt
	if _hold <= 0. or h.walker.seated or h.kit.slot != 0 or h.riding or not h.day.ready():
		_drop()

func _proposal(action: Dictionary, ticket: int) -> void:
	if not _owned(action.get("revision",-1)) or action.get("owner") != _owner \
			or action.get("mode") != kind or _current != _kit:
		back()
		return
	var p: Pilot = h.day.pilot
	_payment_note = ""
	var ok := _apply_kit(p,ticket,action)
	_revision = h.day._revision
	if not _kit.rebind(ticket,p.gear,_stock(),ok,_payment_note):
		_kit.clear_profile()
		back()
	elif action.kind == "trade" and h.computer.wallet.pending():
		_kit._status(_payment_note)

func _apply_kit(p: Pilot, ticket: int, action: Dictionary) -> bool:
	if kind in ["wall","locker"] and not _at_storage(kind):
		return false
	if kind == "smith" and not _at_counter():
		return false
	if action.kind == "favorite":
		var changed := _kit.apply_draft(ticket,action)
		if changed.is_empty():
			return false
		var old := p.card.favorites
		p.card.favorites = changed.favorites
		if h.day._save():
			return true
		p.card.favorites = old
		return false
	if p.gear.in_range():
		return false
	var draft := Pilot.Loadout.new()
	if not draft.restore(p.gear.snapshot(),p.actor):
		return false
	var receipt := _kit.apply_draft(ticket,action,draft)
	if receipt.is_empty():
		return false
	if action.kind == "trade":
		if kind != "smith" or not _at_counter() or h.computer.wallet.pending():
			return false
		var offer: Dictionary = action.offer
		if receipt.operation_id != offer.operation_id:
			return false
		h.kit.cancel_use()
		var guard := _same_offer.bind(_revision,offer.operation_id)
		_payment_note = h.computer.wallet.pay_armory(offer,guard)
		return _payment_note.is_empty()
	h.kit.cancel_use()
	return p._publish(p.course,p.career,draft,p.anchor)

func _reading_smith(revision: int) -> bool:
	if kind != "smith" or _current != _kit or not _owned(revision) or not _at_counter() \
			or h.closing or h.transit_locked or h.suspended_for_focus or not h.paused \
			or h.menu.page != "campus" or not is_instance_valid(_kit) or not _kit.is_visible_in_tree() \
			or _kit._index < 0 or _kit._index >= _kit._rows.size():
		return false
	return true


func _try_model(sku: String) -> void:
	if not _reading_smith(_revision) or _kit._pending or _kit._decision or not _kit._book \
			or not _kit._book.current() or _kit._book.mode != "smith" or h.day.pilot.gear.in_range() \
			or not h.day.pilot.course.completed("rise") or _kit._rows[_kit._index].get("try_sku") != sku:
		return
	# The desk does not issue or equip anything. One more explicit action
	# on the marked ground is required to begin a temporary loan.
	var place: String = h.day.tryout.request(_owner,sku)
	if not place.is_empty():
		_route(place,_revision)


func _same_offer(revision: int, operation: String) -> bool:
	if not _reading_smith(revision):
		return false
	var command: Dictionary = _kit._rows[_kit._index].get("command",{})
	return command.get("kind") == "trade" and command.offer.operation_id == operation

func _smith_resolved(ok: bool, note: String) -> void:
	if kind == "smith" and _current == _kit and h.day.ready() and h.day.pilot.actor == _owner:
		_smith_ok = ok
		_smith_notice = note
		_smith_dirty = true
		_refresh_smith()

func _smith_balance() -> void:
	if kind == "smith" and _current == _kit and h.day.ready() and _kit._book \
			and _kit._book.credits != h.computer.wallet.armory_total():
		_smith_dirty = true

func _refresh_smith() -> void:
	if not _smith_dirty or _kit._pending or _kit._editing() or _kit._decision:
		return
	_smith_dirty = false
	if _smith_notice.is_empty():
		_smith_notice = _kit._message
		_smith_ok = not _kit._error
	_revision = h.day._revision
	if not _kit.bind_models(h.day.pilot.gear,_stock(),"smith"):
		back()
		return
	if not _smith_notice.is_empty():
		_kit._status(_smith_notice,not _smith_ok)
		_smith_notice = ""

func poll_smith() -> void:
	if kind != "smith" or _current != _kit:
		return
	var wallet = h.computer.wallet
	if h.closing or h.suspended_for_focus or not h.day.ready() or not _at_counter() or _owner != h.day.pilot.actor:
		wallet.armory.cancel()
		return
	wallet.armory.poll(wallet)
	_refresh_smith()
