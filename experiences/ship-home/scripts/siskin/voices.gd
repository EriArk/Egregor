# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A conversation holds a reference to one live campaign, never a saved claim.
const Incident = preload("incident.gd")
const L = preload("../game_language.gd")
const FIX := "siskin-fix"
const RECORDER := "siskin-recorder"
const ORDER := "siskin-order"
const Report = preload("../yard_work/report.gd")
const RIDERS := [Incident.PARTY + "/0", Incident.PARTY + "/1"]

var world
var book: Dictionary
var profile: String
var hull: String
var target: int
var sector: int
var berth: int
var seat: int
var captain: bool
var speaker: Node3D
var room: Node3D
var command := ""


static func t(line: String) -> String:
	return L.t(line, "siskin-talk")


static func cabin_lines(identity: String, turn: int) -> Array:
	if identity == RIDERS[0]:
		if turn % 2 == 0:
			return [t("You should’ve seen Veika when I pulled out the ticket punch. We’re locked in a pod and here I am asking, “Single or return?”"), t("“One way. I’m not getting back in here.” First time she’s ever let me pick her seat.")]
		return [t("Give me a nod when Lantern comes into view, will you? I promised my passenger the full service."), t("I do a lovely “Mind the gap”. She’s going to throw something at me.")]
	if turn % 2 == 0:
		return [t("I had two screws out of the latch before I worked out where that clicking was coming from."), t("Enno had his ticket punch out. I made him put the screws back. He knows which end of a screwdriver to hold now.")]
	return [t("Enno gave me the window seat on the left. Lovely view of the weld on the frame. I could tell you who did it."), t("Me. First job I did on Siskin. I’m keeping the ticket.")]


func _init(ship, who: Node3D) -> void:
	world = ship.flight.avionics.world
	book = world.siskin.book
	profile = ship.profile
	hull = ship.store.model
	target = ship.flight.avionics.target
	sector = ship.flight.avionics.sector
	berth = ship.flight.berth
	seat = ship.crew.seat
	captain = ship.crew.captain
	speaker = who


func _personal(ship) -> bool:
	var f = ship.flight
	if ship.profile != profile or profile.is_empty() or ship.store.owner != profile: return false
	if ship.crew.bridge.guest or f.remote_helm or ship.crew.seat != seat or ship.crew.captain != captain: return false
	if ship.store.model != hull or f.hull_type != hull or not ship.crew.bridge.personal_ship(): return false
	if f.avionics.world != world or not is_same(world.siskin.book, book): return false
	return is_instance_valid(speaker) and not speaker.is_queued_for_deletion() and speaker.is_visible_in_tree()


func aboard(ship, identity: String, alive: Callable) -> bool:
	if not alive.is_valid() or not alive.call() or not _personal(ship): return false
	if ship.outside or not world.siskin.taking_home() or not world.guest_parties.has(Incident.PARTY): return false
	var cabin = ship.passengers
	return cabin.world == world and cabin.guests.get(identity, {}).get("node") == speaker \
			and cabin.nearby(ship.walker.position) == identity and ship._station() == "passenger"


func _at_desk(ship) -> bool:
	var f = ship.flight
	if not _personal(ship) or not ship.outside or ship.frontier.active or ship.harbour.active: return false
	if f.mode != f.Mode.BERTH or f.berth != berth or f.avionics.sector != sector or f.avionics.target != target: return false
	if room != null:
		return is_instance_valid(room) and not room.is_queued_for_deletion() and room.get("port") == Incident.YARD \
				and f.station_rooms.get(Incident.YARD) == room and room.get("resident") == speaker and speaker.get_parent() == room \
				and ship.visit_berth() == Incident.YARD and ship._station() == "port_crew"
	return ship.passage_site() == f.Regions.BAZAAR_CONTACT and is_instance_valid(f.harbor) \
			and f.harbor.dispatcher == speaker and f.harbor.on_dispatch_duty() and ship._station() == "harbor_control"


func _available() -> String:
	if world.siskin.stranded() and not world.siskin.known(): return FIX
	if room != null and book.has("docked") and not book.has("recorder"): return RECORDER
	if room != null and book.has("landed") and book.has("recorder"): return ORDER
	return ""


func offer(ship, options: Dictionary, station: Node3D = null) -> void:
	room = station
	command = _available()
	if command.is_empty() or not _at_desk(ship): return
	options.siskin_voice = self
	var question := t("Where’s Siskin?") if command == FIX else t("Play Siskin’s recorder")
	if command == ORDER: question = Report.t("How’s Siskin doing?")
	options.choices.append({"id": command, "title": question})


func pending() -> bool:
	return not command.is_empty() and command == _available()


func answer(ship, who: Node3D) -> Array:
	if who != speaker or not _at_desk(ship) or not pending(): return []
	if command == ORDER:
		command = ""
		return Report.chat(world)
	if not ship.store.writable: return [t("Can’t save right now. Ask me again later.")]
	var prev: Dictionary = world.snapshot()
	var changed: bool = world.siskin.fix(world) if command == FIX else world.siskin.read_ashore(world)
	if not changed: return []
	if not ship.store.save(ship.rows):
		world.restore(prev)
		ship.store.region_state = prev
		# Only our own rollback may rebind this question to a restored book.
		book = world.siskin.book
		return [t("Can’t save right now. Ask me again later.")]
	if command == RECORDER:
		return [t("The tug brought in the recorder. Here, put these on. I’ve turned up the mic in the pod."),
				t("Hear the click? That’s Enno punching a ticket for Veika. Keep listening. Who says “left side, by the window”?"),
				t("Veika showed me the ticket on the quay. I know Enno’s handwriting. All he’d written was ‘Lantern’.")]
	if room != null:
		return [t("Enno always calls early to find out what we’re serving for lunch. First time I’ve ever had to call him."),
				t("I’ve sent you Siskin’s coordinates. Please bring them both back here to Lantern.")]
	return [t("There she is. Siskin’s been sitting just short of Lantern, and I haven’t seen her move an inch."),
			t("You’ve got the coordinates. Easy on the approach, Captain. There’s a nasty tear in her hull.")]
