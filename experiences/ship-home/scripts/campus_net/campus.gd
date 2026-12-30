# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional guidance and badge cells in SharedShore. Neither one can affect
## claims, lessons, progression or credentials. Both require explicit sharing.
const PassShow = preload("pass_show.gd")
var _display := PassShow.new()
const Court = preload("court.gd")
const Appearance = preload("../crew_appearance/projection.gd")
const Bloom = preload("../crown_bloom.gd")
const Trail = preload("../island_trail.gd")
const Words = preload("../school_map/words.gd")
const Channel = Court.Site.Channel
const VERSION := 1
# Stable wire order. Exclude the personal lab pin and the chart's internal bends.
const STOPS := ["", "portal", "reception", "clinic", "dorm", "cafe", "archive", "academy",
	"court", "lab", "smith", "ring", "range", "yard", "quay", "council", "deck", "alder",
	"capsules", "magic",
	"forge", "utility", "residence", "college", "campus", "green", "depot", "embankment"]
var _court := Court.new()
var _room := {}
var _frames := {}
var _offer := ""
var _peer := ""
var _goal := ""
var _guide: Trail
var _stamp := -1
var _expires := 0


static func _valid(cell: Variant) -> bool:
	return Bloom.integers(cell,3) and cell[0] == VERSION \
			and cell[1] >= 0 and cell[1] < Court.PLACES.size() \
			and cell[2] >= 0 and cell[2] < STOPS.size()


# Copy only after SharedShore has authenticated the sender, site and sequence.
# Missing/unknown extensions must not discard the player's ordinary shore input.
static func relay(berth: int, source: Dictionary, target: Dictionary, passenger := false, roster := "") -> void:
	if berth == Channel.BERTH and _valid(source.get("c")):
		var c: Array = source.c
		target.c = [VERSION,Court.WALK,0] if passenger else [VERSION,int(c[1]),int(c[2])]
		if not passenger and source.has("badge") and not PassShow.decode(source.badge, roster).is_empty():
			target.badge = source.badge.duplicate()


func reset() -> void:
	_display.forget()
	_room.clear()
	_frames.clear()
	_court.clear()
	_offer = ""
	resume()
	_stamp = -1
	_expires = 0


static func _scope(shore) -> Dictionary:
	if shore.site != Channel.BERTH or not shore.net:
		return {}
	var net = shore.net
	var h = shore.h
	if not net.admitted or not net.linked or net.legacy or net.releasing or net.instance == "" \
			or net.generation == "" or net.generation != shore.epoch or net.visit == "" or net.visit != shore.me \
			or net.instance != shore.instance or net.host != shore.host \
			or not net.members.has(shore.me) or not net.members.has(net.host) or net.members.size() < 2 \
			or not h.day.ashore() or h.closing or h.flight.remote_helm or h.riding or h.fold_space:
		return {}
	var pilot = h.day.pilot
	var isle = h.day.grounds()
	if not pilot or not isle or h.store.pilot != pilot or pilot.profile != h.profile or pilot.actor != net.account:
		return {}
	if shore.crew:
		var field = h.crew.bridge.field
		if net != h.crew.net or h.crew.group == "" or net.world != "crew." + h.crew.group \
				or h.crew.captain != net.is_host() or h.crew.bridge.guest == h.crew.captain \
				or not field.active() or field.trip != shore.trip or field.site != Channel.BERTH:
			return {}
	elif net != h.region_session.link or h.crew.bridge.guest or h.region_session.mode not in ["Public","Friends"] \
			or net.world != "egregore." + str(Channel.SECTOR) or net.visibility != h.region_session.mode.to_lower():
		return {}
	if h.crew.bridge.guest:
		if h.day.Pilot.identity(h.avatar_client,h.profile) != pilot.actor:
			return {}
	elif not h.day.ready():
		return {}
	return {"channel":net.get_instance_id(), "instance":net.instance, "epoch":net.generation,
		"visit":net.visit, "trip":shore.trip, "host":net.host, "guest":h.crew.bridge.guest,
		"world":net.world, "visibility":net.visibility, "waiting":Appearance.before_arrival(h),
		"pilot":pilot.get_instance_id(), "isle":isle.get_instance_id()}


