# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A finished galley portion. Origin is the underside of the foot, in metres.
## Share one Food between diners for its profile and ingredient mesh caches.
const Counter := preload("../galley_counter.gd")
const Life := preload("../district_life.gd")
const BOOK := "res://assets/mise/cookbook.json"
var _finishes: Array[StandardMaterial3D] = []
var _opacity := 0.


static func recipe(sku: String) -> Dictionary:
	if not ResourceLoader.exists(BOOK):
		return {}
	for row: Array in Life.MENU:
		if row[0] != sku:
			continue
		var book := load(BOOK) as JSON
		if book:
			for entry: Dictionary in book.data.recipes:
				if entry.id == row[2]:
					return entry
	return {}


func plate(food: Counter.Food, sku: String, dish: Dictionary) -> void:
	name = "Serving_" + sku
	hide()
	scale = Vector3.ONE * .001
	var deep: bool = dish.id == "salad"
	food.vessel(self, "bowl" if deep else "plate")
	for item: Array in dish.items:
		var part := food.garnish(self, item[0], sku)
		# Same target as GalleyCounter.on_plate, without instantiating its camera.
		var z: float = item[2] / (-sin(Counter.TILT) + item[2] * cos(Counter.TILT) / Counter.DISTANCE)
		var x: float = item[1] + (167. - item[1]) * z * cos(Counter.TILT) / Counter.DISTANCE
		part.position = Vector3(x, 48. if deep else 8., z)
	# Independent short fades on mobile too. Never tint another diner's dish.
	var copies := {}
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var finish := part.material_override as StandardMaterial3D
		if not copies.has(finish):
			copies[finish] = finish.duplicate()
			_finishes.append(copies[finish])
		part.material_override = copies[finish]


func reveal(amount: float) -> void:
	if amount == _opacity:
		return
	_opacity = amount
	visible = amount > 0.
	if not visible:
		return
	for finish in _finishes:
		finish.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if amount == 1. else BaseMaterial3D.TRANSPARENCY_ALPHA
		finish.albedo_color.a = amount
