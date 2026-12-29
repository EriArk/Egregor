# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sweep a single connected top skin. One contact, one far surface and
## one short-range surface per district, even for disjoint street fronts.
const K = preload("../nearshore_arch/joinery.gd")
const Survey = preload("survey.gd")
const Trim = preload("trim.gd")
const Section = Survey.Section
const Y := Vector3.UP
const FINISH := [K.STONE,K.ENAMEL,K.STONE,K.TILE,K.LEAF,K.LEAF]
var k: K
var survey: Survey
var trim: Trim
var reserved: Array[Rect2] = []
var _floor := PackedVector3Array()

func _init(kit: K, land: Survey, paint: Array) -> void:
	k = kit
	survey = land
	trim = Trim.new(k,paint)

func chain(id: String, fronts: Array) -> void:
	var lot: Array = Survey.District.LOTS[id]
	survey.focus(lot[0])
	var last: Section
	for i in fronts.size():
		var edge: Array = fronts[i]
		var rows := Survey.side(lot[0],edge[0],edge[1])
		for row: Section in rows:
			survey.cut(row,lot[1])
		if last:
			var turn := Survey.corner(last,rows[0])
			for j in range(1,turn.size()-1):
				survey.cut(turn[j],lot[1])
			_sweep(turn,false,false)
		_sweep(rows,i==0,i==fronts.size()-1)
		last = rows[-1]

# Keep one flight box per side or arc, splitting it whenever its empty
# corners would otherwise reach over a different deed or service lane.
# Narrower ground reservations follow the walk, not the enclosing box.
func _sweep(rows: Array[Section], start_cap: bool, end_cap: bool) -> void:
	var flight := Rect2()
	var walk := Rect2()
	var previous: Section
	var seal_start := start_cap
	for i in range(1,rows.size()):
		var a := rows[i-1]
		var b := rows[i]
		var box := Rect2(a.p,Vector2.ZERO).expand(b.p)
		var complete := not a.points.is_empty() and not b.points.is_empty()
		if complete:
			box = box.expand(Survey.xz(a.points[-1])).expand(Survey.xz(b.points[-1]))
		if not complete or not survey.open(box):
			if previous:
				_end(previous,false)
				previous = null
				k.seal()
				flight = Rect2()
			if walk.has_area():
				reserved.append(walk)
				walk = Rect2()
			seal_start = true
			continue
		if flight.has_area() and not survey.open(flight.merge(box)):
			k.seal()
			flight = Rect2()
		flight = flight.merge(box) if flight.has_area() else box
		if seal_start:
			_end(a,true)
			seal_start = false
		_panel(a,b)
		previous = b
		var r := Rect2(a.p,Vector2.ZERO).expand(b.p)
		for row: Section in [a,b]:
			r = r.expand(Survey.xz(row.points[6 if row.opening>.34 else 4]))
		if walk.has_area() and not survey.open(walk.merge(r)):
			reserved.append(walk)
			walk = Rect2()
		walk = walk.merge(r) if walk.has_area() else r
		if i%3 == 0:
			reserved.append(walk)
			walk = Rect2()
	if walk.has_area():
		reserved.append(walk)
	if previous and end_cap:
		_end(previous,false)
	k.seal()

func _end(row: Section, first: bool) -> void:
	k.use(K.FRAME)
	for i in 6:
		var a := row.points[i if first else i+1]
		var b := row.points[i+1 if first else i]
		k.face(a,b,b-Y*.34,a-Y*.34,k.paint.darkened(.38),K.STONE)

func _panel(left: Section, right: Section) -> void:
	k.use(K.FRAME)
	var a := left.points
	var b := right.points
	var gate := (left.opening+right.opening)*.5
	var paver := k.plaster.darkened(.019 if trim.serial%3 == 1 else 0.)
	var verge := trim.sun.lerp(trim.leaf,.32).darkened(.12)
	var tones := [paver,k.paint,trim.drain.lerp(trim.crossing,gate*.43),k.accent,trim.leaf,trim.sun]
	for i in 6:
		var p := a[i]
		var q := b[i]
		var r := b[i+1]
		var s := a[i+1]
		var finish: int = FINISH[i]
		if i >= 4 and gate>.6:
			finish = K.WOOD if trim.wood else K.STONE
		# K.face receives right-hand boundary order, then writes clockwise
		# indices. Share its diagonal exactly, including the corner fan.
		if p == q:
			k.face(p,r,s,s,tones[i],finish)
		else:
			k.face(p,q,r,s,tones[i],finish)
			_floor.append(p)
			_floor.append(r)
			_floor.append(q)
		_floor.append(p)
		_floor.append(s)
		_floor.append(r)
		if i==0 and gate>0. and p!=q:
			var base := k.sheet.pigments.size()-4
			for v in 4:
				var opening := left.opening if v==0 or v==3 else right.opening
				k.sheet.pigments[base+v] = paver.lerp(trim.crossing,opening)
		elif i >= 4:
			# Interpolate the whole mouth into the bank across columns,
			# keeping the landing on a second floor paved to its edge.
			var base := k.sheet.pigments.size()-4
			var inner := trim.leaf if i==4 else trim.sun
			var outer := trim.sun if i==4 else verge
			k.sheet.pigments[base] = inner.lerp(trim.crossing,left.opening)
			k.sheet.pigments[base+1] = inner.lerp(trim.crossing,right.opening)
			k.sheet.pigments[base+2] = outer.lerp(trim.crossing,right.opening if i==4 else right.link)
			k.sheet.pigments[base+3] = outer.lerp(trim.crossing,left.opening if i==4 else left.link)
	# Short buried return along the toe, including the outside of arcs.
	k.face(a[-1],b[-1],b[-1]-Y*.19,a[-1]-Y*.19,verge,K.STONE)
	trim.finish(left,right)

func install(parent: Node3D) -> void:
	if _floor.is_empty():
		k.root.free()
		return
	var skin := ConcavePolygonShape3D.new()
	skin.set_faces(_floor)
	var shape := CollisionShape3D.new()
	shape.name = "Pavement"
	shape.shape = skin
	k.body.add_child(shape)
	k.install(parent)
	# Godot ranges from the centre of the AABB. Keep the edge visible to
	# a walker at either end even with Scenery distance = Near (0.5).
	var detail := k.root.get_node_or_null("Fretwork") as MeshInstance3D
	if detail:
		var span := detail.get_aabb().size
		detail.visibility_range_end = Vector2(span.x,span.z).length()+25.
