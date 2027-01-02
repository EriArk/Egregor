# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A station and the receiver can point at the same result. Match the
## contact and kind of work during the issuing watch, even across ports.
## Different signals keep individual receipts and may be taken out of order.
const Signals = preload("../signal_quests.gd")
const R = Signals.R
const Language = preload("../game_language.gd")


static func reason() -> String:
	return Language.t("The other service already paid for this work.", "radio-pay")


static func covered(order: Dictionary, receipts: Dictionary, seconds: int, plan: Callable) -> bool:
	if receipts.is_empty() or order.family == "mining": return false
	var region: int = R.CONTACTS[order.port].sector
	@warning_ignore("integer_division")
	var count := seconds / Signals.PERIOD
	# Two boards can wrap onto one belt in a sector with few sites.
	# The signal and both boards must recognise the same paid expedition.
	@warning_ignore("integer_division")
	var watch: int = Signals.cycle(order.slot) / count if order.slot < 0 else order.slot
	if order.slot < 0 or order.family == "assay":
		for peer: int in R.PORT_CONTACT:
			if R.CONTACTS[peer].sector != region: continue
			if order.slot >= 0 and peer == order.port: continue
			var past: Dictionary = receipts.get("%d/%s" % [peer,order.family], {})
			if past.get("slot") != watch and watch not in past.get("prior", []): continue
			var other: Dictionary = plan.call(peer, watch, order.family)
			if other.get("target") == order.target: return true
	if order.slot < 0: return false
	var start: int = order.slot * count
	for tick in range(start, start + count):
		var source := Signals.origin(region,tick)
		if source.get("family") != order.family: continue
		var key := "signal/%d/%s/%d" % [source.port,order.family,tick]
		if not receipts.has(key): continue
		var packet := Signals.plan(source.port,Signals.slot(tick),order.family,1)
		if packet.get("target") == order.target: return true
	return false


# The station ledger replaces its latest receipt. Remember only actual
# earlier watch numbers, never infer payment for skipped watches.
static func remember(receipt: Dictionary, old: Dictionary) -> void:
	if receipt.slot < 0 or old.is_empty(): return
	var prior: Array = old.get("prior", []).duplicate()
	prior.append(old.slot)
	receipt.prior = prior


static func valid(receipt: Dictionary) -> bool:
	if not receipt.has("prior"): return true
	if receipt.slot < 0 or not receipt.prior is Array or receipt.prior.size() > receipt.slot: return false
	var last := -1
	for n in receipt.prior:
		if not Signals.Radio.Haul.Fund.whole(n,last+1,int(receipt.slot)-1): return false
		last = int(n)
	return true