# The ordinary local gesture never creates an audience. Only a separate
# confirmation naming the current party may enable these few shore frames.
func audience(shore) -> Dictionary:
	var now := Time.get_ticks_msec()
	if _room.is_empty() or _room.waiting or _scope(shore) != _room or now > _expires or shore.h.crew.bridge.guest \
			or shore.net.members.size() != _frames.size() + 1 or _frames.is_empty():
		return {}
	for id: String in _frames:
		if not _present(shore, id, now) or now > _frames[id].expires:
			return {}
	return {"scope":_room.duplicate(), "roster":PassShow.group(shore.net), "others":_frames.size()}


func present(shore, hand: BoneAttachment3D, recipients: Dictionary, data: Dictionary) -> bool:
	return _display.begin(hand, recipients, audience(shore), data)


func capture(shore, packet: Dictionary) -> void:
	var scope := _scope(shore)
	if scope.is_empty() or scope.waiting:
		return
	var h = shore.h
	var act := Court.WALK
	if not h.crew.bridge.guest:
		act = Court.activity(h,h.day.grounds().origin.to_local(h.walker.global_position))
	var sharing: bool = scope == _room and not h.crew.bridge.guest and Time.get_ticks_msec() <= _expires
	packet.c = [VERSION,act,STOPS.find(_offer) if sharing else 0]
	if _display.held():
		_display.capture(audience(shore), h.walker.skeleton, packet)


func step(shore) -> void:
	var scope := _scope(shore)
	if scope != _room:
		reset()
		_room = scope
	if scope.is_empty():
		return
	var h = shore.h
	var isle = h.day.grounds()
	var now := Time.get_ticks_msec()
	var me: Vector3 = isle.origin.to_local(h.walker.global_position)
	if not me.is_finite() or shore.stamp <= 0 or now - shore.last > shore.EXPIRE:
		reset()
		return
	# Reuse the last accepted shore frame between broadcasts. Departure
	# and consent checks also run before a stale button can be acted on.
	if _stamp == shore.stamp:
		var valid := true
		for id: String in _frames:
			if not _present(shore,id,now):
				valid = false
				break
		if valid:
			return
	_stamp = shore.stamp
	_expires = shore.last + shore.EXPIRE
	var next := {}
	for id: String in shore.actors:
		if not _present(shore,id,now):
			continue
		var c: Variant = shore.actors[id].get("c")
		if not _valid(c):
			continue
		# Crew passengers are visitors, even if they send a lesson or a stop.
		if shore.crew and id != shore.net.host:
			c = [VERSION,Court.WALK,0]
		# Boarding samples the walker in Home coordinates. Region poses are
		# already converted to world coordinates by SharedShore.point().
		var point: Vector3 = shore.point(id)
		var p: Vector3 = isle.origin.to_local(h.to_global(point) if shore.crew else point)
		if not p.is_finite() or absf(p.y) >= 300. or Vector2(p.x,p.z).length_squared() > Channel.RADIUS * Channel.RADIUS:
			continue
		next[id] = {"act":int(c[1]), "offer":STOPS[int(c[2])], "feet":p, "sit":0,
			"tilt":Basis.IDENTITY, "expires":int(shore.net.last_seen[id]) + shore.EXPIRE}
		if shore.actors[id].has("badge") and (not shore.crew or id == shore.net.host):
			var face := PassShow.decode(shore.actors[id].badge, PassShow.group(shore.net))
			if not face.is_empty():
				next[id].badge = face
				next[id].roster = shore.actors[id].badge[5]
	_frames = next
	var local_mat: bool = h.day.opening.busy() and h.day.opening.mode != h.day.opening.EXAM
	_court.project(isle,me,local_mat,_frames)
	if _frames.is_empty():
		_offer = ""
	if not _peer.is_empty():
		if not _frames.has(_peer) or _frames[_peer].offer != _goal or _guide.frame != isle.origin:
			resume()
		else:
			_guide.update_guide(me)
			if _guide.destination < 0 or not _guide.next_step.is_finite():
				resume()


static func _present(shore, id: String, now: int) -> bool:
	return id != shore.me and shore.net.members.has(id) and shore.at_site(id,Channel.BERTH) \
			and shore.net.last_seen.has(id) and now - int(shore.net.last_seen[id]) <= shore.EXPIRE


