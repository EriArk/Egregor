# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One short-lived public consignment on each of two existing economic
## links. All three IDs here are regional contact indices, never Atlas IDs.
const R = preload("../egregore_regions.gd")
const League = preload("../island_confederation.gd")
const Yard = preload("../yard_production.gd")
const Relay = preload("../residents/relay_route.gd")
const Check = preload("../registry/ledger.gd")
const SPECIAL := [Relay.GARDEN,Relay.HUB,Relay.TOWN,Relay.PASTURE]
const BOTH := -1
const STOCK := 32 # RegionDirector.MAX_STOCK
const OVERFLOW := 4 # Maximum returning freight lot


static func ordinary(districts: Dictionary, site: int) -> bool:
	return districts.has(site) and site not in SPECIAL and Yard.recipe_at(R.CONTACTS[site]).is_empty()


static func fits(districts: Dictionary, path: Variant) -> bool:
	if not path is Array or path.size() != 3:
		return false
	for id in path:
		if not Check.whole(id,0,R.CONTACTS.size()-1) or not ordinary(districts,int(id)):
			return false
	var a := int(path[0])
	var b := int(path[1])
	var c := int(path[2])
	return a != b and b != c and a != c and R.CONTACTS[a].sector == R.CONTACTS[b].sector \
			and R.CONTACTS[b].sector == R.CONTACTS[c].sector \
			and districts[a].output == districts[b].need and districts[b].output == districts[c].need


# One complete shift at each receiver. A priority order covers a second
# full shift there. The other site keeps its basic allocation.
static func batch(districts: Dictionary, path: Array, priority: int, leg: int) -> int:
	return League.shift_cost(districts[int(path[leg+1])])*(2 if leg == priority else 1)


# Earliest release at the receiving store, in simulation seconds. The
# regional courier speed and both loading windows apply to the two legs
# independently. Nothing is credited on expiry alone.
static func arrival(path: Array, leg: int, sent: int) -> int:
	var start: Vector3 = R.CONTACTS[int(path[leg])].p
	var finish: Vector3 = R.CONTACTS[int(path[leg+1])].p
	return sent+24+ceili(start.distance_to(finish)/R.CRUISE_SPEED)


static func floor_stock(info: Dictionary) -> int:
	# Keep the existing resident basket threshold on food producers.
	return maxi(info.units,info.reserve) if info.output == 0 else int(info.units)


static func free_output(w, site: int) -> int:
	var info: Dictionary = w.districts[site]
	# Leave one entire local batch after all named exports and offers.
	return maxi(0,w.exportable(site,info.output)-floor_stock(info))


static func available(w, path: Array, priority: int) -> bool:
	for leg in 2:
		if free_output(w,path[leg]) < batch(w.districts,path,priority,leg):
			return false
	return true


# Work only when the captain opens the list. Group by sector and input
# first so adding another region does not multiply unrelated routes.
static func offers(w) -> Array:
	var buyers := {}
	for site: int in w.districts:
		if not ordinary(w.districts,site):
			continue
		var key := Vector2i(R.CONTACTS[site].sector,w.districts[site].need)
		if not buyers.has(key):
			buyers[key] = []
		buyers[key].append(site)
	var result := []
	for a: int in w.districts:
		if not ordinary(w.districts,a) or free_output(w,a) < 1:
			continue
		var sector: int = R.CONTACTS[a].sector
		for b: int in buyers.get(Vector2i(sector,w.districts[a].output),[]):
			for c: int in buyers.get(Vector2i(sector,w.districts[b].output),[]):
				var path := [a,b,c]
				if a != c and available(w,path,BOTH):
					result.append(path)
	return result


# Final store of record for each consignment. No credit to a captain,
# no copied order, no reservation in a company or passenger hold.
static func debited(leg: Dictionary) -> int:
	return int(leg.stock)-int(leg.after)


static func received(leg: Dictionary) -> int:
	var count := 0
	for event: Array in leg.entries:
		count += int(event[2])-int(event[1])
	return count


static func complete(districts: Dictionary, order: Dictionary) -> bool:
	if not order.has("loads"):
		return false
	for leg in 2:
		if received(order.loads[leg]) != batch(districts,order.path,order.priority,leg):
			return false
	return true


# An accepted but late shipment may cover the entire forecast. Preserve
# its space and still cover the next working shift from actual free stock.
static func missing(info: Dictionary, prior: int, held: int, gap: int) -> int:
	return maxi(gap,League.shift_cost(info)-maxi(0,prior-held))


# Bound by the actual input draw or an uncovered shift.
# Booked space always wins. Waiting outside a full store is lossless.
static func release(left: int, room: int, used: int, shortage: int) -> int:
	return maxi(0,mini(left,mini(room,maxi(used,shortage))))
