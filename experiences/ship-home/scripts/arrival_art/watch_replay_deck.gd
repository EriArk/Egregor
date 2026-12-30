# SPDX-License-Identifier: GPL-3.0-or-later
extends "../slipway_art/bench.gd"
## Threshold's landing drum, shared by the berth and the menu shore.
## One opaque sheet. The cylinder's centre, walking plane and underside
## are still at 0, +.20 and -.20 metres respectively.
const TOP := .20
const SLOT := -.020
# The walk's two lifting eyes reach 26 mm above its paving at r = 8.48.
const GUIDE := -.007
const RUBBER := Color("192933")
const ALLOY := Color("acb6ae")
const PLATES := [Color("718589"), Color("809292"), Color("687d84"), Color("889490")]
var _rim := PackedVector3Array()

func _init() -> void:
	super(0)

func fit(deck: MeshInstance3D, shade_at := Vector2.ZERO, shade_strength := 0.) -> void:
	for p: Vector2 in _circle(64):
		_rim.append(Vector3(p.x, 0., p.y))
	place(Y * TOP)
	_table()
	_race()
	_collar()
	if shade_strength > 0.:
		_penumbra(shade_at, shade_strength)
	deck.mesh = sheet.mesh()
	deck.material_override = Finish.shared()
	root.free()

# Fractions subdivide the original 64 cylinder chords. The glass, paint
# and changes of metal meet edge to edge, without stacked decal planes.
func _ray(t: float) -> Vector3:
	var i := floori(t)
	return _rim[posmod(i, 64)].lerp(_rim[posmod(i + 1, 64)], t - i)

func _band(inner: float, outer: float, dye: Color, finish: int,
		start := 0., end := 64., low := 0., high := 0.) -> void:
	var a := _ray(start)
	while start < end - .00001:
		start = minf(floorf(start) + 1., end)
		var b := _ray(start)
		face(b * outer + Y * high, a * outer + Y * high,
				a * inner + Y * low, b * inner + Y * low, dye, finish)
		a = b

func _table() -> void:
	# Flush spindle cap, split bronze bearing and eight keeper blocks.
	_band(0., .57, JADE, ENAMEL)
	_band(.57, .68, CU, METAL)
	_band(.68, 1.14, TAR, ENAMEL)
	_band(1.14, 1.28, ALLOY, METAL, 0., 64., 0., SLOT)
	_band(1.28, 1.76, RUBBER, ENAMEL, 0., 64., SLOT, SLOT)
	_band(1.76, 1.89, CU, METAL, 0., 64., SLOT, 0.)
	for i in 8:
		place(Y * TOP, -TAU * i / 8.)
		pad(Vector3(1.52, -.014, 0.), Vector3(.34, .028, .78), .08, STEEL, METAL)
	place(Y * TOP)
	# Break the joints between the two courses of replaceable plates.
	# The wide ivory keys line up in pairs on the two principal axes.
	var first := sheet.vertices.size()
	age = .71
	for i in 8:
		var t := i * 8.
		var dye: Color = PLATES[(i * 3) % 4]
		_band(1.89, 4.19, RUBBER, ENAMEL, t, t + .22)
		_band(1.89, 4.19, dye, ENAMEL, t + .22, t + 8.)
		_band(4.28, 6.51, RUBBER, ENAMEL, t - 4., t - 3.83)
		var plate: Color = PLATES[(i + 1) % 4]
		if i % 2 == 0:
			_band(4.28, 6.51, plate, ENAMEL, t - 3.83, t - 3.15)
			_band(4.28, 6.51, SAIL, ENAMEL, t - 3.15, t - 2.73)
			_band(4.28, 6.51, plate, ENAMEL, t - 2.73, t + 2.73)
			_band(4.28, 6.51, SAIL, ENAMEL, t + 2.73, t + 3.15)
			_band(4.28, 6.51, plate, ENAMEL, t + 3.15, t + 4.)
		else:
			_band(4.28, 6.51, plate, ENAMEL, t - 3.83, t + 4.)
	_band(4.19, 4.28, TAR, ENAMEL)
	# Roll the grain along the approach, not around each polygon. The
	# port shoulder sees foot traffic beside the deployed cargo ramp.
	for i in range(first, sheet.vertices.size()):
		var p := sheet.vertices[i]
		sheet.grain[i] = Vector2(p.x * .73, p.z * .38)
		var wear := smoothstep(.3, 4.7, p.z) * (1. - smoothstep(.3, 1.56, absf(p.x + 2.83)))
		sheet.pigments[i] = sheet.pigments[i].lerp(ALLOY, wear * .29)
		sheet.codes[i].y += wear * .24

