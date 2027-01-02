# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pilot-side notes, never a wallet or proof of payment. The server alone
## supplies the list of completed trips. An older trip with no matching
## cockpit readings keeps its fee and has no invented zero-cost estimate.
const T = preload("tariff.gd")
const Pump = T.Bill
const Limit = T.Fund
const MAX_ROWS := 12
var _running := {}
var _recent: Array = []
var _live := false

static func _valid(row: Variant, finished: bool) -> bool:
	if not row is Dictionary or row.size() != 13 or not row.get("serial") is String \
			or row.serial.is_empty() or row.serial.length()>96 or not row.get("id") is String \
			or not row.id.begins_with("contract-") or row.id.length()>88:return false
	for key: String in ["source","dest"]:
		if not Limit.whole(row.get(key),0,T.R.CONTACTS.size()-1) or int(row[key]) not in T.R.BERTH_CONTACT:return false
	if row.source==row.dest or not Limit.whole(row.get("attempt"),0,T.MAX_METER) \
			or not Limit.whole(row.get("loaded"),-1,T.MAX_METER) or not Limit.whole(row.get("revision"),-1,T.MAX_METER):return false
	if finished and (row.loaded<0 or row.revision<=row.loaded or row.get("meter")==0):return false
	if not finished and row.revision!=-1:return false
	return Limit.whole(row.get("fee"),1,T.MAX_METER) and Limit.whole(row.get("units"),1,T.MAX_METER) \
			and Limit.whole(row.get("meter"),0,T.MAX_METER) and Limit.whole(row.get("rate"),1,1000000) \
			and Limit.whole(row.get("costs"),0,T.MAX_METER) and Limit.whole(row.get("back"),0,T.MAX_METER)

static func _read(row: Dictionary) -> Dictionary:
	var copy := row.duplicate()
	for key: String in copy:
		if key not in ["serial","id"]:copy[key]=int(copy[key])
	return copy

func snapshot() -> Dictionary:
	if _running.is_empty() and _recent.is_empty():return {}
	return {"leg":_running.duplicate(),"legs":_recent.duplicate(true)}

func restore(raw: Variant) -> void:
	_live=false
	_running={}
	_recent=[]
	if not raw is Dictionary or not raw.get("legs") is Array or raw.legs.size()>MAX_ROWS:return
	if _valid(raw.get("leg"),false):_running=_read(raw.leg)
	for item in raw.legs:
		if _valid(item,true):_recent.append(_read(item))

func meter(spent: int) -> void:
	if spent<=0 or _running.is_empty():return
	# Fuel used while this cockpit cannot verify the carrier would make a
	# partial measurement look like a full trip. Keep the fee on its own.
	if not _live or _running.meter>T.MAX_METER-spent:
		_live=false
		_running={}
		return
	_running.meter+=spent

static func proposal(lot: Dictionary, q: Dictionary, serial: String) -> Dictionary:
	if q.is_empty() or serial.is_empty() or not q.funded:return {}
	var row := {"serial":serial,"id":lot.id,"source":lot.source,"dest":lot.dest,"fee":lot.fee,
		"units":lot.units,"attempt":lot.attempt,"loaded":-1,"revision":-1,"rate":Pump.FUEL_PRICE,
		"meter":0,"costs":q.costs,"back":Pump.reading(q.back)}
	return row if _valid(row,false) else {}

static func _matches(r: Dictionary, lot: Dictionary, serial: String) -> bool:
	if r.is_empty() or r.serial!=serial:return false
	for key: String in ["id","source","dest","fee","units"]:
		if lot.get(key)!=r[key]:return false
	return true

func pause() -> void:
	_live=false

# A local order starts the meter only after the same attempt is reserved.
# A loaded revision belongs to the source berth and cannot be moved to
# another delivery by replaying a response or taking a newer reservation.
func observe(serial: String, active: Dictionary, berth: Dictionary, pending: Dictionary, paid: Array) -> void:
	_live=false
	# A later manifest can contain both the paid lot and another order.
	if not _running.is_empty() and _running.serial==serial:
		for lot: Dictionary in paid:
			if _matches(_running,lot,serial) and lot.loaded==_running.loaded:
				_remember(lot.revision)
				break
	if not active.is_empty():
		if _matches(pending,active,serial) and active.attempt==pending.attempt \
				and (not _matches(_running,active,serial) or _running.attempt!=active.attempt):
			_running=pending.duplicate()
		var observed: bool = _matches(_running,active,serial) and _running.attempt==active.attempt
		if observed and active.stage==2 and _running.loaded<0 and berth.get("port")==active.source \
				and berth.get("departed")==null and Limit.whole(berth.get("revision"),0,T.MAX_METER):
			_running.loaded=int(berth.revision)
		_live=observed and active.stage in [1,2] and _running.rate==Pump.FUEL_PRICE
	elif not _running.is_empty() and _running.serial==serial:
		_running={}
	for lot: Dictionary in paid:
		for reading: Dictionary in _recent:
			if _matches(reading,lot,serial) and lot.loaded==reading.loaded and lot.revision==reading.revision:
				lot.statement=_statement(reading)
				break

static func _statement(r: Dictionary) -> Dictionary:
	var cost := ceili(int(r.meter)/float(Pump.METER))
	return {"meter":r.meter,"rate":r.rate,"cost":cost,"net":r.fee-cost,
		"estimate":{"costs":r.costs,"back":r.back}}

func _remember(revision: int) -> void:
	_running.revision=revision
	if _valid(_running,true):
		_recent.push_front(_running)
		if _recent.size()>MAX_ROWS:_recent.pop_back()
	_running={}

func handover(serial: String, lot: Dictionary, berth: Dictionary = {}) -> Dictionary:
	if not _live or not _matches(_running,lot,serial) or _running.loaded<0 or _running.meter<=0 \
			or _running.attempt!=lot.get("attempt") or lot.get("stage")!=2:return {}
	_live=false
	var result := _statement(_running)
	# Freeze the recognized delivery at the current berth even if the
	# next manifest is delayed. A matching server receipt is still required.
	if berth.get("port")==_running.dest and berth.get("departed")==null \
			and Limit.whole(berth.get("revision"),_running.loaded+1,T.MAX_METER):
		_remember(int(berth.revision))
	return result
