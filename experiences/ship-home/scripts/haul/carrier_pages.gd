# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Project the server's last signed deliveries on the existing personal
## logbook. Never submit a client fuel counter as part of a freight command.
const Manifest = preload("../nearshore_net/manifest.gd")
const Meter = preload("carrier_meter.gd")
const Owner = preload("../port_pay/manifest.gd")
var _pilot: WeakRef
var _instrument: WeakRef
var _serial := ""
var _proposal := {}
var _receipts := []

func clear() -> void:
	if _instrument and _instrument.get_ref():_instrument.get_ref().pause()
	_instrument=null
	_pilot=null
	_serial=""
	_proposal={}
	_receipts=[]

func _current(feed) -> bool:
	if not _pilot or not _instrument or not feed.account_enabled() or feed._visiting():return false
	var pilot=feed._pilot()
	return pilot!=null and _pilot.get_ref()==pilot and feed.account_id==feed.host.dispatch_player \
			and Owner.owner(pilot,feed.ship.profile,feed.account_id) and pilot.world!=null \
			and pilot.world==feed.ship.flight.avionics.world and pilot.world.carrier_log==_instrument.get_ref()

func pages(feed) -> Array:
	return _receipts if _current(feed) else []

func handover(feed, lot: Dictionary) -> Dictionary:
	if not _current(feed):return {}
	return _instrument.get_ref().handover(_serial,lot,feed.berth)

func prepare(feed, order: Dictionary) -> void:
	_proposal={}
	if not _current(feed):return
	var guide=feed.ship.computer.freight
	for raw in feed.offers:
		if not raw is Dictionary or raw.get("id")!=order.lot:continue
		var lot: Dictionary=guide.network(raw)
		if lot.get("attempt")==order.attempt and lot.fee==order.fee and lot.stage==0:
			_proposal=Meter.proposal(lot,guide.estimate(lot),_serial)
			return

func observe(feed, pilot, data: Dictionary) -> void:
	if not data.has("nearshore") or Manifest.parse(data,feed.account_id).is_empty() \
			or not "world" in pilot or pilot.world==null or not "carrier_log" in pilot.world \
			or pilot.world!=feed.ship.flight.avionics.world:
		clear()
		return
	if not _current(feed):
		clear()
		_pilot=weakref(pilot)
		_instrument=weakref(pilot.world.carrier_log)
		_serial=data.nearshore.serial
	if not _current(feed) or _serial!=data.nearshore.serial:
		clear()
		return
	var hold: Dictionary=feed.ship.computer.freight.network(feed.active)
	if data.get("active")!=null and (hold.is_empty() or hold.stage not in [1,2]):
		clear()
		return
	_receipts=[]
	for paper: Dictionary in data.nearshore.deliveries:
		var src: int=feed.ship.computer.shared_dispatch.site_for(paper.source)
		var dst: int=feed.ship.computer.shared_dispatch.site_for(paper.dest)
		if src<0 or dst<0 or src==dst:continue
		_receipts.append({"id":paper.id,"source":src,"dest":dst,"fee":int(paper.fee),"paid":int(paper.fee),
			"family":"freight","outcome":"Delivered","shared":true,"units":int(paper.units),"cargo":str(paper.good).capitalize(),
			"loaded":int(paper.loaded),"revision":int(paper.revision)})
	pilot.world.carrier_log.observe(_serial,hold,feed.berth,_proposal,_receipts)
	_proposal={}
