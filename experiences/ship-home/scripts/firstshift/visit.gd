# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The street desk serves as the front door. Sharing a registered address
## with the district gives the hall its own layout without adding another
## marker in the landing lane or another platform on the waterfront.
const Ticket = preload("ticket.gd")
const Trial = Ticket.Trial
const Desk = preload("desk.gd")
const DOOR := "shift_door"
const KEYS := ["shift_bread","shift_chart","shift_plants"]
var room
var commons
var _issued := [{},{},{}]
var _last_clock := -1
var _last_day := -1.
var _street := {}
var _tail
var _fade := 0.
var goods := false
var accounts := false
var picked := -1
var delegated := false
var promise := {}


static func t(line: String) -> String:
	return Ticket.t(line)


static func slot(key: String) -> int:
	return KEYS.find(key)


static func label(key: String) -> String:
	if key==DOOR:
		return t("The way out")
	var index := slot(key)
	return t(Ticket.SHOPS[index] if index>=0 else "Trades hall")


# Materialise only completed deliveries and keep the scene a pure reader.
# Most landings have no orders. Avoid loading kits or forecasting on a
# walk past the district. Fresh offers are needed only after a visit.
func _clear_public() -> void:
	if is_instance_valid(commons):
		commons.drop()
		commons.queue_free()
	commons = null
	_issued = [{},{},{}]
	_last_clock = -1
	_last_day = -1.


func attach(v) -> void:
	_clear_public()
	if not v.shore.town or v.entry.kind!="island":
		return
	var book = v.ship.store.frontier
	var clock: int = v.ship.flight.avionics.world.now
	var shown := false
	for slot in 3:
		var delivery: Array = book.shifts.records.get(v.id*3+slot,[])
		if not delivery.is_empty() and delivery[2]>=0:
			_issued[slot] = book.shifts.offer(book,v.id,slot,clock)
			shown = shown or not _issued[slot].is_empty()
	if not shown:
		return
	var town = v.shore.town
	commons = load("res://scripts/firstshift/commons.gd").new()
	town.add_child(commons)
	commons.build(town.plan,town._ink,v.Shore.SKY_LAYER,v.entry.habitat.cycle)
	daylight(v)


func daylight(v) -> void:
	if not is_instance_valid(commons) or not v.shore.town:
		return
	var clock: int = v.ship.flight.avionics.world.now
	var day: float = v.shore.town._day
	if _last_clock==clock and _last_day==day:
		return
	var map: Dictionary = _issued[Trial.Needs.CHART]
	if _last_clock!=clock and not map.is_empty():
		map.statement.current = Trial.minutes(v.entry,clock)<map.quote.effect.valid_until
	_last_day = day
	_last_clock = clock
	commons.tick(clock,day,_issued)


func release(v) -> void:
	_clear_public()
	drop(v,false,false)


func inside() -> bool:
	return is_instance_valid(room) and not room.is_queued_for_deletion()


func ready(v) -> bool:
	if not v.active or inside() or not v.shore.town or v.entry.kind!="island":
		return false
	if v.shop or v.room or v.under.room or v.supper.inside() or v.hydro.inside() or v.waterfront.busy() or v.waterfront.on_deck():
		return false
	return v.ship.store.frontier.serviced(v.ship.flight.expedition.plan,v.id%6)


func routes(v, rows: Array, here: bool) -> void:
	if not ready(v):
		return
	var item := ["shift_entry" if here else "shift_map",t("Enter the trades hall" if here else "Find the trades hall"),v.id]
	# Reserve a ninth row for Back. Preserve every existing action (including
	# the kitchen's More paths submenu) in the same input system.
	if rows.size()>=8:
		var more := []
		for row: Array in rows.slice(6):
			match row[0]:
				"meal_paths": more.append_array(row[3])
				"tide_more": more.append_array([row[3],row[4]])
				_: more.append(row)
		rows.resize(6)
		rows.append(["shift_more",v.tidal.t("More paths"),v.id,more])
	var first: bool = Ticket.tracked(v.id,v.ship.store.tracked_job)>=0
	rows.insert(0 if here and first else mini(2,rows.size()),item)


