# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One layout for the ink and the pointer. All units are World Paper units.
## No input, focus changes or independent activation in the drawing layer.
const Reading = preload("reading.gd")
const District = Reading.Site.District
const TAG_W := 114.
const TAG_H := 48.
const LIMIT := 6
const MAIN := ["academy","council","clinic","archive","capsules","yard",
	"deck","alder","magic","lab","lamp","smith","range"]
const WEST := ["archive","clinic","capsules","council","yard","deck","forge","utility","residence"]
const EAST := ["magic","lab","lamp","academy","smith","range","alder","green","college","campus","depot","studios"]
var anchors := PackedVector2Array()
var pins := {}
var platforms: Array[Dictionary] = []
var labels := {}
var targets := {}
var occupied: Array[Rect2] = []
var player := Vector2.ZERO
var alder := Rect2()
var mooring := Rect2()
var field := Rect2()
var _symbols := {}
var _index := {}


func clear() -> void:
	player = Vector2.ZERO
	alder = Rect2()
	mooring = Rect2()
	field = Rect2()
	anchors.clear()
	pins.clear()
	platforms.clear()
	labels.clear()
	targets.clear()
	occupied.clear()
	_symbols.clear()
	_index.clear()


static func area(size: Vector2) -> Rect2:
	return Rect2(TAG_W+7., 5., size.x-2.*(TAG_W+7.), size.y-46.)


static func address(row: Dictionary) -> String:
	return row.get("tram",row.key.trim_prefix("tram/"))


func arrange(book: Reading, size: Vector2, frame: Transform2D, current: int, marked: String,
		whole: bool, stations: Array[Dictionary], travel = null) -> void:
	clear()
	field = area(size)
	player = frame * book.plan.project(book.feet)
	occupied.append(_square(player,9.25))
	for i in book.stops.size():
		var row: Dictionary = book.stops[i]
		_index[row.key] = i
		anchors.append(frame * book.plan.project(row.point))
	var red: int = _index.get(marked,-1)
	var order: Array[int] = [current]
	if red >= 0 and red != current:
		order.append(red)
	# A callout for the Academy stays reachable after End, even if the
	# reader has been browsing the far edge of another neighbourhood.
	_add(order,"academy")
	for key: String in District.ENTRIES:
		_add(order,key)
	for key: String in MAIN:
		_add(order,key)
	for i in book.stops.size():
		if i not in order:
			order.append(i)
	var stops := {}
	for station in stations:
		var p := frame * book.plan.project(station.point)
		if not field.has_point(p):
			continue
		var id: String = station.id
		var i: int = _index.get("tram/"+id,_index.get(id,-1))
		for j in book.stops.size():
			if book.stops[j].get("tram","") == id:
				i = j
				break
		if i < 0:
			continue
		var chosen := i == current or i == red
		var radius := 10.5 if frame.x.length() >= 2.72 else 7.9
		if whole or chosen:
			radius = 5.8 if whole else 11.6
		# Leave the boarding symbol on the approach side of the entrance,
		# including when the blue dot is exactly on the waiting circle.
		var approach := anchors[i].direction_to(p)
		var box := _place(p,radius,approach,26.,true)
		if not box.has_area():
			box = _place(p,5.,approach,30.)
		if not box.has_area():
			continue
		var same := anchors[i].distance_squared_to(p) < .01
		var key := "pin/"+str(i)+("" if same else "/tram")
		var item := {"i":i,"point":p,"box":box,"key":key,"number":station.number,"same":same}
		stops[i] = item
		platforms.append(item)
		_symbols[key] = box
		occupied.append(box)
	# At island scale the whole line can fit underneath six callouts.
	# Reserve the direction marks after numbered platforms and before
	# any movable door pins. They have no hit area of their own.
	if whole and travel:
		travel.arrange(frame,field,occupied)
		travel.reserve(occupied)
	for i in order:
		if not field.has_point(anchors[i]) or (stops.has(i) and stops[i].same):
			continue
		var key: String = book.stops[i].key
		var important := i == current or i == red
		var district := District.ENTRIES.has(key)
		# At shore scale a 3 m walk is only two paper pixels. A single
		# landing sign identifies an unselected close pair at that scale.
		if whole and stops.has(i) and not important and anchors[i].distance_to(stops[i].point) < 16.:
			continue
		var dir := field.get_center().direction_to(anchors[i])
		if stops.has(i):
			var pad: Vector2 = stops[i].point
			dir = pad.direction_to(anchors[i])
		var named := key in MAIN or district
		var box := _door(anchors[i],dir,important,named,whole,frame.x.length())
		if not box.has_area():
			continue
		pins[i] = box
		_symbols["pin/"+str(i)] = box
		occupied.append(box)
	_margins(book,size,order,current,red,stops,whole)
	# The pier and gangway own the taps. Show the actual craft only if
	# their bearings still leave the walker and every sign unobstructed.
	if book.moored and frame.x.length() >= 1.5:
		var pad := frame * book.plan.project(Reading.Site.LAST_FLOOR)
		mooring = _craft(pad,4.2*frame.x.length())
	if book.alder.is_finite() and book.alder.distance_to(Reading.Channel.PIER) < 18.:
		alder = _craft(frame * book.plan.project(book.alder),9.5)
	_expand_hits()


