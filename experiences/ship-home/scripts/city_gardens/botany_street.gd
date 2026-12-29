# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Public drawing calls for the north boulevard and winter gardens.
## Preserve root, yaw, leader, terminal buds and the existing Joinery frame.
const Wood = preload("street_wood.gd")
const Crown = preload("street_crown.gd")
const Beds = preload("street_beds.gd")
const K = Wood.K
const Y := Vector3.UP


static func tree(k: K, p: Vector3, height: float, yaw: float, bloom: Color) -> void:
	var lean := Wood.direction(yaw)
	var phase := yaw + .23 * p.x + .17 * p.z
	var bend := p + (Y * .354 + lean * .024) * height
	var shoulder := p + (Y * .58 - lean * .026) * height
	var leader := p + (Y * .804 + lean * .046) * height
	var bark := Color("81513c").lerp(Color("a07049"), .31 + .23 * cos(phase))
	var axes := PackedVector3Array()
	var forks := PackedVector3Array()
	var elbows := PackedVector3Array()
	var tips := PackedVector3Array()
	for i in 3:
		var a := yaw + i * 2.14 + .17 * sin(phase + 4.3 * i)
		var ray := Wood.direction(a)
		var fork := bend.lerp(shoulder, .11 + .32 * i)
		axes.append(ray)
		forks.append(fork)
		elbows.append(fork + (ray * .117 + Y * .091 + Y.cross(ray) * .025) * height)
		tips.append(p + (ray * (.207 - .019 * i) + Y * (.552 + i * .087)) * height)
	Wood.new(k).grow(p, height, phase, bark, lean, leader, axes, forks, elbows, tips)
	Crown.new(k).grow(p, height, phase, lean, leader, axes, elbows, tips, bark, bloom)


static func underplant(k: K, p: Vector3, size: float, angle: float, dye: Color, count := 7,
		flower := Color.TRANSPARENT) -> void:
	var bed := Beds.new(k)
	if count == 5:
		bed.verge(p, size, angle, dye, flower)
	else:
		bed.tuft(p, size, angle, dye, count)
