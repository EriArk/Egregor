# SPDX-License-Identifier: GPL-3.0-or-later
extends "../port_chart.gd"
## A folding walking chart. The paper, printed streets and timetable survive a
## change of reader. Paths, pointer areas, the mooring and feet belong to a read.
const Relief = preload("relief.gd")
const Reading = Relief.Reading
const Plan = Reading.Plan
const Site = Reading.Site
const W = Reading.W
const Orchard = preload("../shore_orchard/grove.gd")
const Town = preload("city_print.gd")
const Tram = preload("tram_ink.gd")
const Keys = preload("chart_keys.gd")
const Book = preload("../pilot_card/spread.gd")
const PILOT := Color("126eb2")
const MARK := Color("a34533")
const FERRY := Color("366694")
const CLOSE := 4.35

var relief := Relief.new()
var town := Town.new()
var tram := Tram.new()
var keys := Keys.new()
var book: Reading
var frame: Transform2D
var magnify := 1.0
var whole := false
var selected_row := 0
var marker := ""
var anchors: PackedVector2Array:
	get: return keys.anchors
var targets: Dictionary:
	get: return keys.targets
var labels: Dictionary:
	get: return keys.labels
var _focus := ""
var _hot := ""
var _spine := PackedVector3Array()
var _line := PackedVector3Array()
var _transfer := PackedVector3Array()
var _roads: Plan
var _trees := PackedVector3Array()
var _beds: Array[Rect2] = []
var _captions := {}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE


func release_book() -> void:
	book = null
	trail = null
	trail_here = Vector3.ZERO
	trail_stop = -1
	frame = Transform2D.IDENTITY
	magnify = 1.
	whole = false
	selected_row = 0
	_roads = null
	keys.clear()
	tram.arrows.clear()
	_spine.clear()
	_line = PackedVector3Array()
	_transfer.clear()
	_trees.clear()
	_beds.clear()
	_captions.clear()
	marker = ""
	_focus = ""
	_hot = ""
	hide()


func bind(reading: Reading) -> void:
	release_book()
	book = reading
	_roads = book.plan
	relief.prepare(book)
	town.prepare(_roads)
	tram.prepare(_roads)
	_plantings()
	# Site.WALK names the civic walk, including intersections. Resolve its
	# actual bends and ramps through the same AStar as the field navigator.
	var prior := -1
	for id: String in Site.WALK:
		var node: int = _roads.stops.get(id, _roads.corners.get(id, -1))
		if prior >= 0 and node >= 0:
			var lane: PackedVector3Array = _roads.guide.get_point_path(prior, node)
			if not _spine.is_empty():
				lane = lane.slice(1)
			_spine.append_array(lane)
		prior = node


func present(index: int, marked: String, overview: bool) -> void:
	selected_row = index
	marker = marked
	whole = overview
	var row: Dictionary = book.stops[index]
	_line = row.path
	focus_trail(_roads, book.feet, row.stop)
	_view(row)
	keys.arrange(book, size, frame, index, marker, whole, tram.stops, tram)
	if not whole:
		tram.arrange(frame, keys.field, keys.occupied)
	show()
	queue_redraw()


# Keep a uniform metre in both axes. A local view includes the walker,
# every bend, the destination quarter and its actual boarding approach.
func _view(row: Dictionary) -> void:
	var field := Keys.area(size)
	var inset := field.grow(-11. if whole else -20.)
	var bounds := Rect2(_roads.project(book.feet), Vector2.ZERO).expand(_roads.project(row.point))
	for point: Vector3 in _line:
		bounds = bounds.expand(_roads.project(point))
	var id := Keys.address(row)
	_transfer.clear()
	for stop in tram.stops:
		if stop.id != id:
			continue
		bounds = bounds.expand(_roads.project(stop.dock)).expand(_roads.project(stop.point))
		if stop.point != row.point:
			_transfer = _roads.route(stop.point, row.stop)
			if not _transfer.is_empty() and not _transfer[0].is_equal_approx(stop.point):
				_transfer.insert(0, stop.point)
			for p: Vector3 in _transfer:
				bounds = bounds.expand(_roads.project(p))
		break
	if whole:
		bounds = bounds.merge(relief.bounds)
	else:
		var lot: Array = Site.District.LOTS.get("promenade" if id == "embankment" else id, [])
		if not lot.is_empty():
			var plot: Rect2 = lot[0]
			for p: Vector2 in [plot.position, plot.end, Vector2(plot.end.x,plot.position.y),
					Vector2(plot.position.x,plot.end.y)]:
				bounds = bounds.expand(_roads.project(Vector3(p.x,lot[1],p.y)))
	magnify = minf(CLOSE, minf(inset.size.x / maxf(1., bounds.size.x), inset.size.y / maxf(1., bounds.size.y)))
	frame = Transform2D(Vector2.RIGHT * magnify, Vector2.DOWN * magnify,
		field.get_center() - bounds.get_center() * magnify)