func _craft(p: Vector2, radius: float) -> Rect2:
	var box := _square(p,radius)
	if not _free(box):
		return Rect2()
	occupied.append(box)
	return box


func _add(order: Array[int], key: String) -> void:
	if _index.has(key) and _index[key] not in order:
		order.append(_index[key])


static func _square(p: Vector2, r: float) -> Rect2:
	return Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2.)


func _free(box: Rect2) -> bool:
	if not field.encloses(box):
		return false
	for other: Rect2 in occupied:
		if box.grow(1.35).intersects(other):
			return false
	return true


# Prefer the surveyed position. Where a foot, another pin or the edge of
# the useful paper intervenes, leave the dot in place and move the badge.
func _place(at: Vector2, radius: float, direction: Vector2, reach: float, outward := false) -> Rect2:
	var slot := _square(at,radius)
	if _free(slot):
		return slot
	if reach <= 0.:
		return Rect2()
	var axis := direction.normalized() if not direction.is_zero_approx() else Vector2.UP
	for offset: float in [6.,12.,18.,24.,30.,36.]:
		if offset > reach:
			break
		for side: int in [0,-1,1,-2,2,-3,3,4]:
			if outward and absi(side) > 2:
				continue
			var p := at + axis.rotated(side*PI*.25)*offset
			slot = _square(p,radius)
			if _free(slot):
				return slot
	return Rect2()


func _door(at: Vector2, dir: Vector2, important: bool, named: bool, whole: bool, zoom: float) -> Rect2:
	var r := 15.5 if important else 12.75
	if whole:
		r = 10. if important else 4.
	elif zoom < 2.72:
		r = 13. if important else 7.
	elif not named:
		r = 10.5
	var reach := 12. if named else 0.
	var shift := 18. if named else 6.
	if important:
		reach = 30.
		shift = 36.
	elif whole:
		reach = 0.
	elif zoom >= 2.72:
		reach = 24.
		shift = 24.
	var box := _place(at,r,dir,reach,important)
	if not box.has_area() and not whole:
		box = _place(at,7. if important else 5.,dir,shift)
	if not box.has_area() and important:
		box = _place(at,5.,dir,36.)
	return box


func pointer(i: int) -> Vector2:
	if pins.has(i):
		return pins[i].get_center()
	for item in platforms:
		if item.i == i:
			return item.box.get_center()
	return anchors[i]


func _margins(book: Reading, size: Vector2, order: Array[int], current: int, red: int,
		stops: Dictionary, whole: bool) -> void:
	var sides := [[],[]]
	for i in order:
		var id: String = book.stops[i].key
		var fixed := i == current or i == red or id == "academy"
		if not fixed and not pins.has(i) and not stops.has(i):
			continue
		if not fixed and id not in District.ENTRIES and (whole or id not in MAIN):
			continue
		var p := pointer(i)
		var column := int(p.x > size.x*.5)
		if absf(p.x-size.x*.5) < 48.:
			if id in WEST:
				column = 0
			elif id in EAST:
				column = 1
		if sides[column].size() >= LIMIT:
			continue
		sides[column].append(i)
	for side in 2:
		var column: Array = sides[side]
		column.sort_custom(func(a: int,b: int): return pointer(a).y < pointer(b).y)
		var step := TAG_H+8.
		var top := 5.
		for j in column.size():
			var i: int = column[j]
			var last := size.y-5.-TAG_H-(column.size()-1-j)*step
			var y := clampf(pointer(i).y-TAG_H*.5,top,last)
			var x := size.x-TAG_W-3. if side else 3.
			var box := Rect2(x,roundf(y),TAG_W,TAG_H)
			labels[i] = box
			targets["tag/"+str(i)] = box
			top = box.end.y+step-TAG_H


# Split the free distance between unequal symbols, rather than shrinking
# both hits to the smaller radius. The legend and gutters never take a tap.
func _expand_hits() -> void:
	for key: String in _symbols:
		var core: Rect2 = _symbols[key]
		var centre := core.get_center()
		var r := core.size.x*.5
		var edge := (centre-field.position).min(field.end-centre)
		var radius := minf(23.,minf(edge.x,edge.y))
		for other: Rect2 in occupied:
			if other == core:
				continue
			var gap := (centre-other.get_center()).abs()
			var extra := maxf(0.,maxf(gap.x,gap.y)-r-other.size.x*.5)
			radius = minf(radius,r+extra*.47)
		targets[key] = _square(centre,radius)
