# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sun on overlapping leaves, shared by all opaque fruiting crowns. Paint
## both sides of the seam, then average the small marks away at distance.
const SIDE := 128
static var _map: ImageTexture


static func tile() -> ImageTexture:
	if _map: return _map
	var pixels := PackedByteArray()
	pixels.resize(SIDE * SIDE)
	pixels.fill(96)
	var garden := RandomNumberGenerator.new()
	garden.seed = 608375
	for i in 43:
		var centre := Vector2(garden.randf(), garden.randf()) * SIDE
		var spin := garden.randf() * TAU
		var light := garden.randf_range(122.,185.)
		for j in 3:
			var axis := Vector2.from_angle(spin + (j-1) * 1.13)
			var span := garden.randf_range(6.1,12.8)
			_petals(pixels, centre + axis * span * .61, axis, span, light + 9. * (j-1))
	var im := Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_R8,pixels)
	im.generate_mipmaps()
	_map = ImageTexture.create_from_image(im)
	return _map


static func _petals(data: PackedByteArray, at: Vector2, axis: Vector2, length: float, light: float) -> void:
	var crosswise := axis.orthogonal()
	var range_x := absi(ceili((absf(axis.x) + .58 * absf(axis.y)) * length))
	var range_y := absi(ceili((absf(axis.y) + .58 * absf(axis.x)) * length))
	var u := axis / length
	var v := crosswise / (.52 * length)
	for y in range(floori(at.y) - range_y, ceili(at.y) + range_y):
		for x in range(floori(at.x) - range_x, ceili(at.x) + range_x):
			var ray := Vector2(x, y) - at
			var tip := ray.dot(u)
			var wing := ray.dot(v)
			var mask := tip * tip + wing * wing * (1. + .9 * absf(tip))
			if mask > 1.: continue
			var address := (y & (SIDE-1))*SIDE + (x & (SIDE-1))
			var tone := light + 31. * tip + 16. * wing - 27. * mask
			data[address] = roundi(lerpf(data[address], tone, 1. - smoothstep(.76,1.,mask)))
