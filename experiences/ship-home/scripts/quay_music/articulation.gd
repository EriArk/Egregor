# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Decode the local Action timeline, including contacts after changing hands.
## Never infer a hit, defence or reload from an input press or a visual trace.
const Arms = preload("armature.gd")
const MAGAZINE := ["pistol", "smg", "carbine", "rifle", "marksman", "sniper"]
const CELLS := ["pulse", "needle", "ion", "gravity", "beam", "plasma", "rail", "experimental"]
const STRONG := ["breaker", "finish", "fall", "fracture", "cleave", "wheel", "orbit",
	"surge", "overdrive", "flare", "hammer_fall", "slug", "suppress", "shove", "gather", "anchor"]
const LIGHT := ["fleche", "riposte", "lunge", "dash", "withdraw", "trace", "thread",
	"beacon", "tag", "bridge", "lift", "weld", "seed", "focus", "deep_focus", "latch", "single"]
var _sku := ""
var _swing := -1
var _round := -1
var _charge := 0.


static func reload_key(sku: String) -> String:
	match sku:
		"revolver": return "cylinder"
		"shotgun": return "pump_feed"
		"lmg": return "belt_feed"
		"sniper", "marksman": return "breech"
		"bow": return "nock"
		"crossbow": return "catch"
	if sku in MAGAZINE:
		return "rack"
	if sku in CELLS:
		return "cell_seat"
	return ""


static func draw_key(sku: String) -> String:
	return "sheath" if sku in ["sword", "sabre", "rapier", "katana", "greatsword",
			"twins", "daggers", "glaive", "scythe"] else "leather"


static func _number(value: Variant, maximum: float = 1.) -> float:
	if (value is float or value is int) and is_finite(value):
		return clampf(value, 0., maximum)
	return 0.


static func _note(key: String, role: String, gain: float, pitch: float) -> Dictionary:
	return {"key": key, "role": role, "gain": gain, "pitch": pitch}


func clear() -> void:
	_sku = ""
	_swing = -1
	_round = -1
	_charge = 0.


func read(e: Dictionary) -> Dictionary:
	if e.has("ok"):
		if not e.ok is bool or not e.ok:
			return {}
		var reaction: String = e.get("reaction", "") if e.get("reaction") is String else ""
		if reaction in ["evade", "parry", "block"]:
			return _note(reaction, "hit", .17 if reaction == "evade" else .286, 1.)
	var kind: Variant = e.get("kind", "")
	var sku: Variant = e.get("sku")
	if not sku is String or not Arms.PROFILE.has(sku):
		return {}
	var f: float = Arms.PROFILE[sku][2]
	var weight := clampf((520. - f) / 430., 0., 1.)
	var fit := 1.104 - .207 * weight
	if e.has("ok"):
		var surface: Variant = e.get("surface")
		if not surface is String or not Arms.IMPACT.has(surface):
			return {}
		var impulse := _number(e.get("feedback"))
		var contact_pitch := 1.094 - weight * .096 - .112 * impulse
		if sku in ["hammer", "shotgun", "shield", "greatsword"]:
			contact_pitch *= .904
		if e.get("coating", "") in ["frost", "arc", "fire", "wind", "growth"]:
			contact_pitch *= 1.064
		return _note("hit_" + surface, "hit", .154 + .154 * sqrt(impulse), contact_pitch)
	match kind:
		"draw":
			return _note(draw_key(sku), "fitting", .171, fit)
		"guard":
			return _note("leather" if e.get("mode") == "dodge" else "guard", "fitting", .128, fit)
		"reload":
			var part := reload_key(sku)
			if part.is_empty() or _number(e.get("ammo")) <= 0.:
				return {}
			return _note(part, "fitting", .223, fit)
		"release":
			if e.get("mode") == "sweep":
				return _attack(e, sku, false, _number(e.get("charge")))
			# Action emits release *and* shot for the same round. Only the
			# latter has recoil, feedback and the true muzzle transform.
			_sku = sku
			_swing = e.get("swing", -1)
			_round = e.get("round", -1)
			_charge = _number(e.get("charge"))
		"shot":
			if e.get("pellet", -1) != 0:
				return {}
			var paired: bool = sku == _sku and e.get("swing") == _swing and e.get("round") == _round
			var stroke := _attack(e, sku, true, _charge if paired else 0.)
			if paired:
				clear()
			return stroke
	return {}


static func _attack(e: Dictionary, sku: String, fired: bool, charge: float) -> Dictionary:
	var impulse := _number(e.get("feedback")) if fired else .32
	var effect: Variant = e.get("effect")
	var force := 1. if effect in STRONG else (-.63 if effect in LIGHT else 0.)
	var pitch := 1. - force * .098 - .094 * charge
	var gain := .218 + .073 * impulse + .034 * force + .038 * charge
	if fired:
		pitch += .058 * _number(e.get("heat"), 100.) * .01 - .056 * impulse
		if sku in ["bow", "crossbow"]:
			pitch += .221 * charge
		elif sku in ["beam", "needle", "prism"]:
			gain *= .75
	else:
		if e.get("hand") == "left":
			pitch *= 1.057
		if e.get("step") == 3:
			pitch *= .906
			gain += .032
		if e.get("airborne", false):
			pitch *= 1.034
		if effect in ["scissor", "stride", "uppercut", "launch", "return"]:
			pitch *= .926
	var stroke := _note(sku, "arm", gain, pitch)
	if effect in ["cross", "reflect", "deflect", "brace", "intercept", "sheathe"]:
		# A checked cut brings the hilt back into the palm. Only defend()
		# can add a clang from a blow that really met the guard.
		stroke.tail = "sheath" if effect == "sheathe" else "guard"
		stroke.gain *= .78
		stroke.pitch *= .907
	elif fired and _number(e.get("heat"), 100.) >= 100.:
		stroke.tail = "cool"
	elif fired and e.get("last", false) and sku in MAGAZINE:
		stroke.tail = "stopper"
	return stroke
