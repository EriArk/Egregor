# SPDX-License-Identifier: MIT
# Small Magic 2.2.1, src/stroke.js. Copyright (c) 2026 Patch.
# Godot port of jag, fork generation and restrikes. See SMALL_MAGIC_LICENSE.txt.
extends RefCounted

static func _jag(a: Vector3, b: Vector3, levels: int, amp: float, coarse: RandomNumberGenerator, fine: RandomNumberGenerator) -> PackedVector3Array:
	var pts:=PackedVector3Array()
	var last:=1<<levels
	pts.resize(last+1)
	pts[0]=a
	pts[last]=b
	var stride:=last
	for level in levels:
		var half_step:=stride>>1
		var rng:=coarse if level<2 else fine
		for i in range(half_step,last,stride):
			var bend:=Vector3(rng.randf()*2.-1.,rng.randf()*1.6-.8,rng.randf()*2.-1.)
			pts[i]=(pts[i-half_step]+pts[i+half_step])*.5+bend*amp
		stride=half_step
		amp*=.66
	return pts

static func _line(st: SurfaceTool, pts: PackedVector3Array, width: float, tip: float) -> void:
	for i in pts.size()-1:
		for k in [0,1,2,2,1,3]:
			var j:=i+int(k>=2)
			var dir:=pts[maxi(0,j-1)].direction_to(pts[mini(j+1,pts.size()-1)])
			st.set_normal(dir)
			st.set_uv(Vector2(k%2,lerpf(width,tip,float(j)/(pts.size()-1))))
			st.add_vertex(pts[j])

static func bolt(delta: Vector3, salt: int, strike: int) -> ArrayMesh:
	var length:=delta.length()
	var coarse:=RandomNumberGenerator.new()
	var fine:=RandomNumberGenerator.new()
	coarse.seed=salt
	fine.seed=salt*7+strike*131+1
	var levels:=6 if length>9. else (5 if length>3.5 else 4)
	var trunk:=_jag(Vector3.ZERO,delta,levels,clampf(length*.055,.12,.8),coarse,fine)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line(st,trunk,1.,1.)
	var forward:=delta.normalized()
	for k in 3+mini(3,floori(length/5.)):
		coarse.seed=salt+1000+k*17
		var start:=trunk[floori((trunk.size()-1)*(.22+.6*coarse.randf()))]
		var far:=clampf(length*(.1+.16*coarse.randf()),.7,4.2)
		var tilt:=.45+.55*coarse.randf()
		var side:=Vector3(coarse.randf()*2.-1.,coarse.randf()*1.6-.5,coarse.randf()*2.-1.)
		side=(side-forward*side.dot(forward)).normalized()
		var end:=start+far*(forward*cos(tilt)+side*sin(tilt))
		_line(st,_jag(start,end,4,far*.13,coarse,fine),.68,.09)
	return st.commit()
