# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Staged Godot --headless --script res://tools/pools/bake.gd -- /output/directory
const Shelf = preload("shelf.gd")
const RADII := [.21,.36,.47,.56,.66,.72,.78,.84,.897,.924,.968,1.]
const SLICES := 44

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Expected existing output directory")
		quit(2)
		return
	for id: String in Shelf.Paint.PIGMENT:
		var kit := Shelf.new()
		kit.cut(id)
		if not kit.save(args[0],id):
			quit(1)
			return
	quit(int(not film().save(args[0],"film")))

# A single continuous sheet. The inner disk supports a still, unwarped
# centre. Leave room on the inland edge for the local tongue of wash.
func film() -> Shelf:
	var kit := Shelf.new()
	kit.points.append(Vector3.ZERO)
	kit.uv.append(Vector2.ZERO)
	for i in RADII.size():
		var r: float = RADII[i]
		for j in SLICES:
			var a := TAU*j/SLICES
			var d := Vector2.from_angle(a)
			var swell := 1.+.031*sin(3.*a+.7)+.017*cos(7.*a)
			var p := d*r*Vector2(1.208,.643)*swell
			p.y += .388*r*pow(maxf(.0,d.y),2.)
			kit.points.append(Vector3(p.x,0,p.y))
			kit.uv.append(Vector2(r,0))
			var k := 1+i*SLICES+j
			var m := 1+i*SLICES+(j+1)%SLICES
			if i==0:
				kit.tri(0,k,m)
			else:
				kit.quad(k-SLICES,k,m,m-SLICES)
	return kit
