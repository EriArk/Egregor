# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A keepsake belongs to a local voyage. It is never an outfit, a trade
## item, a harvest, a currency grant or proof of owning a market stall.
const R = preload("../egregore_regions.gd")
const KEY := "return-flight/bazaar"
const ID := "ticket-punch/rook"
const SKU := "ticket-punch"
const SITE := R.BAZAAR_CONTACT
const HOUSE := "curios"


static func _whole(v: Variant, end: int, start := 0) -> bool:
	return (v is float or v is int) and v >= start and v <= end and v == int(v)


static func valid(row: Variant, now: int, dinner: Dictionary) -> bool:
	if not row is Dictionary: return false
	if row.is_empty(): return true
	if row.size() != 6 + int(row.has("stand")) or row.get("version") != 1 or row.get("gift") != ID \
			or not _whole(row.get("at"),now) or not row.get("host") is bool: return false
	if row.has("stand"):
		var sample: Variant = row.stand
		if not sample is Dictionary or sample.get("terrain") not in ["island","station"] \
				or not _whole(sample.get("at"),now,int(row.at)):return false
		if sample.has("display"):
			if sample.size()!=4 or not sample.get("host") is bool \
					or not _whole(sample.display,now,int(sample.at)):return false
		elif sample.size()!=2:return false
	var tea: Variant = row.get("tea")
	if not tea is Dictionary or tea.size() > 2: return false
	if not tea.is_empty() and (not _whole(tea.get("out"),now,int(row.at)) \
			or (tea.size() == 2 and not _whole(tea.get("served"),now,int(tea.out)))): return false
	var link: Variant = row.get("evidence")
	if not link is Dictionary or not _whole(link.get("at"),int(row.at)): return false
	if link.get("kind") == "photo":
		return link.size() == 2 and dinner.get("photo") == "concourse" and dinner.get("at") == link.at
	if link.get("kind") != "bill" or link.size() != 6: return false
	# Retain the old receipt, not a pointer to a buyer's mutable latest order.
	return _whole(link.get("source"),R.CONTACTS.size()-1) and _whole(link.get("dest"),R.CONTACTS.size()-1) \
		and link.source != link.dest and R.CONTACTS[int(link.source)].sector == R.CONTACTS[int(link.dest)].sector \
		and _whole(link.get("signed"),9007199254740991,1) and link.get("firm") is bool


static func restore(row: Dictionary) -> Dictionary:
	if row.is_empty(): return {}
	var copy := row.duplicate(true)
	copy.version=int(copy.version)
	copy.at=int(copy.at)
	if copy.has("stand"):
		copy.stand.at=int(copy.stand.at)
		if copy.stand.has("display"):copy.stand.display=int(copy.stand.display)
	for key in copy.tea: copy.tea[key]=int(copy.tea[key])
	for key in ["at","source","dest","signed"]:
		if copy.evidence.has(key):copy.evidence[key]=int(copy.evidence[key])
	return copy


static func owned(saved: Dictionary) -> bool:
	var record: Dictionary = saved.get("record",{})
	var gift: Dictionary = record.get("punch",{})
	return not gift.is_empty() and valid(gift,int(saved.get("now",0)),record.get("dinner",{}))


static func specimens(store) -> Array:
	if not owned(store.region_state):return []
	return [{"id":ID,"sku":SKU}]