func entrance(v, row: Array) -> void:
	if not ready(v) or not v.visiting or v.ship.paused or row.size()<3 or row[2]!=v.id:
		return
	if row[0]=="shift_more":
		var more: Array = row[3].duplicate()
		more.append(["close",v.t("Back")])
		v.open_menu(more,v.contact,false)
		return
	if row[0]=="shift_map":
		v.close_menu()
		v.guide="town"
		v.notify(t("Village office · Trades hall"))
		return
	if row[0]!="shift_entry" or v.contact!="town" or v.nearby()!="town":
		return
	if not v.ship.store.frontier.available(v.ship):
		v.close_menu()
		v.notify(v.Log.t("Solo flight required"))
		return
	var source=load("res://scripts/firstshift/gallery.gd")
	if not source or not source.can_instantiate():
		v.notify(v.Log.t("Check the current assignment"))
		return
	var hall=source.new()
	if not hall.prepare(v):
		hall.free()
		v.notify(v.Log.t("Check the current assignment"))
		return
	_clear_tail()
	v.close_menu()
	v.abort_contacts()
	_street = {"point":v.local(),"yaw":v.ship.walker.yaw,"pitch":v.ship.walker.pitch,"guide":v.guide}
	room=hall
	v.shore.add_child(room)
	room.build(v)
	v.guide = next(v)
	v.notify(label(v.guide))


func next(v) -> String:
	var selected := Ticket.tracked(v.id,v.ship.store.tracked_job)
	if selected>=0 and room.offers[selected].phase!=Trial.SERVED:
		return KEYS[selected]
	var best := -1
	var score := -1
	for i in 3:
		var card: Dictionary = room.offers[i]
		if card.phase==Trial.SERVED or card.phase==Trial.RESTING:
			continue
		var priority: int = card.profile.priority[i]+[0,0,200,100,500,0][card.phase]
		if priority>score:
			best = i
			score = priority
	return KEYS[best] if best>=0 else DOOR


func goal(v) -> String:
	return v.guide if v.guide in KEYS or v.guide==DOOR else next(v)


func nearby(v) -> String:
	return room.near(v.local()-room.HEIGHT) if inside() else ""


func location(key: String) -> Vector3:
	return room.HEIGHT+room.place(slot(key)) if inside() else Vector3.ZERO


func use(v,key: String) -> void:
	if not inside() or nearby(v)!=key:
		return
	if key==DOOR:
		var street := _street
		v.close_menu()
		drop(v,true)
		v.Exchange.place(v,street.point,street.yaw)
		v.ship.walker.pitch=street.pitch
		v.guide="ship"
		return
	var i := slot(key)
	if i>=0:
		room.song.touch("inquiry",i)
		Desk.open(v,self,i)


func tick(v,dt: float) -> void:
	var i := slot(v.contact)
	var was: Dictionary = room.offers[i] if i>=0 else {}
	if not room.tick(v,dt):
		v.reset_position()
		v.notify(v.Log.t("Back on the landing pad"))
		return
	if i<0 or v.contact!=KEYS[i] or v.confirm or goods or accounts:
		return
	var now: Dictionary = room.offers[i]
	if now.phase!=was.phase or now.here!=was.here or now.archive_only!=was.archive_only:
		# Never let the press for a previous action confirm a delivery.
		v.panel.reset()
		Desk.open(v,self,i,true)


func options(v) -> void:
	var rows:=[]
	for key: String in KEYS+[DOOR]:
		rows.append(["shift_find",label(key),v.id,key])
	rows.append_array([["recover",v.Descent.t("Back to ship") if v.shore.away else v.t("Back to pad")],
			["leave",v.t("Return to helm")],["close",v.t("Back")]])
	v.open_menu(rows,"",false)
	v.panel.reset()


func shut() -> void:
	promise={}
	picked=-1
	delegated=false
	goods=false
	accounts=false


func _clear_tail() -> void:
	if is_instance_valid(_tail):
		_tail.drop()
		_tail.queue_free()
	_tail=null
	_fade=0.


func fade(dt: float) -> void:
	if _fade>0.:
		_fade-=dt
		if _fade<=0.:
			_clear_tail()


func drop(v,soft := false,refresh := true) -> void:
	_clear_tail()
	shut()
	if not inside():
		return
	_tail = room.drop(v,soft)
	if _tail:
		_fade=.52
	room = null
	v.guide = _street.guide
	_street = {}
	if refresh:
		attach(v)
