# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Evidence from the caller's current expedition. 'entry' is the public
## AtlasRegionPlan echo at the target, never its temporary contact index.
## Keep this layer independent of the Atlas generator, live nodes and saves.
## A host must verify observations and permissions before committing work.

const HABITATS := ["orchard", "autumn", "fen", "reed", "prism", "steppe", "ember"]


static func _positive(value: Variant) -> bool:
	return value is int and value > 0 and value <= 2_147_483_647


static func _point(value: Variant) -> bool:
	return value is Vector3 and value.is_finite() and value.length_squared() < 1.0e16


static func _named(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()


static func _is(entry: Variant, kind: String) -> bool:
	return entry is Dictionary and _named(entry.get("key")) and _named(entry.get("kind")) and entry.kind == kind


static func _habitat(entry: Variant) -> String:
	if not _is(entry, "island") or not entry.get("habitat") is Dictionary:
		return ""
	var biome: Variant = entry.habitat.get("biome")
	return biome if biome is String and biome in HABITATS else ""


static func _rift(e: Dictionary, data: Dictionary, out: Dictionary, finish: int) -> String:
	if not _is(e, "tear") or not _positive(e.get("folds")) or e.folds < 3 or e.folds > 7:
		return "tear"
	# Intersection of two independent readings, bounded by the forecast's life.
	out.opens = finish
	for field in ["inner", "outer"]:
		var span: Variant = data.get(field)
		if not span is Vector2i or span.x < 0 or span.x >= span.y:
			return field
		out.opens = maxi(out.opens, span.x)
		out.valid_until = mini(out.valid_until, span.y)
	if out.opens >= out.valid_until:
		return "no_overlap"
	out.folds = e.folds
	return ""


static func _circuit(e: Dictionary, data: Dictionary, out: Dictionary) -> String:
	if not _is(e, "relic") or e.get("style") not in ["archive", "orrery"]:
		return "machine"
	var order: Variant = data.get("circuit") # Plan.topology(entry).circuit
	if not _positive(e.get("decks")) or e.decks < 2 or e.decks > 6:
		return "decks"
	if not order is Array or order.size() != 2 * e.decks - 1:
		return "circuit"
	var seen := {}
	for node in order:
		if not _positive(node) or seen.has(node):
			return "circuit"
		seen[node] = true
	var progress: Variant = data.get("progress")
	if not progress is int or progress < 0 or progress >= order.size():
		return "progress"
	if not _positive(data.get("node")) or order[progress] != data.node:
		return "node"
	out.activated_node = data.node
	out.opens_fold = progress + 1 == order.size()
	return ""


static func _flow(data: Dictionary, out: Dictionary) -> String:
	# Use a measured tangent of Atlas.currents and the planned course in
	# chart coordinates. Both fuel estimates must refer to the same trip.
	for field in ["flow", "heading"]:
		if not _point(data.get(field)) or data[field].is_zero_approx():
			return field
	var along: float = data.flow.normalized().dot(data.heading.normalized())
	if along <= 0.0:
		return "against_current"
	if not _positive(data.get("normal_fuel")) or not _positive(data.get("with_current")):
		return "fuel"
	if data.with_current >= data.normal_fuel:
		return "no_saving"
	out.saving = data.normal_fuel - data.with_current
	out.alignment = along
	return ""


static func review(key: String, data: Dictionary, finish: int, out: Dictionary) -> String:
	if not data.get("entry") is Dictionary:
		return "entry"
	var e: Dictionary = data.entry
	if not _named(e.get("key")) or e.key != out.target or not _named(e.get("kind")):
		return "address"
	match key:
		"rift_tuner":
			return _rift(e, data, out, finish)
		"grove_gardener":
			if _habitat(e) != "prism":
				return "crystal_grove"
			# Aquifer resonance needs both vein and water contacts.
			if not data.get("resonance") is int or data.resonance != 3:
				return "resonance"
			if not _positive(data.get("clean_tips")) or data.clean_tips < out.amount:
				return "clean_tips"
			out.tuned_branches = out.amount
			out.optical_cuttings = out.amount
		"island_keeper":
			if _habitat(e).is_empty() or not _point(e.get("p")):
				return "island"
			if not _is(data.get("beacon"), "station") or data.beacon.key == e.key:
				return "beacon"
			if not _point(data.get("before")) or not _point(data.get("after")):
				return "fixes"
			out.drift = data.after - data.before
			out.approach = e.p + out.drift
			out.reference = data.beacon.key
		"local_physicist":
			if not _is(e, "relic") or not _named(e.get("style")) or e.style != "excavation" or not e.get("mirror") is bool:
				return "excavation"
			if not data.get("layer") is int or data.layer not in [0, 1]:
				return "layer"
			# ClusterFields swaps the two layers on mirrored sites.
			var law: int = data.layer ^ int(e.mirror)
			if not data.get("law") is int or data.law != law:
				return "law"
			out.layer = data.layer
			out.law = law
			if law == 0:
				out.gravity = 0.42
			else:
				out.local_current = Vector3.BACK
		"anchor_tuner":
			if not _is(e, "station"):
				return "platform"
			if not _positive(data.get("required_load")) or not _positive(data.get("tested_load")):
				return "load"
			if data.tested_load < data.required_load:
				return "under_load"
			out.rated_load = data.tested_load
		"current_catcher":
			if e.kind not in ["station", "island", "knot", "tear", "relic"]:
				return "waypoint"
			return _flow(data, out)
		"lost_archivist":
			if not _is(e, "relic") or e.get("style") not in ["archive", "excavation"]:
				return "records"
			if not _named(data.get("letter")) or not _named(data.get("plan")) or data.letter != data.plan:
				return "address_match"
			if not _named(data.get("recipient")):
				return "recipient"
			out.address = data.letter
			out.recipient = data.recipient
		"mechanism_restorer":
			return _circuit(e, data, out)
		"glow_breeder":
			if _habitat(e) != "fen":
				return "moth_habitat"
			if not _positive(data.get("roosts")) or data.roosts < out.amount:
				return "roosts"
			if not _positive(data.get("visitors")):
				return "visitors"
			out.lit_roosts = mini(out.amount, data.visitors)
			out.pollinators = data.visitors
		"unstable_cartographer":
			if e.kind not in ["knot", "tear"] or not _point(data.get("detour")):
				return "detour"
			if not _positive(data.get("margin")) or not _positive(data.get("drift_per_minute")):
				return "drift"
			# A measured fix expires as the moving boundary eats its margin.
			var observed: Variant = data.get("observed_at")
			if not observed is int or observed < 0 or observed > finish:
				return "observation"
			var safe_minutes := floori(float(data.margin) / data.drift_per_minute)
			out.valid_until = mini(out.valid_until, observed + safe_minutes)
			if out.valid_until <= finish:
				return "stale"
			out.detour = data.detour
		"melody_collector":
			var biome := _habitat(e)
			if biome.is_empty() or not _named(data.get("album_key")) or data.album_key != e.key:
				return "album"
			# Wind, water, mineral. Require all three stems of the field mix.
			if not _point(data.get("mix")) or data.mix[data.mix.min_axis_index()] <= 0.0:
				return "mix"
			out.track = biome
			out.mix = data.mix / (data.mix.x + data.mix.y + data.mix.z)
		"species_relocator":
			var destination: Variant = data.get("destination")
			var habitat := _habitat(destination)
			if _habitat(e).is_empty() or habitat.is_empty() or destination.key != out.destination or destination.key == e.key:
				return "destination"
			if not data.get("habitats") is Array or habitat not in data.habitats:
				return "habitat"
			if not _named(data.get("population")):
				return "population"
			out.population = data.population
			out.inspect_at = finish + 1440
		"beacon_keeper":
			if not _is(e, "station") or not _is(data.get("peer"), "station"):
				return "station"
			if e.key.get_base_dir() == data.peer.key.get_base_dir():
				return "region"
			if not _positive(data.get("signal")) or not _positive(data.get("reply")) or data.signal != data.reply:
				return "reply"
			out.receiver = data.peer.key
			out.night_signal = data.signal
		_:
			return "unsupported"
	return ""
