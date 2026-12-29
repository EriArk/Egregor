# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small, open, double-sided botanical forms. The two UV channels keep the
## painted sRGB values and hinge weights independent of renderer colour space.
const O := Vector3.ZERO
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const STEM := Color("235951")
const DARK := Color("102d41")
const JADE := Color("2cb794")
const LIME := Color("9cef73")
const MINT := Color("aaffd5")
const SUN := Color("ffca47")
const ICE := Color("effffc")
const GOLD := Color("f49531")
const ROSE := Color("f55f83")
const SKY := Color("61ecfa")
const VIOLET := Color("8655d9")
var pos := PackedVector3Array()
var dye := PackedVector2Array()
var detail := PackedVector2Array()
var index := PackedInt32Array()


func mesh(title: String) -> ArrayMesh:
	var streams := []
	streams.resize(Mesh.ARRAY_MAX)
	streams[Mesh.ARRAY_VERTEX] = pos
	streams[Mesh.ARRAY_TEX_UV] = dye
	streams[Mesh.ARRAY_TEX_UV2] = detail
	streams[Mesh.ARRAY_INDEX] = index
	var result := ArrayMesh.new()
	result.resource_name = title.capitalize()
	result.resource_scene_unique_id = "Aquifer_" + title
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, streams)
	return result


func point(p: Vector3, ink: Color, glow := .0) -> int:
	pos.append(p)
	dye.append(Vector2(ink.r, ink.g))
	detail.append(Vector2(ink.b, glow))
	return pos.size() - 1


func tri(a: int, b: int, c: int) -> void:
	index.append(a)
	index.append(b)
	index.append(c)


func quad(a: int, b: int, c: int, d: int) -> void:
	tri(a, b, c)
	tri(c, d, a)


func ray(a: float) -> Vector3:
	return Vector3(cos(a), 0., sin(a))


func join(n: int) -> void:
	var start := pos.size() - n * 2
	for i in n:
		var a := start + i
		var b := start + (i + 1) % n
		quad(a, b, b+n, a+n)


func cap(p: Vector3, n: int, ink: Color, glow := .0) -> void:
	var c := point(p, ink, glow)
	for i in n:
		tri(c-n+i, c-n+(i+1)%n, c)


func ring(p: Vector3, ex: Vector3, ez: Vector3, n: int, ink: Color, glow := .0,
		join_last := false, lobes := .0) -> void:
	for i in n:
		var v := ray(TAU*i/n)
		var d := float(i % 2)
		var edge := ex*v.x + ez*v.z
		point(p + edge*(1.-.19*d*lobes) - Y*(edge.length()*.19*d*lobes),
				ink.darkened(d*.13), glow)
	if join_last:
		join(n)


func bead(p: Vector3, r: float, h: float, ink: Color, glow := .0, n := 5) -> void:
	ring(p, X*r, Z*r, n, ink, glow)
	var base := pos.size()-n
	var low := point(p-Y*h, ink.darkened(.33), glow*.7)
	var high := point(p+Y*h, ink.lightened(.37), glow)
	for j in n:
		tri(base+j, base+(j+1)%n, low)
		tri(base+j, high, base+(j+1)%n)


func stalk(p: Vector3, mid: Vector3, q: Vector3, radius: float, ink: Color,
		tip: Color, glow := .0, n := 5) -> void:
	var along := (q-p).normalized()
	var w := along.cross(X if absf(along.x) < .9 else Z).normalized() * radius
	var side := along.cross(w)
	ring(p, w, side, n, ink.darkened(.36))
	ring(mid, w*.76, side*.76, n, ink, glow*.19, true)
	ring(q, w*.53, side*.53, n, tip, glow, true)


# A tapered leaf with a raised midrib, a broad shoulder and two rolled edges.
# The two triangles near the stem roll into four at the widest part.
func blade(a: Vector3, b: Vector3, c: Vector3, edge: Vector3, tint: Color,
		bud: Color, glow := .0, hinge := .0) -> void:
	var r := pos.size()
	var side := edge.cross(c-a).normalized() * edge.length() * .32
	if side.y < 0.:
		side = -side
	point(a, tint.darkened(.4), hinge)
	point(b-edge, tint, hinge+glow*.34)
	point(b+side, tint.lerp(bud,.62), hinge+glow*.59)
	point(b+edge, tint.darkened(.12), hinge+glow*.28)
	var shoulder := b.lerp(c, .54) + (b-(a+c)*.5)*.14
	point(shoulder-edge*.64, tint.lerp(bud,.41), hinge+glow*.71)
	point(shoulder+side*.74, bud, hinge+glow)
	point(shoulder+edge*.55, tint.lerp(bud,.5), hinge+glow*.64)
	point(c, bud.lightened(.12), hinge+glow)
	tri(r, r+1, r+2)
	tri(r, r+2, r+3)
	quad(r+1, r+4, r+5, r+2)
	quad(r+2, r+5, r+6, r+3)
	tri(r+4, r+7, r+5)
	tri(r+5, r+7, r+6)


func tuft(a: Vector3, n: int, reach: float, rise: float, root: Color, tip: Color,
		glow := .12, narrow := 1.) -> void:
	for j in n:
		var d := ray(j*2.4 + a.x * 9.)
		var length := reach * (.69 + .28 * cos(j*3.6))
		var height := rise * (.73 + .31 * sin(j*4.))
		var q := a + d*length + Y*height
		var b := a + d*length*.33 + Y*(height*.75 + length*.31)
		blade(a, b, q, d.cross(Y)*reach*.19*narrow, root, tip, glow)


func moss(r: float, ink: Color, tip: Color) -> void:
	ring(-Y*.16, X*r, Z*r*.84, 9, DARK)
	ring(Y*.041, X*r*.91, Z*r*.71, 9, ink, .0, true, 1.)
	cap(Y*.104, 9, tip, .04)
	for i in 4:
		var d := ray(i*2.27)
		var p := .47*r*d + Y*(.093 + .018*sin(2.*i))
		bead(p, .031, .061, tip, .4, 4)
