# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A vocation describes an occupation, never a person, address, invitation
## or save slot. Only titles and dialogue follow the display language.
const Lang = preload("../game_language.gd")
const Roles = preload("roles.gd")
const Voices = preload("voices.gd")
const Shift = preload("forecast.gd")


static func keys() -> PackedStringArray:
	return PackedStringArray(Roles.JOBS.keys())


## Detached identifiers and quantities. Entries in methods overlay the
## default recipe. The alternative describes a possible response to a
## shortage of this job's output. For a specific blockage see forecast.
static func describe(key: String) -> Dictionary:
	if not Roles.JOBS.has(key):
		return {}
	var d := Roles.JOBS[key].duplicate(true)
	d.key = key
	d.input_units = _measures(d.inputs)
	for option: Dictionary in d.get("methods", {}).values():
		if option.has("inputs"):
			option.input_units = _measures(option.inputs)
	d.dialogue = {"request": 2, "work": 2}
	return d


static func _measures(inputs: Dictionary) -> Dictionary:
	var result := {}
	for item: String in inputs:
		result[item] = Roles.UNITS[item]
	return result


static func title(key: String) -> String:
	if not Voices.TEXT.has(key):
		return ""
	return Lang.t(Voices.TEXT[key][0], "frontier-vocations")


## Let the caller choose the variant from actual conversation history.
## Requests and work lines have separate contexts. Neither claims delivery.
static func line(key: String, phase: String, variant: int = 0) -> String:
	if not Voices.TEXT.has(key) or phase not in ["request", "work"] or variant not in [0, 1]:
		return ""
	var start := 1 if phase == "request" else 3
	return Lang.t(Voices.TEXT[key][start + variant], "frontier-vocations-dialogue")


## Forecast a single complete operation, without placing it on a calendar
## or granting stock, a new service, pay or an entitlement. A successful
## projection still needs a host with a real order and an available person.
## Supply venue, target, day, minute, available, wanted, skills, tools,
## state and budget. Products need space, dispatch needs route, classes
## and performances need places. Consumables need stock. Optionally hold
## back reserved inputs and subtract committed work from demand. Provide a
## deadline in absolute minutes, a quoted pay or an explicit method.
## Refusals can identify a referral and its method, or feasible substitutes.
## Recheck against the actual person, place, time and budget before use.
static func forecast(key: String, context: Dictionary) -> Dictionary:
	return Shift.evaluate(key, Roles.JOBS.get(key, {}), context)