func _race() -> void:
	# Rubbed shoulders flank the working gap. Its floor stays above the
	# boarding walk which runs 38 mm below the face at the south chord.
	age = .86
	for i in 8:
		var t := i * 8.
		_band(6.51, 6.89, LEMON, ENAMEL, t - 1.17, t + 1.17)
		_band(6.51, 6.89, JADE, ENAMEL, t + 1.17, t + 6.83)
		_band(6.89, 7.02, STEEL if i % 3 else ALLOY, METAL, t, t + 8., 0., SLOT)
	_band(7.02, 7.27, RUBBER, ENAMEL, 0., 64., SLOT, SLOT)
	_band(7.27, 7.37, CU, METAL, 0., 64., SLOT, 0.)
	_band(7.37, 7.61, TAR, ENAMEL)
	# Same twenty approach lights at 7.7 m, now let into the fixed ring.
	for i in 20:
		var t := 3.2 * i
		_band(7.61, 7.79, Color("ffca71"), LIT, t, t + 3.2 * .72)
		_band(7.61, 7.79, TAR, ENAMEL, t + 3.2 * .72, t + 3.2)
	_band(7.79, 8.07, TAR, ENAMEL)

func _collar() -> void:
	# Bronze dogs between pairs of cheeks in the outer guide channel.
	age = .58
	_band(8.07, 8.15, STEEL, METAL, 0., 64., 0., GUIDE)
	for i in 8:
		var t := 8. * i
		_band(8.15, 8.79, RUBBER, ENAMEL, t + 3., t + 5., GUIDE, GUIDE)
		_band(8.15, 8.79, JADE if i % 2 else PATINA, ENAMEL, t + 5., t + 11., GUIDE, GUIDE)
		place(Y * TOP, -TAU * (t + 4.) / 64.)
		pad(Vector3(8.46, -.014, 0.), Vector3(.4, .028, .77), .07, CU, METAL)
		for s: float in SIDES:
			pad(Vector3(8.46, -.014, s * .57), Vector3(.52, .028, .26), .046, ALLOY, METAL)
		place(Y * TOP)
	_band(8.79, 8.9, STEEL, METAL, 0., 64., GUIDE, 0.)
	_band(8.9, 9., CU, METAL, 0., 64., 0., -.014)
	_band(9., 9., JADE, ENAMEL, 0., 64., -.014, -.22)
	_band(9., 8.94, RUBBER, ENAMEL, 0., 64., -.22, -.28)
	_band(8.94, 9., STEEL, METAL, 0., 64., -.28, -.32)
	_band(9., 9., TAR, ENAMEL, 0., 64., -.32, -.4)
	for i in 64:
		var edge := _rim[(i + 1) % 64] * 9. - Y * .4
		face(-Y * .4, _rim[i] * 9. - Y * .4, edge, edge, TAR, ENAMEL)

# Only the replay has a permanently occupied berth and a fixed sun.
# Bake the broad belt and the lower bay into this copy's vertex colours.
# Never darken a live empty berth, the glass or a shared material.
func _penumbra(center: Vector2, strength: float) -> void:
	for i in sheet.vertices.size():
		var v := sheet.vertices[i]
		if v.y < TOP + SLOT - .001 or sheet.codes[i].x == LIT:
			continue
		var p := Vector2(v.x, v.z)
		var belt := (p - center) / Vector2(1., 1.025)
		var bay := (p - center * .54 - Vector2(0., 3.5)) / Vector2(1., 1.43)
		var shade := .24 * (1. - smoothstep(4.26, 7.82, belt.length()))
		shade += .09 * (1. - smoothstep(1.22, 3.13, bay.length()))
		sheet.pigments[i] = sheet.pigments[i].darkened(strength * shade)
