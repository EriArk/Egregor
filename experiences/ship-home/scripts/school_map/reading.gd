# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Public rows, private foot position. Do not enter or move the helm chart,
## generate discoveries, move a tracked stop, or keep Home alive from a menu.
const W = preload("words.gd")
const Lab = preload("../shore_lab/instruments.gd")
const Board = preload("board.gd")
const Plan = preload("../nearshore/plan.gd")
const Site = Plan.Site
const Channel = Site.Channel
const Course = preload("../academy_day/course.gd")
const Log = preload("../frontier_log.gd")
const Atlas = Log.Atlas
const Card = W.Card
const R = W.R
const Places = Board.Places
const JOURNEY := ["portal", "quay", "alder", "council", "yard", "deck", "academy", "lab",
	"court", "smith", "ring", "range", "magic", "cafe", "dorm", "archive", "reception", "clinic", "capsules"]
const EVENTS := {"quay":"harbor", "council":"contracts", "atlas":"atlas", "yard":"hull", "forge":"casting",
	"academy":"reach", "lab":"mark", "clinic":"stabilize", "magic":"guide", "archive":"sketch", "portal":"rise"}
const LESSON_PLACE := {"pin":"academy", "clear":"academy", "repin":"academy", "mark":"lamp", "atlas":"atlas"}
var home: WeakRef
var pilot
var actor := ""
var course: Course
var plan: Plan
var feet: Vector3
var lamp := Vector3.INF
var _provided := Vector3.INF
var _ward := 0
var _world_id := 0
var catalog: Atlas
var ports := {}
var points := {}
var stops := []
var lesson := {}
var trees := PackedVector3Array()
var gardens: Array = []
var terrain: Mesh
var alder := Vector3.INF
var moored := false


func read(h, source: Vector3) -> bool:
	if not is_instance_valid(h) or not h.day.ashore() or not h.store.pilot or not is_instance_valid(h.walker):
		return false
	var isle = h.day.grounds()
	if not isle or not isle.trail is Plan or not is_instance_valid(isle.origin):
		return false
	home = weakref(h)
	pilot = h.store.pilot
	actor = pilot.actor
	_world_id = h.flight.avionics.world.get_instance_id()
	_ward = isle.get_instance_id()
	plan = isle.trail
	_provided = source
	if not current():
		return false
	feet = isle.origin.to_local(h.walker.global_position)
	if not feet.is_finite():
		return false
	var models: Array = h.flight.chart_islands.get(Channel.HOME, [])
	if not models.is_empty():
		terrain = models[0]
	moored = h.day.parked()
	if h.lines.size() > Board.Line.ALDER:
		var boat = h.lines[Board.Line.ALDER]
		if is_instance_valid(boat) and boat.visible and boat.line_id == Board.Line.ALDER:
			alder = isle.origin.to_local(boat.global_position)
	var climate = h.flight.climates.get(Channel.HOME)
	if climate and climate.habitat_ready:
		trees = PackedVector3Array(climate.trunks)
		# The terrain keeps *accepted* land reservations in this order. Garden
		# plots rejected by the street survey have no entry in the suffix.
		var lots: Array = climate.habitat_layout.get("waterfront", [])
		gardens = lots.slice(mini(lots.size(), plan.gardens().size()))
	return refresh()


func current() -> bool:
	var h = home.get_ref()
	if not h or not is_instance_valid(h.walker) or h.store.pilot != pilot or not pilot.active() or pilot.actor != actor or actor.is_empty() \
			or h.day.pilot != pilot or not h.day.ashore() or pilot.world != h.flight.avionics.world \
			or pilot.world.get_instance_id() != _world_id or h.profile != pilot.profile:
		return false
	var isle = h.day.grounds()
	return isle != null and isle.get_instance_id() == _ward and isle.trail == plan \
		and is_instance_valid(isle.origin) and plan.key == Site.KEY \
		and pilot.course.summary().get("owner") == actor and R.BERTH_CONTACT[Channel.BERTH] == Channel.HOME


