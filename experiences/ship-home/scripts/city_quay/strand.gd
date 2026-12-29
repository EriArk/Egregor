# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A continuous battered wall. Each station has a submerged toe, two wet
## shelves, a dry coping and a return buried in the sampled grass slope.
const K = preload("yard.gd")
const Survey = K.Survey
const FIRST := 59.97
const PITCH := 1.12
const SPANS := 22
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const STONE := [K.WET, Color("55736e"), Color("918879"), K.GRANITE, K.LIME,
		K.DEEP, K.JADE, K.LIME, Color("c5ac8c"), Color("9e937b"), Color("637567")]
var k: K
var rail := PackedVector2Array()
var pockets: Array[PackedVector3Array] = []


func _init(kit: K) -> void:
	k = kit


func build() -> void:
	# Smooth the line in plan only. The foot of every cut still reaches
	# the real bank. The short lead-in stays east of the ferry lift.
	var marks := PackedFloat32Array()
	for i in SPANS + 1:
		var z := FIRST + i * PITCH
		var x := k.land.water(z)
		if not is_finite(x):
			x = -8.5 if marks.is_empty() else marks[-1]
		marks.append(x)
	for i in marks.size():
		var z := FIRST + i * PITCH
		var x := (marks[maxi(0, i - 1)] + 2. * marks[i] + marks[mini(SPANS, i + 1)]) * .25
		var rise := smoothstep(63.87, 70.8, z)
		var head := lerpf(-8.05, -14.34, rise)
		var lip := x + .41 + .29 * sin(.51 * (z - FIRST))
		x = clampf(lip, head, -7.85)
		if i:
			x = clampf(x, rail[-1].x - .83, rail[-1].x + .52)
		rail.append(Vector2(x, z))
	var a := _section(0)
	for i in SPANS:
		var b := _section(i + 1)
		var zone := Rect2(Survey.xz(a[0]), Vector2.ZERO).expand(Survey.xz(b[0]))
		zone = zone.expand(Survey.xz(a[-1])).expand(Survey.xz(b[-1]))
		if k.land.open(zone):
			_span(i, a, b)
		a = b


func _section(i: int) -> PackedVector3Array:
	var p := rail[i]
	# At Alder the upper coping must turn shoreward early. Fan only the
	# submerged foot and the low stone shelf out to the true waterline.
	var line := k.land.water(p.y)
	var shelf := clampf(p.x - line, 0., 3.25) * (1. - smoothstep(63.15, 67.8, p.y))
	var toe := k.land.height(p - Vector2(1.21 + shelf, 0.))
	var heel := k.land.height(p + Vector2(1.32, 0.))
	var sink := 1.12 if i == 0 or i == SPANS else .0
	var wet := minf(toe - .13, Survey.SEA - .43)
	var row := PackedVector3Array()
	for cut: Vector2 in [
			Vector2(-1.21 - shelf, wet), Vector2(-1.12 - shelf, -.851), Vector2(-.93 - shelf, -.627 - .054 * shelf),
			Vector2(-.58, -.627), Vector2(-.42, -.38), Vector2(-.34, -.321),
			Vector2(-.34, -.201), Vector2(-.26, -.133), Vector2(-.18, -.07),
			Vector2(.71, -.07), Vector2(1.02, -.13), Vector2(1.32, minf(-.35, heel - .16))]:
		row.append(Vector3(p.x + cut.x, cut.y - sink, p.y))
	return row


func _span(index: int, a: PackedVector3Array, b: PackedVector3Array) -> void:
	k.use(K.FRAME)
	for i in STONE.size():
		var tone: Color = STONE[i]
		if i in [2, 3, 8]:
			tone = tone.darkened(.028 * ((index * 3) % 4))
		k.face(a[i], b[i], b[i + 1], a[i + 1], tone, K.ENAMEL if i == 6 else K.STONE)
	# In two sheltered joints leave a short wet seam for the rush roots.
	# It follows the exposed shelf even where that shelf flares at Alder.
	if index in [4, 11]:
		var pocket := PackedVector3Array()
		for step in 3:
			var t := .23 + .27 * step
			pocket.append(a[2].lerp(b[2], t).lerp(a[3].lerp(b[3], t), .24 + .19 * (step % 2)))
		pockets.append(pocket)
	k.use(K.CARVING)
	# Inlaid inspection joints on the flat top, not on the two sinks.
	if index > 0 and index < SPANS - 1:
		var line := a[8] + Y * .008
		k.face(line, line + Z * .025, line + Z * .025 + X * .872, line + X * .872, K.GRANITE, K.STONE)
		var origin := a[8] + Y * .012 + X * .126
		var to := b[8] + Y * .012 + X * .126
		k.face(origin, to, to + X * .075, origin + X * .075, K.BRASS, K.METAL)
	k.end_piece()


func yaw(i: int) -> float:
	var delta := rail[i + 1] - rail[i - 1]
	return atan2(delta.x, delta.y)
