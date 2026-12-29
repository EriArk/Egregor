# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Foot blocks grow out of the measured apron, with smaller fragments
## below the same fractures. All rings are closed solids in the sector.
const Survey = preload("survey.gd")
const Faces = preload("faces.gd")
const Strata = preload("strata.gd")
const SIDES := 6
const LARGE := 4
const SMALL := 4

static func _block(survey: Survey, bed: Survey.Bed, row: Survey.Station, cut: Strata.Cut,
		sector: Faces, blocks: Array[AABB], plots: Array[Rect2], piece: int,
		side: float, slot: int, small: bool) -> bool:
	var key := slot+LARGE if small else slot
	var g := Survey.grain(bed.seed,key,72)
	var h := Survey.grain(bed.seed,key,73)
	var origin_g := Survey.grain(bed.seed,slot,72)
	var origin_h := Survey.grain(bed.seed,slot,73)
	var r := row.width*(.41+.083*origin_g)
	var place := row.p+bed.face*(side*row.width*(1.025+.068*origin_h))
	if small:
		var break_axis := bed.strike.rotated(.41*origin_h+.18*origin_g)
		place += break_axis*r*(.69 if h > 0. else -.61)
		place += break_axis.orthogonal()*(-side*r*(.72+.11*g))
		r *= .39+.108*h
	var ground := survey.height(place)
	if not is_finite(ground) or ground <= Survey.SEA+.34:
		return false
	var axis := bed.strike.rotated(.41*h+.18*g)
	var cross_axis := Vector2(-axis.y,axis.x)
	var lift := r*(.98+.28*h) if small else r*(1.25+.37*h)
	var span := 1.22+.18*h
	var depth := .82+.105*g
	var skew := (cross_axis*.135*g+axis*.174*h)*r
	var offsets := PackedVector2Array()
	var slopes := PackedFloat32Array()
	var bottom := ground-.42
	# Check the widest contour, rejecting a detached block at a washout.
	for j in SIDES:
		var a := j*TAU/SIDES+.33*g+.065*Survey.grain(bed.seed,key,81+j)
		var offset := (axis*cos(a)*span+cross_axis*sin(a)*depth)*r
		offset *= 1.+.096*Survey.grain(bed.seed,key,92+j)
		var datum := survey.height(place+offset)
		if not is_finite(datum) or datum < Survey.SEA or absf(datum-ground) > 1.34*r:
			return false
		bottom = minf(bottom,datum-.38)
		slopes.append(clampf((datum-ground)*.58,-r*.33,r*.33))
		offsets.append(offset)
	var p := PackedVector3Array()
	var box := blocks[piece]
	for ring in 3:
		for j in SIDES:
			var delta := offsets[j]
			var altitude := bottom-.19*r
			if ring == 1:
				altitude = ground+lift*(.49+.12*Survey.grain(bed.seed,key,112+j))+slopes[j]
			elif ring == 2:
				delta = delta*(.58+.084*g)+skew
				altitude = ground+lift+.18*delta.dot(axis)*g-.14*delta.dot(cross_axis)
			else:
				delta *= .94
			var xz := place+delta
			var point := Vector3(xz.x,altitude,xz.y)
			p.append(point)
			box = box.expand(point)
	var plot := Rect2(box.position.x,box.position.z,box.size.x,box.size.z).grow(.72)
	if maxf(box.size.x,box.size.z) >= 68. or not survey.clear(plot.grow(3.1)):
		return false
	# Expand only the owning flight block. A veto drops this fragment
	# without losing its parent bed or reserving an empty new corridor.
	blocks[piece] = box
	plots[piece] = plot
	var sheet := sector.detail if small else sector.shell
	var base := sheet.points.size()
	var stone := cut.stone.lerp(Color("a09a85").srgb_to_linear(),.24+.13*h)
	for ring in 3:
		for j in SIDES:
			var edge := offsets[(j+1)%SIDES]-offsets[(j+SIDES-1)%SIDES]
			var normal := Vector3(edge.y,0.,-edge.x).normalized()
			var upward := .09 if ring == 0 else .41 if ring == 1 else 1.86
			var tone := .71 if ring == 0 else .94 if ring == 1 else 1.055
			var tint := stone*(tone+.077*g+.046*Survey.grain(bed.seed,key,121+j))
			tint.a = .62+.17*h
			sheet.points.append(p[ring*SIDES+j])
			sheet.normals.append((normal+Vector3.UP*upward).normalized())
			sheet.pigment.append(tint)
			sheet.marks.append(Vector2(.82+.085*ring,.58-.13*ring+.12*h))
	for j in SIDES:
		for ring in 2:
			var left := base+ring*SIDES+j
			var right := base+ring*SIDES+(j+1)%SIDES
			sheet.triangle(left,right,right+SIDES)
			sheet.triangle(left,right+SIDES,left+SIDES)
	var top := base+2*SIDES
	for j in range(1,SIDES-1):
		sheet.triangle(base,base+j+1,base+j)
		sheet.triangle(top,top+j,top+j+1)
	return true

static func scatter(survey: Survey, bed: Survey.Bed, rows: Array[Survey.Station],
		cuts: Array[Strata.Cut], sector: Faces, blocks: Array[AABB], plots: Array[Rect2]) -> void:
	if bed.kind in [Survey.SPUR,Survey.FIN]:
		return
	var sea := bed.kind == Survey.TIDAL
	var count := 2 if sea else LARGE
	var chips := 2 if sea else SMALL
	for slot in count:
		var fraction := (.59+slot+.24*Survey.grain(bed.seed,slot,134))/count
		var i := clampi(roundi(bed.bays*fraction),2,bed.bays-2)
		var side := -1. if sea or slot == bed.seed%count else 1.
		var piece := mini(bed.pieces-1,floori(rows[i].along*bed.pieces))
		if _block(survey,bed,rows[i],cuts[i],sector,blocks,plots,piece,side,slot,false) and slot < chips:
			_block(survey,bed,rows[i],cuts[i],sector,blocks,plots,piece,side,slot,true)