func _source() -> Vector3:
	if not pilot.course.completed("source"):
		return Vector3.INF
	var isle = home.get_ref().day.grounds()
	var live: Vector3 = isle.bench.get("points", {}).get("lamp", Vector3.INF)
	var point := _provided if _provided.is_finite() else live
	var feed := Site.frame("lab") * Lab.CORNER * Lab.Bench.LAMP
	if not point.is_finite() or point.distance_to(feed) > 0.12 \
			or (live.is_finite() and point.distance_to(live) > 0.12):
		return Vector3.INF
	# 'lamp' is also the name of an unrelated street corner in Plan. Never
	# turn that bend, the loose glass or the ceiling fixture into a pin.
	return live if live.is_finite() else point


func refresh() -> bool:
	if not current():
		return false
	course = pilot.course
	lesson = course.current()
	lamp = _source()
	if not stops.is_empty() and lamp == points.get("lamp", Vector3.INF):
		return points.has("academy")
	points = {}
	stops = []
	var departure := Board.next_call(pilot.world)
	var order := JOURNEY.duplicate()
	for key: String in plan.stops:
		if key not in order:
			order.append(key)
	if lamp.is_finite():
		order.insert(order.find("lab") + 1, "lamp")
	for id: String in order:
		var base := "lab" if id == "lamp" else id
		if not plan.stops.has(base):
			continue
		var index: int = plan.stops[base]
		var anchor: Vector3 = plan.nodes[index].p
		var point := lamp if id == "lamp" else Site.stop(id)
		var path := plan.route(feet, index)
		if not path.is_empty() and id == "lamp":
			path.append(lamp)
		var metres := plan.walk_distance(feet, path)
		var subtitle := W.distance(metres) if not path.is_empty() else W.t("Off the path")
		if not path.is_empty() and point.is_finite() and anchor.is_equal_approx(Site.stop(base)):
			points[id] = point
		stops.append({"key":id, "kind":"stop", "stop":index, "title":W.place(id), "symbol":W.SYMBOLS.get(id, "pin"),
			"measure":subtitle, "summary":W.t(W.USES.get(id, "")),
			"status":departure if id == "alder" and not departure.is_empty() else W.landmark(id),
			"distance":metres, "path":path, "point":point})
	return points.has("academy")


func field_marker() -> String:
	var id = home.get_ref().day.get("chosen")
	return id if id is String else ""


func route_valid(row: Dictionary) -> bool:
	if not current() or not points.has(row.key) or row.point != points[row.key]:
		return false
	var target: String = "lab" if row.key == "lamp" else row.key
	if row.key == "lamp" and row.point != _source():
		return false
	var stop: int = plan.stops.get(target, -1)
	if stop != row.stop or stop < 0 or plan.nodes[stop].kind != target:
		return false
	var path := plan.route(feet, stop)
	return not path.is_empty() and path[-1].is_equal_approx(Site.stop(target))


func suggested() -> String:
	var id: String = LESSON_PLACE.get(lesson.get("id", ""), lesson.get("place", ""))
	if id == "lamp" and not points.has(id):
		return "lab"
	if id == "atlas":
		return "council"
	return id if points.has(id) else "academy"


func action(id: String, marked: String) -> String:
	if id == marked:
		return "clear"
	if id == "academy" and pilot.course.completed("pin") and pilot.course.completed("clear"):
		return "repin"
	return "pin"


func _network() -> void:
	ports.clear()
	var h = home.get_ref()
	var a = h.flight.avionics
	# The first excursion predates the first cockpit visit. Use the game's
	# shared public catalogue until the helm has its own rendered field.
	catalog = h.instruments.chart.scene.catalog
	if catalog == null:
		catalog = Log.catalogue()
	var sectors := [Channel.SECTOR]
	for region: int in R.NAMES.size():
		if region != Channel.SECTOR and not R.passage(Channel.SECTOR, region).is_empty():
			sectors.append(region)
	for sector: int in sectors:
		var chart := Atlas.chart_id(sector)
		if chart < 0 or catalog.ports.get(chart, -1) != sector or catalog.title(chart) != R.NAMES[sector]:
			continue
		for contact: int in a.chart_contacts(sector):
			if contact not in R.PORT_CONTACT or not a.world.ports.has(str(contact)):
				continue
			var entry: Dictionary = a.CATALOG[contact]
			var berth: int = entry.get("site", -1)
			if berth < 0 or berth >= R.BERTH_CONTACT.size() or R.BERTH_CONTACT[berth] != contact \
					or entry.kind not in ["island","station"] or entry.sector != sector:
				continue
			ports[contact] = {"contact":contact, "berth":berth, "sector":sector, "chart":chart,
				"name":entry.name, "region":catalog.title(chart), "type":entry.kind,
				"path":R.passage(Channel.SECTOR, sector)}
	if not ports.has(Channel.HOME):
		ports.clear()