# Both visitor renderers read the same projection, never a different room
# whose roster happens to have the same display names.
func view(net, id: String, trip := 0) -> Dictionary:
	if not net or _room.is_empty() or not _frames.has(id) or net.get_instance_id() != _room.channel \
			or not net.admitted or not net.linked or net.releasing or net.legacy or net.generation != _room.epoch \
			or net.instance != _room.instance or net.visit != _room.visit or net.world != _room.world \
			or net.visibility != _room.visibility or not net.members.has(net.visit) \
			or trip != _room.trip or net.host != _room.host or not net.members.has(id):
		return {}
	var now := Time.get_ticks_msec()
	if now > _expires or now > _frames[id].expires:
		return {}
	if _frames[id].has("badge") and (_frames[id].roster != PassShow.group(net) or _frames.size()+1 != net.members.size()):
		var filtered: Dictionary = _frames[id].duplicate()
		filtered.erase("badge")
		return filtered
	return _frames[id]


func resume() -> void:
	_peer = ""
	_goal = ""
	_guide = null


# Only the visor borrows this cursor. The actual walking map, mission
# marker, manual choice and ongoing lesson continue to advance independently.
func guide(trail):
	if _guide and trail is Trail and is_instance_valid(_guide.frame) and Time.get_ticks_msec() <= _expires \
			and trail.frame == _guide.frame and _guide.destination >= 0:
		return _guide
	return trail


func options(shore, section: String) -> Array:
	if _room.is_empty() or _room.waiting or _frames.is_empty() or Time.get_ticks_msec() > _expires \
			or section != ("crew" if shore.crew else "world") \
			or _scope(shore) != _room:
		return []
	var h = shore.h
	var rows := []
	if not _offer.is_empty():
		rows.append(["withdraw","",_offer])
	elif not h.crew.bridge.guest and not h.day.opening.busy() and h.day.chosen != "" and h.day.chosen in STOPS:
		rows.append(["share","",h.day.chosen])
	if not _peer.is_empty():
		rows.append(["stop",_peer,_goal])
	elif not h.day.opening.busy():
		var me: Vector3 = h.day.grounds().origin.to_local(h.walker.global_position)
		var now := Time.get_ticks_msec()
		for id: String in _frames:
			if not _present(shore,id,now):
				continue
			var goal: String = _frames[id].offer
			if goal != "" and me.distance_to(Court.Site.stop(goal)) >= 2.35:
				rows.append(["follow",id,goal])
	for row: Array in rows:
		row.append(_room.duplicate())
	return rows


func choose(shore, section: String, row: Array) -> bool:
	step(shore)
	if row not in options(shore,section):
		return false
	match row[0]:
		"share": _offer = row[2]
		"withdraw": _offer = ""
		"stop": resume()
		"follow":
			var h = shore.h
			var trail = h.day.grounds().trail
			var goal: String = row[2]
			if not trail.stops.has(goal) or not shore.at_site(row[1],Channel.BERTH):
				return false
			var cursor := Trail.new()
			cursor.frame = trail.frame
			cursor.nodes = trail.nodes
			cursor.guide = trail.guide
			cursor.track(trail.stops[goal],trail.frame.to_local(h.walker.global_position))
			if cursor.destination < 0 or not cursor.next_step.is_finite():
				return false
			_guide = cursor
			_peer = row[1]
			_goal = goal
	return true


# Use the existing focusable, scrollable Field link list and translations.
func buttons(panel, section: String, rows: Array) -> void:
	var shore = panel.ship.region_session.shore
	for row: Array in rows:
		var verb: String = {"share":"Share stop","follow":"Plot route","withdraw":"Withdraw"}.get(row[0],"Cancel")
		var name_tag: String = " · " + str(shore.net.members.get(row[1],"")).replace("\n"," ").left(16) if row[1] != "" else ""
		if row[0] == "share":
			name_tag = " · " + panel.desk.t("Crew" if shore.crew else shore.h.region_session.mode)
		var text: String = panel.desk.t(verb) + " · " + Words.tag(row[2]) + name_tag
		var button: Button = panel.action(text,"chart",_press.bind(panel,section,row))
		button.set_meta("field_action","campus/" + row[0] + "/" + row[1] + "/" + row[2])


func _press(panel, section: String, row: Array) -> void:
	if panel.visible and panel.KINDS[panel.section] == section:
		choose(panel.ship.region_session.shore,section,row)
		panel.redraw()
