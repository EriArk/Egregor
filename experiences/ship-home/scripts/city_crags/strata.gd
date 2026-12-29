# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Closed sections of a bed. From the buried toe up the sunward apron,
## across a rolled crown and down to the independently measured heel.
const Survey = preload("survey.gd")
const SIDES := 16
const SPLITS := {2:16, 4:18, 6:20, 12:22}
const CAP := [
	0,1,15, 1,14,15, 1,2,14, 2,3,14, 3,13,14, 3,4,13, 4,5,13,
	5,6,13, 6,7,13, 7,12,13, 7,8,12, 8,9,12, 9,11,12, 9,10,11
]

class Cut:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var wear := PackedVector2Array()
	var normals := PackedVector3Array()
	var stone: Color

	func corner(p: Vector3, value: float, shelter: float, damp: float, growth: float) -> void:
		points.append(p)
		var color := stone*value
		color.a = clampf(growth,0.,1.)
		colors.append(color)
		wear.append(Vector2(clampf(shelter,.8,1.),clampf(damp,0.,1.)))

# Shear parallel section planes around their buried roots. Even across
# a ravine the projection of one plane cannot overtake the next.
static func _rake(bed: Survey.Bed, rows: Array[Survey.Station]) -> Vector2:
	var slope := .064+.03*Survey.grain(bed.seed,0,11)
	for i in bed.bays:
		var a := rows[i]
		var b := rows[i+1]
		var step := (b.p-a.p).dot(bed.strike)
		slope = minf(slope,.28*step/maxf(.01,absf(b.bottom-a.bottom)))
	return bed.strike*(slope if bed.seed%2 == 0 else -slope)

static func _point(row: Survey.Station, across: Vector2, lean: Vector2, w: float, y: float) -> Vector3:
	var p := row.p+across*w+lean*(y-row.bottom)
	return Vector3(p.x,y,p.y)

# A single pocket can daylight into a short canopy. Its neighbours
# progressively lose the notch, leaving a battered, solid shoulder.
static func _section(bed: Survey.Bed, row: Survey.Station, i: int, lean: Vector2) -> Cut:
	var cut := Cut.new()
	var u := row.along
	var tide := bed.kind == Survey.TIDAL
	var rib := bed.kind in [Survey.SPUR,Survey.FIN]
	var phase := float(bed.seed)
	var rise := row.height
	var top := row.foot+rise
	var fall := top-row.rear
	var drift := sin(phase*1.19+u*5.7)
	var wave := sin(12.3*u+.78*phase)
	var joint := .76*row.cut+.24*maxf(0.,wave)
	var roll := .104*drift+.044*row.joint-.12*joint
	var shift := .041*wave+.031*row.grain
	var pocket := .46+.15*Survey.grain(bed.seed,4,23)
	var span := .093+.032*(1.+Survey.grain(bed.seed,2,11))
	var hollow := 1.-smoothstep(.024,span,absf(u-pocket))
	if rib:
		hollow = 0.
	elif tide:
		hollow = maxf(hollow,.79*smoothstep(-.28,.91,wave))
	# The waterline scallop stays level, while inland shelves dip along
	# their own mineral plane. Upper and lower changes of slope are offset.
	var cut_level := .466+.061*drift+.027*row.joint
	if tide:
		cut_level = clampf((Survey.SEA+.51+.14*wave-row.foot)/rise,.084,.43)
	var sill := row.foot+rise*cut_level
	var upper := top-sill
	var bench := .60+.11*wave-.048*row.grain
	var footstep := lerpf(row.foot,sill,bench)
	var ridge := lerpf(sill,top,.48+.076*wave+.042*row.joint)
	var lip := sill+upper*lerpf(.227,.049,hollow)
	var crown := top-upper*(.077+.031*wave)
	var swing := .068*sin(u*9.1+phase)+shift
	var across := bed.face*row.width
	var forward := .63+swing-.19*hollow-.07*joint
	var jaw := .57+swing+.18*hollow-.042*joint
	var rear := -.80+.076*wave+.037*row.grain
	var shoulder := -.58+roll*.62-.06*row.grain
	var back_knee := row.rear+fall*cut_level*bench
	var back_slope := lerpf(row.rear,top,(ridge-row.foot)/rise)
	var back_crown := lerpf(row.rear,top,(crown-row.foot)/rise)
	var points := PackedVector3Array([
		_point(row,across,lean,1.,row.bottom),
		_point(row,across,lean,1.065+.047*row.grain,row.foot),
		_point(row,across,lean,.97+.07*wave,lerpf(row.foot,footstep,.43+shift)),
		_point(row,across,lean,.85+swing,footstep),
		_point(row,across,lean,.70+swing-.11*hollow,lerpf(footstep,sill,.35+.18*drift)),
		_point(row,across,lean,forward,sill),
		_point(row,across,lean,jaw,lip),
		_point(row,across,lean,.52+roll+.094*hollow,ridge),
		_point(row,across,lean,.41+roll+.048*wave,lerpf(ridge,crown,.61+shift)),
		_point(row,across,lean,.225+roll,crown),
		_point(row,across,lean,-.084+roll,top),
		_point(row,across,lean,-.376+roll,back_crown),
		_point(row,across,lean,shoulder,back_slope),
		_point(row,across,lean,rear,back_knee),
		_point(row,across,lean,-.99+.055*row.joint,row.rear),
		_point(row,across,lean,-.96,row.bottom)
	])
	# Pigment follows broad changes of rock rather than perimeter indices.
	# Sheltered moisture is localised in the broken joint and lower apron.
	var warmth := clampf(.47+.24*Survey.grain(bed.seed,1,31)+.15*drift+.065*wave,.08,.9)
	var color := Color("8793a0").lerp(Color("d5b38c"),warmth)
	if tide:
		color = color.lerp(Color("799294"),.39)
	elif bed.kind == Survey.BENCH:
		color = color.lerp(Color("bd936f"),.25)
	cut.stone = color.srgb_to_linear()
	for k in SIDES:
		var height := clampf((points[k].y-row.foot)/rise,0.,1.)
		var speck := Survey.grain(bed.seed,i,52+k)
		var rain := 1.-smoothstep(.04,.26,absf(u-.45-.17*drift+.115*height))
		var wet := .12+.52*joint+.27*rain+.12*speck
		var shelter := .99-.085*joint-.045*(1.-height)
		if k in [4,5]:
			wet += .3*hollow
			shelter -= .11*hollow
		var value := .91+.14*height+.041*speck+.039*wave-.05*joint
		var growth := .36+.46*wet+.19*drift+.17*(1.-height)
		cut.corner(points[k],value,shelter,wet,growth)
	_chips(cut,bed,row,i,drift)
	return cut