func _port(packet: Dictionary) -> Dictionary:
	var port: int = packet.contact
	var w = pilot.world
	var trade: Array = w.PORTS[port]
	var product := W.product(w.product_name(port, trade[0]))
	var wanted := W.product(str(w.GOODS[trade[1]]).capitalize())
	if w.districts.has(port):
		wanted = W.product(w.districts[port].imports)
	var title := W.name_of(packet.name)
	var label := W.name_of(packet.region)
	var kind := Card.t("Station" if packet.type == "station" else "Island")
	var access := Card.t("Docking available" if packet.type == "station" else "Landing available")
	var legs := PackedStringArray([W.name_of(R.NAMES[Channel.SECTOR])])
	for id: int in packet.path:
		legs.append(W.name_of(R.NAMES[id]))
	var line := "  →  ".join(legs)
	return {"key":str(port), "kind":"port", "title":title, "symbol":Places.Symbols.contact(packet.type),
		"measure":label, "status":kind + " · " + access, "summary":W.t("Ships %s. Needs %s.") % [product, wanted],
		"route":line, "packet":packet}


func port_body(row: Dictionary) -> Array[Dictionary]:
	var h = home.get_ref()
	var data: Dictionary = row.packet
	var tint := Card.dye(catalog.colour(data.chart))
	var context := {"scene":{"catalog":catalog}, "helm":{"a":h.flight.avionics, "f":h.flight},
		"INK":Card.Paper.INK, "GOLD":Card.Paper.GOLD}
	var entry := {"level":3, "id":data.chart, "contact":data.contact, "title":data.name,
		"zone":catalog.zones[data.chart]}
	# The real directory supplies approach costs, civilian services and calls.
	# No enter(), select(), plot(), search or changes to the pilot's directory.
	var body: Array[Dictionary] = Places.new().details(context, entry, tint)
	var district: Dictionary = pilot.world.districts.get(data.contact, {})
	for item: Dictionary in body:
		item.text = item.text.replace(data.region, W.name_of(data.region))
		if not district.is_empty():
			item.text = item.text.replace(district.title, W.product(district.title))
		if data.contact == Channel.GATE:
			item.text = item.text.replace("Rigging", W.t("Rigging"))
		if item.text.contains("  →  "):
			var destination: String = item.text.get_slice("  →  ", 1)
			item.text = item.text.trim_suffix(destination) + W.name_of(destination)
	body.push_front(Card.entry(row.route, Card.Paper.HEAD, 20, "course"))
	var plan_id: String = pilot.world.passage.get("plan", pilot.world.corridor)
	var quote: Dictionary = Board.Journey.quote(Channel.HOME, data.contact, pilot.world.now, plan_id)
	if not quote.is_empty():
		body.append(Card.entry(Board.Journey.t("Return ticket · %d cr   /   Transfers %d") % [
			quote.fare, quote.legs.size() - 1], Card.Paper.HEAD, 19, "ticket"))
	return body


