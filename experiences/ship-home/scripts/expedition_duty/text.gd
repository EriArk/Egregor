# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display only. The journal, counter, field labels and training follow the same order.
const Plan = preload("plan.gd")
const Lang = preload("../game_language.gd")


static func t(source: String) -> String:
	return Lang.t(source, "expedition-duty")


static func changed() -> String:
	return t("Order changed. Check the case again.")


static func title(e: Dictionary) -> String:
	return t("D · Sample commission") if e.duty.kind == "commission" else t("C · Expedition lead")


static func sample(index: int) -> String:
	return [t("Water"), t("Sand"), t("Pollen")][index]


static func site(index: int) -> String:
	return [t("Lagoon water"), t("Beach sand"), t("Orchard pollen")][index]


static func samples(mask: int) -> String:
	var names := PackedStringArray()
	for index in Plan.KEYS.size():
		if mask & (1 << index):
			names.append(site(index))
	return " + ".join(names)


static func pair(e: Dictionary) -> String:
	return "%s → %s" % [sample(Plan.first(e)), sample(Plan.control(e))]


static func assignment(e: Dictionary, seat: int) -> String:
	return "%s → #%d   ·   %s → #%d" % [sample(Plan.first(e)), seat + 1, sample(Plan.control(e)), 2 - seat]


static func badge(e: Dictionary, seat: int) -> String:
	var text := "#%d" % (seat + 1)
	if Plan.receiver(e) < 0:
		return text
	var primary := seat == Plan.receiver(e)
	var accepted: bool = e.duty.handed if primary else e.phase in ["packed", "back", "lab", "done"]
	return text + " · " + sample(Plan.first(e) if primary else Plan.control(e)) + ("  ✓" if accepted else "")


static func hint(e: Dictionary) -> String:
	match Plan.step(e):
		"ready": return t("Pier 03 · Take Reed to Echo Orchard.")
		"out": return t("Meet the team at the camp by Pier 03.")
		"assign": return t("At the camp desk, pick who gets the first sample. The other researcher takes the control.")
		"first": return t("Scan %s at the ▼ marker, then return to the desk.") % site(Plan.first(e))
		"handoff": return t("At the desk, give %s to #%d.") % [sample(Plan.first(e)), Plan.receiver(e) + 1]
		"control": return t("Control sample · Scan %s for #%d.") % [site(Plan.control(e)), 2 - Plan.receiver(e)]
		"seal": return t("Back at the desk, hand %s to #%d and seal the case.") % [sample(Plan.control(e)), 2 - Plan.receiver(e)]
		"packed": return t("Pier 03 · Return on Reed.") if e.carrier == "reed" else t("At camp, take both researchers and the case aboard your ship.")
		"back": return t("Disembark at Lantern Biostation.")
		"file": return t("File the sealed case at Lantern to collect your fee. Use the field office or your ship’s terminal.")
		"done": return t("Samples archived. Fee paid.")
	return ""


static func steps(e: Dictionary) -> Array:
	var seat := Plan.receiver(e)
	var sealed: bool = e.phase in ["packed", "back", "lab", "done"]
	var steps_list := [[t("Meet the team at the camp by Pier 03."), e.phase not in ["ready", "out"]]]
	if e.duty.kind == "expedition":
		steps_list.append([t("Assign both researchers") if seat < 0 else assignment(e, seat), seat >= 0])
	steps_list.append([site(Plan.first(e)), bool(int(e.samples) & (1 << Plan.first(e)))])
	steps_list.append([t("Hand over the first sample"), e.duty.handed])
	steps_list.append([site(Plan.control(e)), e.samples == e.need])
	steps_list.append([t("Seal the case"), sealed])
	steps_list.append([t("File at Lantern"), e.phase == "done"])
	return steps_list


static func action(e: Dictionary, seat: int, fee: int) -> String:
	match Plan.step(e):
		"assign": return t("Assign #%d first") % (seat + 1)
		"handoff": return t("Give to #%d") % (Plan.receiver(e) + 1)
		"seal": return t("Seal with #%d") % (2 - Plan.receiver(e))
		"file": return t("File · +%d cr") % fee
	return ""
