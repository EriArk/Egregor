# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Closed shape on disk. At most two orders with two lots each, no more
## than one entry per physical unit. Never restore a second balance.
const Net = preload("routes.gd")
const Check = Net.Check
const Atlas = preload("../atlas_catalog.gd")
const MAX := 2147483647
const BASE := ["serial","shop","path","at"]
const SENT := ["sent","priority","loads"]


static func valid(region: Dictionary, districts: Dictionary) -> bool:
	if not region.has("strategic"):
		return true
	var data: Variant = region.strategic
	if not Check.exact(data,["owner","serial","order","last"]) or not data.owner is String \
			or not Check.valid_owner(data.owner) or not Check.whole(data.serial,1,MAX) \
			or not Check.whole(region.get("now"),0,MAX):
		return false
	if region.has("keel_book"):
		var keel: Variant = region.keel_book
		if not keel is Dictionary or not keel.get("pilot") is Dictionary or keel.pilot.get("id") != data.owner:
			return false
	var now := int(region.now)
	if not _order(data.last,districts,now,int(data.serial),true) \
			or not _order(data.order,districts,now,int(data.serial),false):
		return false
	if not data.order.is_empty():
		if data.order.serial != data.serial:
			return false
		if not data.last.is_empty() and (data.last.serial >= data.order.serial or data.last.closed > data.order.at):
			return false
	return true


static func _order(row: Variant, districts: Dictionary, now: int, serial: int, closed: bool) -> bool:
	if not row is Dictionary:
		return false
	if row.is_empty():
		return true
	var fields := BASE.duplicate()
	if row.has("sent") or closed:
		fields.append_array(SENT)
	if closed:
		fields.append("closed")
	if not Check.exact(row,fields) or not Check.whole(row.serial,1,serial) \
			or not Check.whole(row.at,0,now) or not Check.whole(row.shop,24,Atlas.RIM_END*6-1) \
			or int(row.shop)%6 == 0 or not Net.fits(districts,row.path):
		return false
	if not row.has("sent"):
		return true
	if not Check.whole(row.sent,int(row.at),now) or not Check.whole(row.priority,Net.BOTH,1) \
			or not row.loads is Array or row.loads.size() != 2:
		return false
	if closed and not Check.whole(row.closed,int(row.sent),now):
		return false
	for i in 2:
		if not _shipment(row,districts,i,int(row.closed) if closed else now):
			return false
	return not closed or Net.complete(districts,row)


static func _shipment(row: Dictionary, districts: Dictionary, leg: int, until: int) -> bool:
	var lot: Variant = row.loads[leg]
	var left := Net.batch(districts,row.path,int(row.priority),leg)
	var source: Dictionary = districts[int(row.path[leg])]
	var dest: Dictionary = districts[int(row.path[leg+1])]
	if not Check.exact(lot,["source","dest","good","stock","after","held","entries"]) \
			or not Check.whole(lot.source,int(row.path[leg]),int(row.path[leg])) \
			or not Check.whole(lot.dest,int(row.path[leg+1]),int(row.path[leg+1])) \
			or not Check.whole(lot.good,source.output,source.output) \
			or not Check.whole(lot.stock,1,Net.STOCK+Net.OVERFLOW) \
			or not Check.whole(lot.after,Net.floor_stock(source),Net.STOCK+Net.OVERFLOW-1) \
			or Net.debited(lot) != left \
			or not Check.whole(lot.held,0,int(lot.stock)-Net.floor_stock(source)-left) \
			or not lot.entries is Array or lot.entries.size() > left:
		return false
	var earliest := Net.arrival(row.path,leg,int(row.sent))
	for event in lot.entries:
		# Time, stock before/after credit, actual draw, uncovered target,
		# free room net of contracted imports, and existing local pledges.
		if not event is Array or event.size() != 7 or not Check.whole(event[0],earliest,until) \
				or int(event[0])%int(dest.period) != 0 or not Check.whole(event[1],0,Net.STOCK-1) \
				or not Check.whole(event[2],int(event[1])+1,Net.STOCK) \
				or not Check.whole(event[3],0,Net.League.shift_cost(dest)+int(dest.id in ["mine","exchange"] and dest.need == 2)) \
				or not Check.whole(event[4],0,maxi(0,int(dest.reserve)-int(event[1]))) \
				or not Check.whole(event[5],1,Net.STOCK-int(event[1])) \
				or not Check.whole(event[6],0,int(event[1])):
			return false
		var shortage := Net.missing(dest,int(event[1]),int(event[6]),int(event[4]))
		var n := Net.release(left,int(event[5]),int(event[3]),shortage)
		if int(event[2])-int(event[1]) != n:
			return false
		left -= n
		earliest = int(event[0])+1
	return true


static func workshop(book, id: int) -> bool:
	if id < 24 or id >= Atlas.RIM_END*6 or id%6 == 0 or not book.yards.running(id):
		return false
	var chart = book.catalogue()
	var region := floori(id/6.)
	return chart.zones[region] >= 0 and book.Plan.kind_at(chart,region,id%6) == "island" \
			and book.Plan.kind_at(chart,region,0) == "station"


# The Atlas and authenticated actor are available at LayoutStore's two
# boundaries. RegionDirector owns numeric and economic validation.
static func linked(region: Dictionary, book, actor: String) -> bool:
	if not region.has("strategic"):
		return true
	var data: Variant = region.strategic
	if not Check.exact(data,["owner","serial","order","last"]) or actor.is_empty() or data.owner != actor:
		return false
	for row in [data.order,data.last]:
		if not row is Dictionary:
			return false
		if not row.is_empty() and (not Check.whole(row.get("shop"),24,Atlas.RIM_END*6-1) \
				or not workshop(book,int(row.shop))):
			return false
	return true


static func decode(row: Dictionary) -> Dictionary:
	var order := row.duplicate(true)
	if order.is_empty():
		return order
	for key: String in ["serial","at","shop","sent","priority","closed"]:
		if order.has(key):
			order[key] = int(order[key])
	for i in 3:
		order.path[i] = int(order.path[i])
	for lot: Dictionary in order.get("loads",[]):
		for key: String in ["source","dest","good","stock","after","held"]:
			lot[key] = int(lot[key])
		for entry: Array in lot.entries:
			for j in entry.size():
				entry[j] = int(entry[j])
	return order