# The near face replaces a chord with three connected pieces. A tapered
# chip has both shoulders on the same chord at either end of the bed.
static func _chips(cut: Cut, bed: Survey.Bed, row: Survey.Station, i: int, drift: float) -> void:
	for j: int in SPLITS:
		var a := cut.points[j]
		var b := cut.points[j+1]
		var grain := Survey.grain(bed.seed,i,17+j)
		var scar := smoothstep(-.33,.83,grain+.27*drift+.34*row.cut)
		var part := .32+.13*grain+.063*drift
		var bite := minf(.49,minf(row.width*.089,a.distance_to(b)*.185))
		var direction := Vector3(bed.face.x,0.,bed.face.y)*(-1. if j == 12 else 1.)
		for side in 2:
			var amount := part if side == 0 else part+.21+.072*row.joint
			var offset := -bite*scar if side == 0 else bite*(.17+.38*(1.-scar))
			if i == 0 or i == bed.bays:
				amount = float(side)
				offset = 0.
			var p := a.lerp(b,amount)+direction*offset
			if i == 0 or i == bed.bays:
				p = a if side == 0 else b
			var base := cut.colors[j].lerp(cut.colors[j+1],amount)
			var mark := cut.wear[j].lerp(cut.wear[j+1],amount)
			var pit := scar if side == 0 and offset != 0. else 0.
			base *= 1.-.073*pit
			base.a = minf(1.,base.a+.21*pit)
			cut.points.append(p)
			cut.colors.append(base)
			cut.wear.append(Vector2(mark.x-.068*pit,minf(1.,mark.y+.34*pit)))

# Longitudinal tangents are shared by both LODs. Preserve the chisel
# planes at sharp changes, but let the light turn around a broad shoulder.
static func _normals(cuts: Array[Cut]) -> void:
	for i in cuts.size():
		var cut := cuts[i]
		var before := cuts[maxi(0,i-1)]
		var after := cuts[mini(i+1,cuts.size()-1)]
		var p := cut.points
		for k in SIDES:
			var run := after.points[k]-before.points[k]
			var edge := (p[k]-p[(k+SIDES-1)%SIDES]).normalized()+(p[(k+1)%SIDES]-p[k]).normalized()
			cut.normals.append(run.cross(edge).normalized())
		for k: int in SPLITS:
			var a := cut.normals[k]
			var b := cut.normals[k+1]
			var cap := i == 0 or i == cuts.size()-1
			cut.normals.append(a if cap else a.lerp(b,.36).normalized())
			cut.normals.append(b if cap else a.lerp(b,.62).normalized())

static func carve(survey: Survey, bed: Survey.Bed, rows: Array[Survey.Station]) -> Array[Cut]:
	var cuts: Array[Cut] = []
	survey.embed(bed,rows,Vector2.ZERO)
	var lean := _rake(bed,rows)
	for i in rows.size():
		cuts.append(_section(bed,rows[i],i,lean))
	_normals(cuts)
	return cuts