func _tour() -> Array:
	var report: Dictionary = pilot.world.keel.display(actor)
	var tour := []
	var order := ["portal", "quay", "council", "atlas", "yard", "forge", "utility", "academy", "magic", "archive", "clinic", "lab"]
	for key: String in order:
		var place := "council" if key == "atlas" else key
		var event: String = EVENTS.get(key, "")
		if key == "academy":
			for practice: String in ["pin", "clear", "repin", "reach"]:
				if not course.completed(practice):
					event = practice
					break
		var step: Dictionary = course.lesson(event)
		var status := W.landmark(place)
		var body := W.t(W.USES[place])
		var tab := "island"
		var focus := place
		var reading := ""
		match key:
			"portal":
				body = W.t("The first arrivals laid boards around the portal. Today wanderers from many worlds take turns on duty.")
			"quay":
				tab = "work"
				focus = "alder"
				body = W.t("The scales mark the guest harbour. Neighbours bring supplies here. Follow Alder home even without a ship.")
			"council":
				tab = "work"
				focus = "offer"
				body = W.t("Read one offer at the council. Check where to start and what to bring. The job stays on the board.")
			"atlas":
				tab = "atlas"
				focus = str(Board.interchange())
				body = W.t("Follow the lane from Nearshore to Lantern Reach. Alder calls at the biostation on the other side.")
			"yard":
				body = W.t("Suppliers share export income with the community. The fund pays for training and the first hull. You owe nothing.")
				if not report.is_empty():
					status = W.t("Community fund · %s") % W.credits(report.fund.cash)
					status += "\n" + W.t("Income %s · Spent %s") % [W.credits(report.fund.income), W.credits(report.fund.spent)]
			"forge":
				var batch: Dictionary = report.get("production", {})
				var spare: Dictionary = report.get("reserve_act", {})
				if not report.is_empty():
					status = W.t("Shifts completed · %d") % int(report.batches)
					if not batch.is_empty():
						reading = W.t("Casting components" if batch.cast else "Production in progress")
					elif not spare.is_empty():
						reading = W.t("Hull in reserve · %s") % spare.serial
					else:
						reading = W.t("Between shifts")
				body = W.t("The old collar was a single casting. New pins let the crew replace either half."
					if course.completed("casting") else "Compare the old gravity collar by the crane with the model on the gallery.")
			"utility":
				var shore = home.get_ref().day.grounds()
				if shore and shore.get("grid") and not shore.grid.state.is_empty():
					var bus: Dictionary = shore.grid.state
					status = W.t("Grid %d kW · Bank %d%%") % [roundi(bus.load_kw),roundi(bus.storage*100.)]
					reading = W.t("Solar %d · Wind %d kW") % [roundi(bus.pv_kw),roundi(bus.wind_kw)]
					if bus.reserve:
						body = W.t("The reserve unit is running. Water treatment and city lifts keep working.")
					elif bus.draw_kw > 0.:
						body = W.t("Discharging the bank to supply the night shift.")
					else:
						body = W.t("Sun and wind feed the city. Surplus power heats the water tanks.")
			"academy":
				body = W.t("Mark the sail, clear your route and mark it again. Follow the path through the entrance.")
			"magic":
				body = W.t("The open basin is a quiet stop. Magic is optional and can wait until long after graduation.")
			"lab":
				if points.has("lamp"):
					focus = "lamp"
					body = W.t(W.USES.lamp)
		var hint: String = reading if not reading.is_empty() else step.get("hint", W.landmark(place))
		if key == "yard" and not report.get("booked", false):
			hint = W.t("Get your pass at reception first.")
		if key == "magic" and not course.graduated:
			hint = W.landmark(place)
		tour.append({"key":key, "kind":"tour", "title":W.t("Atlas") if key == "atlas" else W.place(place),
			"symbol":"chart" if key == "atlas" else W.SYMBOLS[place], "summary":body, "measure":hint,
			"status":status, "done":step.get("completed", false), "page":tab, "focus":focus})
	return tour


func rows(page: String) -> Array:
	match page:
		"island": return stops
		"tour": return _tour()
	_network()
	if ports.is_empty():
		return []
	if page == "work":
		return Board.rows(home.get_ref(), ports)
	var list := []
	for data: Dictionary in ports.values():
		list.append(_port(data))
	return list


func matches(page: String, row: Dictionary) -> bool:
	if not current() or page not in ["work", "atlas"]:
		return false
	for item: Dictionary in rows(page):
		if item.key == row.key:
			return item.packet == row.packet and item.status == row.status and item.summary == row.summary \
				and item.get("body") == row.get("body")
	return false
