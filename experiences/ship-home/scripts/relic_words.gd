# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display text for the two helical machines. Node kinds, glyph IDs and the
## saved circuit prefix stay independent of the language and the input device.
const Language = preload("res://scripts/game_language.gd")
const SEP := "  ·  "
const ARROW := "  →  "


static func _t(source: String) -> String:
	return Language.t(source, "relic")


static func _shared(source: String) -> String:
	return Language.t(source, "frontier-relic")


static func site_name(source: String) -> String:
	match source:
		"Meridian Engine": return _t("Meridian Engine")
		"Inverted Archive": return source if Language.current() == "en" else _shared("Inverted archive")
	return source


static func _node_name(n: Dictionary, glyphs: Array) -> String:
	match n.kind:
		"pad": return _t("Dock")
		"gate": return _t("Fold gate")
		"ignite": return _shared("Ignition")
		"crown": return _t("Crown")
	if n.kind.begins_with("up"):
		return _t("Lift %d") % (n.deck + 1)
	if n.kind.begins_with("down"):
		return Language.t("Return", "stalls-paper")
	if n.kind.begins_with("relay"):
		return _shared(glyphs[n.glyph]) + " " + str(n.deck)
	return n.name


static func order(machine, deck: int) -> String:
	if deck == 0:
		return _shared("Ignition")
	var first := 2 * deck - 1
	return machine.nodes[machine.circuit[first]].name + ARROW + machine.nodes[machine.circuit[first + 1]].name


static func _place(machine, i: int) -> String:
	var n: Dictionary = machine.nodes[i]
	if n.kind == "pad":
		return Language.t("Return to your ship through the boarding lift.", "mission")
	if n.kind in ["gate", "crown"]:
		if machine.complete():
			return _shared("Fold open  ·  Crown ↔ dock")
		return _t("Link all relays to connect dock and crown.")
	if n.glyph >= 0:
		if machine.connected(i):
			return _shared("Linked")
		if n.kind == "ignite":
			return _shared("Start ignition")
		return _t("Link in order  ·  %s") % order(machine, n.deck)
	if machine.unlocked(n.deck):
		return _t("Lift powered")
	if n.deck == 0:
		return _shared("Start ignition")
	return _shared("Link %s") % order(machine, n.deck)


## Call after reading power, and again on a language change. Rebuild names
## before using them in the map. Intermediate path vertices are not stations.
static func refresh(machine, glyphs: Array) -> void:
	for ids: PackedInt32Array in machine.floors:
		for i: int in ids:
			var n: Dictionary = machine.nodes[i]
			n.name = _node_name(n, glyphs)
	var progress: String = _shared("Circuit  %d / %d") % [machine.power, machine.circuit.size()]
	if machine.complete():
		machine.title = progress + SEP + _shared("Fold open")
	else:
		var target: String = machine.nodes[machine.circuit[machine.power]].name
		machine.title = progress + SEP + _shared("Next  ·  %s") % target
	for kind: String in machine.places:
		machine.places[kind] = _place(machine, machine.stops[kind])


static func ion_hint(button: String, compact := false) -> String:
	var glyph := button.strip_edges()
	if glyph.is_empty():
		return ""
	var tool_name := Language.t("Ion", "gear-duty") if compact else Language.t("Ion driver", "armory")
	return glyph + "  " + tool_name


## The caller supplies a live binding only when the bridge is available.
static func caption(machine, i: int, ion_button: String = "") -> String:
	var n: Dictionary = machine.nodes[i]
	if n.kind in ["gate", "crown"]:
		if machine.complete():
			return _shared("Cross to crown") if n.kind == "gate" else _shared("Cross to dock")
		return _t("Dormant  ·  Find %s") % machine.nodes[machine.circuit[machine.power]].name
	if machine.lifts.has(i):
		if machine.lifts[i] < i:
			return _shared("Lift ↓ %d") % n.deck
		if not machine.unlocked(n.deck):
			return _shared("Lift locked") + SEP + order(machine, n.deck)
		return _shared("Lift ↑ %d") % (n.deck + 2)
	if n.glyph < 0:
		return ""
	if machine.complete() or machine.connected(i):
		return n.name + SEP + _shared("Linked")
	var required: int = machine.circuit[machine.power]
	if required != i:
		return _shared("Locate %s") % machine.nodes[required].name
	var manual: String = _shared("Start ignition") if n.kind == "ignite" else _shared("Link %s") % n.name
	var alternative := ion_hint(ion_button, true)
	return manual if alternative.is_empty() else manual + "  /  " + alternative


static func crossed(destination: String) -> String:
	return _t("Fold crossed  ·  %s") % destination


static func follow(target: String) -> String:
	return _t("Follow the circuit  ·  %s") % target


static func linked(current: String, target: String, done: bool) -> String:
	if done:
		return _shared("Fold open  ·  Crown ↔ dock")
	return _shared("Linked  ·  %s") % current + ARROW + target
