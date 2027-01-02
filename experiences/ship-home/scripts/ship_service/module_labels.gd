# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display copy for the yard's module rack. Quotes, rows and receipts stay intact.
const Service = preload("labels.gd")
const L = Service.L
const Parts = preload("../yard_catalog.gd")


static func t(source: String) -> String:
	return L.t(source, "yard-modules")


static func title(id: String) -> String:
	return L.t(Parts.FITTINGS[id].name, "devices")


static func effect(id: String) -> String:
	return L.t(Parts.FITTINGS[id].effect, "devices")


static func material(sku: String) -> String:
	return L.t(Parts.NAMES[sku], "devices")


static func origin(sku: String) -> String:
	var source := Parts.source(sku)
	if L.current() == "en":
		return source
	match source:
		"Asteroid belts": return L.t("Asteroid belt", "atlas")
		"Derelicts": return L.t("Wreck", "atlas")
	return source


# Only accept an exact integer field from the original caption. In particular
# the paid price can differ from today's price on the rack.
static func _amount(value: String, prefix: String, suffix: String) -> int:
	var digits := value.trim_prefix(prefix).trim_suffix(suffix)
	if not digits.is_valid_int():
		return -1
	var n := digits.to_int()
	return n if n >= 0 and value == prefix + str(n) + suffix else -1


static func measure(value: String) -> String:
	if value in ["Installed", "Kit in inventory"]:
		return t(value)
	var cost := _amount(value, "", " cr")
	return Service.t("%d cr") % cost if cost >= 0 else value


static func status(value: String, model: String, installed: bool, kit: bool) -> String:
	if installed:
		return t("Installed on %s") % model
	return t("Kit in inventory") if kit else t("Fit for %s") % measure(value)


# Resolve the module from the receipt, even if the selected slot has changed.
static func receipt(value: String) -> String:
	if L.current() == "en":
		return value
	for id: String in Parts.KITS:
		var prefix: String = Parts.FITTINGS[id].name + " fitted"
		if not value.begins_with(prefix):
			continue
		if value == prefix + " · Parts used":
			return t("%s fitted · Parts used") % title(id)
		if value == prefix:
			return t("%s fitted") % title(id)
		var paid := _amount(value, prefix + " · −", " cr")
		if paid > 0:
			return (t("%s fitted") % title(id)) + " · −" + (Service.t("%d cr") % paid)
	return value


static func notice(value: String) -> String:
	if value.is_empty() or L.current() == "en":
		return value
	match value:
		"Pay with credits and keep the cargo?", "Use the listed parts from cargo?":
			return L.t(value, "services-paper")
		"Checking balance…", "Confirming payment…", "Payment pending · Reconnecting to dispatch.", \
		"Return to your own ship.", "Dock your ship here first.", "Balance changed · Review the price again.":
			return L.t(value, "devices")
		"Save failed · No payment taken", "Save unavailable · No payment taken", "Save failed · Payment pending":
			return L.t(value, "ferries")
		"Updating inventory…": return L.t(value, "activities-paper")
		"Cargo offline · Install the compression module on the lower deck.": return L.t(value, "school-map")
	var missing := _amount(value, "Need ", " more credits.")
	if missing > 0:
		return L.t("Need %d more credits.", "ship-receipts") % missing
	var result := receipt(value)
	return t(value) if result == value else result
