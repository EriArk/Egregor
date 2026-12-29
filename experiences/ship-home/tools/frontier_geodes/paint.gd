# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Bake the tiny tile in a STAGED ship project with --headless --script
## /absolute/path/to/paint.gd and copy oxides.res back. Only the Image ships.
## Four seamless data channels: pigment pools, dry brush, joints, slate chips.
const SIZE := 256
const OUT := "res://assets/frontier/geodes/oxides.res"
var dyes := PackedFloat32Array()


func dye(x: int, y: int, w: int, h: int) -> float:
	return dyes[posmod(y, h) * SIZE + posmod(x, w)]


func paint(p: Vector2, w: int, h: int) -> float:
	var a := p * Vector2(w, h)
	var k := Vector2i(a.floor())
	var f := a - a.floor()
	f = f * f * (Vector2.ONE * 3. - 2. * f)
	return lerpf(lerpf(dye(k.x, k.y, w, h), dye(k.x + 1, k.y, w, h), f.x),
			lerpf(dye(k.x, k.y + 1, w, h), dye(k.x + 1, k.y + 1, w, h), f.x), f.y)


func chips(p: Vector2) -> Vector2:
	var a := p * Vector2(11., 16.)
	var k := Vector2i(a.floor())
	var first := INF
	var second := INF
	var streak := .0
	for j in range(k.y - 1, k.y + 2):
		for i in range(k.x - 1, k.x + 2):
			var offset := Vector2(dye(i, j, 11, 16), dye(j, i, 16, 11))
			var v := a - Vector2(i + .1, j + .1) - .8 * offset
			var d := v.length_squared()
			if d < first:
				second = first
				first = d
				streak = offset.y * .78 + .11 + .31 * v.y
			elif d < second:
				second = d
	return Vector2((sqrt(second) - sqrt(first)) * 1.23, streak)


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 948263
	for i in SIZE * SIZE:
		dyes.append(rng.randf())
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x, y) / SIZE
			var wash := .48 * paint(p, 6, 6) + .31 * paint(p, 13, 12)
			wash += .14 * paint(p, 23, 31) + .07 * paint(p, 64, 59)
			p += Vector2(.022, -.032) * wash
			var brush := .51 * paint(p, 14, 67) + .27 * paint(p, 18, 156)
			brush += .15 * paint(p, 63, 128) + .07 * rng.randf()
			var stone := chips(p + Vector2(.008, .004) * brush)
			image.set_pixel(x, y, Color(.5 + (wash - .5) * 1.45, .5 + (brush - .5) * 1.42,
					stone.x, stone.y).clamp())
	image.generate_mipmaps()
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var result := ResourceSaver.save(image, OUT)
	print("Geode paint ", OUT, " ", error_string(result))
	quit(int(result != OK))
