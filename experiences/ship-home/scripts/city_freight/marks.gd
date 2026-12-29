# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Enamel inlay. The same digits are readable on the lintel, the high roof,
## the map sockets and the receiver even without colour or a loaded font.
const K = preload("../nearshore_arch/joinery.gd")
const FRONT := Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)
const FACE := Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
const MASK := [0x3f,0x06,0x5b,0x4f,0x66]
const MID := [Vector2(0,1),Vector2(.5,.5),Vector2(.5,-.5),Vector2(0,-1),
		Vector2(-.5,-.5),Vector2(-.5,.5),Vector2.ZERO]

static func number(k: K, value: int, at: Vector3, size: float, axes: Basis, dye: Color,
		finish := K.LIT, leading := true) -> void:
	for m in range(0 if leading else 1,2):
		var origin := at + axes.x*((m-.5)*1.67*size if leading else 0.)
		var strokes: int = MASK[0 if m == 0 else value]
		for i in MID.size():
			if (strokes & (1<<i)) == 0:
				continue
			var v: Vector2 = MID[i]
			var bar := Vector3(.91,.226,.09) if i%3 == 0 else Vector3(.226,.813,.09)
			k.box(origin+(axes.x*v.x+axes.y*v.y)*size,bar*size,dye,finish,axes)

static func bolt(k: K, at: Vector3, w: float, colour: Color) -> void:
	var p := at+Vector3(.25,.82,0)*w
	var q := at+Vector3(-.31,-.03,0)*w
	var r := at+Vector3(.31,.03,0)*w
	var t := at-Vector3(.28,.82,0)*w
	k.beam(p,q,.22*w,.06*w,colour,K.LIT)
	k.beam(q,r,.22*w,.06*w,colour,K.LIT)
	k.beam(r,t,.22*w,.06*w,colour,K.LIT)