func focus_on(ring: String, hot: String) -> void:
	if _focus != ring or _hot != hot:
		_focus = ring
		_hot = hot
		queue_redraw()


func at(p: Vector3) -> Vector2:
	return frame * chart_trail(p)


func _project(points: PackedVector3Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p: Vector3 in points:
		result.append(at(p))
	return result


# Only accepted plantings from the orchard. Cargo clearances and landing
# squares also live in the waterfront array and must remain clear.
func _plantings() -> void:
	var land: Array = Reading.R.ISLANDS[Reading.Channel.HOME]
	var coast := Relief.Coast.new(true)
	for lot: Rect2 in book.gardens:
		var p := lot.get_center()
		if not Site.District.lot_at(p).is_empty() or lot.size.x > 6. or lot.size.y > 6.:
			continue
		var radius := 0.
		for row: Vector4 in Orchard.TREES:
			if lot.has_point(Vector2(row.x,row.y)):
				radius = minf(row.z, lot.size.x*.5)
				break
		if radius == 0. and not Orchard.BEDS.any(func(bed: Array): return lot.has_point(bed[0])):
			continue
		var floor_y := coast.shore_height(p,land[0],land[1],land[2])
		if is_finite(floor_y):
			var q := _roads.project(Vector3(p.x,floor_y,p.y))
			if radius > 0.:
				_trees.append(Vector3(q.x,q.y,radius))
			else:
				_beds.append(Rect2(q-lot.size*.5,lot.size))
	for tree: Vector3 in book.trees:
		var point := _roads.project(tree)
		_trees.append(Vector3(point.x,point.y,1.65))


func _tree(p: Vector2, radius: float) -> void:
	draw_circle(p + Vector2(0.25, 0.38) * radius, radius, Color("45765787"), true, -1, true)
	draw_circle(p, radius * 0.93, Color("438561"), true, -1, true)
	draw_circle(p - Vector2(0.22, 0.26) * radius, radius * 0.71, Color("78ae60"), true, -1, true)
	if radius > 4.0:
		draw_circle(p + Vector2(radius * 0.25, -radius * 0.43), radius * 0.23, Style.SUN, true, -1, true)


func _garden() -> void:
	var visible_area := Rect2(Vector2.ZERO,size).grow(8.)
	var seen := {}
	for tree: Vector3 in _trees:
		var p := frame * Vector2(tree.x,tree.y)
		if not visible_area.has_point(p):
			continue
		var tile := Vector2i((p/7.).floor())
		if seen.has(tile):
			continue
		seen[tile] = true
		_tree(p,maxf(1.8,tree.z*magnify))
		if seen.size() >= 160:
			break
	for plot: Rect2 in _beds:
		var bed := frame * plot
		if not visible_area.intersects(bed):
			continue
		draw_rect(bed, Color("789451"))
		if bed.get_area() > 40.0:
			draw_line(bed.position, Vector2(bed.end.x, bed.position.y), Style.CREAM, 1.1, true)
			draw_circle(bed.get_center(), 1.7, Color("de7544"), true, -1, true)


func _streets() -> void:
	draw_set_transform_matrix(frame)
	draw_mesh(town.sheet, null)
	draw_multiline(town.streets, Color("977a4c99"), minf(.81,1.32/magnify), true)
	if not whole and not town.stairs.is_empty():
		draw_multiline(town.stairs, Color("886640aa"), 1.2/magnify, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if _spine.size() > 1:
		draw_polyline(_project(_spine), Color("c18751"), clampf(1.35*magnify, 1.7, 5.), true)


func _wayfinding() -> void:
	# The marker remains visible while browsing a different walk. Separate
	# its branch only after the last common node of the two AStar routes.
	if not marker.is_empty() and marker != book.stops[selected_row].key:
		for row: Dictionary in book.stops:
			if row.key != marker:
				continue
			var other: PackedVector3Array = row.path
			var split := 0
			while split < mini(other.size(), _line.size()) and other[split] == _line[split]:
				split += 1
			var fork := other.slice(maxi(0, split - 1))
			if fork.size() > 1:
				draw_polyline(_project(fork), MARK, 3.7, true)
			break
	# A dotted foot connection. Do not change the route or draw a chord
	# across the park between its entrance and the waiting circle.
	if not whole and _transfer.size() > 1:
		var step := 0.
		for j in range(1,_transfer.size()):
			var a := at(_transfer[j-1])
			var b := at(_transfer[j])
			var span := a.distance_to(b)
			while step < span:
				draw_circle(a + a.direction_to(b)*step, 1.85, Tram.VIOLET, true, -1, true)
				step += 6.
			step -= span
	if _line.is_empty():
		return
	var path := _project(_line)
	if keys.player.distance_to(path[0]) > 6.:
		draw_dashed_line(keys.player,path[0],PILOT,2.5,5.)
	if path.size() < 2:
		return
	draw_polyline(path, Style.GOLD, 4.7 if whole else 7., true)
	draw_polyline(path, Style.SUN, 2.6 if whole else 4., true)
	var next := 27.0
	for i: int in range(1, path.size()):
		var a := path[i-1]
		var b := path[i]
		var span := a.distance_to(b)
		if span < 0.01:
			continue
		var dir := a.direction_to(b)
		while next <= span:
			var p := a + dir * next
			var wing := dir.orthogonal() * 4.0
			var arrow := PackedVector2Array([p - dir * 4.0 + wing, p + dir * 2.0, p - dir * 4.0 - wing])
			draw_polyline(arrow, Style.GOLD, 4.2, true)
			draw_polyline(arrow, Style.SUN, 1.9, true)
			next += 46.0
		next -= span


func _legend() -> void:
	var y := size.y-36.
	var left := keys.field.position.x
	var box := Rect2(keys.field.end.x-118.,y,118.,32.)
	Tram.legend(self,Rect2(left,y,box.position.x-left-5.,32.))
	# A horizontal baseline in Plan.project has no height or Z contribution.
	var metres := 10
	for distance: int in [20,50,100,200]:
		if magnify*distance <= 57.:
			metres = distance
	var end := Vector2(box.end.x-10.,box.get_center().y)
	var start := end - Vector2.RIGHT * magnify * metres
	Style.pill(self, box, Color(Style.CREAM, .96), Color(Style.HEAD,.4), 1)
	W.Card.caption(self, Rect2(box.position,Vector2(start.x-box.position.x,32.)), W.distance(metres), Style.HEAD, 16)
	draw_line(start, end, Style.HEAD, 2.0, true)
	for p: Vector2 in [start, start.lerp(end, .5), end]:
		draw_line(p - Vector2.DOWN * 4, p + Vector2.DOWN * 4, Style.HEAD, 2.0, true)


func _leaders() -> void:
	for i: int in labels:
		var box: Rect2 = labels[i]
		var p := keys.pointer(i)
		var side := 1. if box.get_center().x < size.x * .5 else -1.
		var edge := box.get_center() + Vector2.RIGHT*box.size.x*.5*side
		var ink: Color = MARK if marker == book.stops[i].key else Style.HEAD if i == selected_row else Color("39625788")
		if not keys.field.has_point(p):
			var dir := keys.field.get_center().direction_to(p)
			var q := edge + Vector2.RIGHT * (7.*side)
			if Tram.obscured(q,keys.occupied):
				continue
			var n := dir.orthogonal()*4.
			draw_colored_polygon(PackedVector2Array([q-dir*3.+n,q+dir*5.,q-dir*3.-n]),ink)
			continue
		var tip := Vector2(lerpf(edge.x, p.x, 0.26), edge.y)
		draw_polyline(PackedVector2Array([edge,tip,p]),ink,1.45,true)


func _tether(p: Vector2, box: Rect2, ink: Color) -> void:
	var q := box.get_center()
	if p.distance_to(q) < box.size.x*.5:
		return
	draw_line(p,q,Style.CREAM,3.7,true)
	draw_line(p,q,ink,1.75,true)
	draw_circle(p,2.4,ink,true,-1,true)


func _badges() -> void:
	for item in keys.platforms:
		_tether(item.point,item.box,Tram.VIOLET)
	for i: int in keys.pins:
		_tether(anchors[i],keys.pins[i],MARK if marker == book.stops[i].key else Style.HEAD)
	for item in keys.platforms:
		var box: Rect2 = item.box
		Tram.station(self,box.get_center(),box.size.x*.5,item.number,item.i == selected_row,
			item.key == _hot or item.key == _focus)
	for i: int in keys.pins:
		var row: Dictionary = book.stops[i]
		var key := "pin/" + str(i)
		var pick := i == selected_row
		var box: Rect2 = keys.pins[i]
		var p := box.get_center()
		var r := box.size.x*.5
		var ferry: bool = row.key == "alder" and not keys.alder.has_area() and book.alder.is_finite() \
				and book.alder.distance_to(Site.Channel.PIER) < 18.
		var tone: Color = MARK if marker == row.key else FERRY if ferry else Style.HEAD
		var edge := Style.GOLD if pick and marker != row.key else tone
		draw_circle(p,r,edge,true,-1,true)
		draw_circle(p,r-(2.6 if pick or marker == row.key else 1.55),Style.SUN if pick else Style.CREAM,true,-1,true)
		if r >= 9.:
			Style.Icons.draw(self,"ship" if ferry else row.symbol,p,minf(19.,r*1.42),tone)
		if key == _hot or key == _focus:
			draw_arc(p,r-1.,0,TAU,26,Style.HONEY if key == _focus else Style.SEA,2.1,true)
	if keys.mooring.has_area():
		Style.Icons.draw(self,"ship",keys.mooring.get_center(),8.*magnify,Style.HEAD)
	if keys.alder.has_area():
		var berth := keys.alder.get_center()
		draw_circle(berth,9.5,FERRY,true,-1,true)
		Style.Icons.draw(self,"ship",berth,14.,Style.CREAM)
	var player := keys.player
	draw_circle(player, 8, Style.CREAM, true, -1, true)
	draw_circle(player, 6, PILOT, true, -1, true)
	draw_circle(player, 2, Style.CREAM, true, -1, true)


func _tags() -> void:
	var font := Style.face(900)
	for i: int in labels:
		var key := "tag/" + str(i)
		var row: Dictionary = book.stops[i]
		var box: Rect2 = labels[i]
		var ink := Style.tab_pill(self, box, i == selected_row, _hot == key, _focus == key)
		if row.key == marker:
			draw_circle(Vector2(box.get_center().x,box.position.y+2.),5.5,Style.CREAM,true,-1,true)
			draw_circle(Vector2(box.get_center().x,box.position.y+2.),4.,MARK,true,-1,true)
		var words: String = W.tag(row.key) if W.SYMBOLS.has(row.key) else row.title
		var room := box.grow_individual(-5.,-1.,-5.,-1.)
		if not _captions.has(words):
			_captions[words] = Book.compose(words,room,18,900,2)
		var run: Dictionary = _captions[words]
		if run.elided:
			Style.lines(self,room,words,16,ink,900,HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var height := font.get_height(run.px)
		var y: float = room.get_center().y-height*run.lines.size()*.5+font.get_ascent(run.px)
		for part: String in run.lines:
			draw_string(font,Vector2(room.position.x,roundf(y)),part,HORIZONTAL_ALIGNMENT_CENTER,room.size.x,run.px,ink)
			y += height


func _draw() -> void:
	if not book or not _roads or anchors.is_empty():
		return
	relief.paint(self, frame, magnify)
	_garden()
	_streets()
	_leaders()
	tram.draw(self,frame,whole)
	_wayfinding()
	_badges()
	_legend()
	_tags()
