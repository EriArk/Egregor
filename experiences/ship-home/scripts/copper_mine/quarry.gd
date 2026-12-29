# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Folded bench rock, the old underground face, and the ore-bearing fissure.
## One small indexed surface for all rock. No topology changes on drainage.
const Surface := preload("res://scripts/geodes/surface.gd")
const Strata := preload("res://shaders/copper_mine/strata.gdshader")
const Plan := preload("survey.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const PAINT := ["ink","shale","sand","lichen","ore","air","stripe"]
# sRGB pigments. The lime crust and copper flowers pick up local secondary
# colours. The operating lamps and the eight reader marks stay consistent.
const LANDS := {
	"ember":["271b38","93413c","efa663","27958c","ff913c","ebaf85","b43c29"],
	"prism":["1a1e47","625491","f1a5c2","47c1bf","ffc572","b1bcf5","395ab7"],
	"steppe":["332135","994735","efb75e","537f62","57decf","ffc789","c4682b"],
	"reed":["1b2a35","735453","ebc186","488d67","ff934c","a2d5bd","328161"],
	"fen":["151c38","573d69","d2979c","319e9a","ffb354","79bdbd","255679"],
	"autumn":["311f31","8b4440","ec9e54","b75a36","43e1c7","f9b386","a83a2a"],
	"orchard":["252037","885964","dbad82","49885d","44c9bb","abcddb","337a6a"]}
const BED := [0.,.18,.19,.26,.28,.47,.49,.58,.59,.71,.77,.92,1.]
var pigment: Array
var rng := RandomNumberGenerator.new()
var variant: int
var phase: float
var slope: float
var face := Surface.new()

func choose(biome: String, address: String, seed_id: int) -> int:
	rng.seed = (address+"/open-cut").hash()+seed_id*19
	pigment = LANDS.get(biome,LANDS.ember)
	phase = rng.randf()*TAU
	variant = posmod(rng.randi_range(0,2)+seed_id,3)
	slope = rng.randf_range(.258,.419)*(1. if variant!=2 else -1.)
	return variant

func pigments(paint: ShaderMaterial) -> void:
	for i in PAINT.size():
		var c := Color(pigment[i])
		paint.set_shader_parameter(PAINT[i],Vector3(c.r,c.g,c.b))
	paint.set_shader_parameter("fold",Vector2(phase,slope))

func _patch(a: Vector3, b: Vector3, c: Vector3, d: Vector3, key: float, t := .0) -> void:
	var uv := Vector2(key,t)
	var i := face.vertex(a,uv)
	face.vertex(b,uv)
	face.vertex(c,uv)
	face.vertex(d,uv)
	face.quad(i,i+1,i+2,i+3,false)

# Overlapping tiers, with a high rim either side and a low notch behind
# the headframe. Cut back the haul road ledges at the bedding planes.
func _cut(start: Vector3, end: Vector3, push: Vector3, steps: int, horizon: bool) -> void:
	var last := PackedVector3Array()
	var wave := rng.randf_range(0.,TAU)
	for j in steps+1:
		var f := j/float(steps)
		var along := start.lerp(end,f)
		var edge := absf(f-.5)*2.
		var fold := .55*sin(13.*f+wave)+.29*cos(f*23.+phase)
		var spur := pow(absf(sin(f*8.6+phase)),1.8)
		var rise := rng.randf_range(.4,2.41)+fold
		if horizon:
			rise += 4.2+9.*edge+spur*5.7
		elif push.z>0.:
			rise += 1.25+5.76*edge+spur*2.6
		else:
			rise += 6.6+4.84*(1.-f)+spur*2.
		var row := PackedVector3Array()
		var key := 4. if horizon else .0
		for k in BED.size():
			var fraction: float = BED[k]
			var notch := .952 if k in [2,4,6,8] else .0
			var toe := 1.92*(1.-fraction)+notch+fold*.39+rng.randf_range(-.288,.29)
			if push.x!=.0 or push.z<.0: toe = minf(toe,2.14)
			var p := along+push*toe
			p.y = lerpf(Plan.FOOT-.32,rise,fraction)
			if k>0 and k<BED.size()-1:
				p.y += .088*sin(j*1.6+k*.11)
			row.append(p)
			if j>0 and k>0:
				var mark := 1. if k in [2,4,6,8] and not horizon else key
				_patch(last[k-1],last[k],p,row[k-1],mark,.68+fraction*.32)
		last = row

func _nugget(p: Vector3, axis: Vector3, radius: float, mineral: bool) -> void:
	var n := axis.normalized()
	var arm := n.cross(X if absf(n.x)<.85 else Z).normalized()
	var hand := arm.cross(n)
	var leaves := 5 if mineral else 6
	var start := face.points.size()
	var a := rng.randf_range(.0,TAU)
	var key := 3. if mineral else .0
	for i in leaves:
		var t := a+i*TAU/leaves
		var d := arm*cos(t)+hand*sin(t)
		var root := p+d*radius*rng.randf_range(.73,1.34)
		# Seat every foot of the talus on the quarry floor, including
		# broad stones tilted into a bank at the bottom of the shaft.
		if p.y<=Plan.FOOT: root.y = Plan.FOOT-.087
		face.vertex(root,Vector2(key,.34))
	for i in leaves:
		var t := a+i*TAU/leaves+.125
		var d := arm*cos(t)+hand*sin(t)
		var tip := p+axis*rng.randf_range(.56,.85)
		face.vertex(tip+d*radius*rng.randf_range(.54,1.02),Vector2(key,.78))
	var cap := face.vertex(p+axis,Vector2(key,1.))
	face.join(start,start+leaves,leaves,false)
	for i in leaves: face.triangle(start+leaves+i,start+leaves+(i+1)%leaves,cap,false)

func _fault(y: float) -> float:
	return clampf(6.814+slope*y+.328*sin(y*1.66+phase)+.157*sin(y*3.26+phase),5.25,9.64)

func _ledge(x: float, y: float) -> Vector3:
	return Vector3(x,y,-11.673-.249*y+.168*(x-6.4)+.206*sin(.99*x+.72*y+phase))

func _lode() -> void:
	# A continuous asymmetric shear. Each side shares the exact outcrop
	# boundary with a narrow copper rim around the fractured centre.
	var prev := PackedVector3Array()
	for i in 25:
		var y := lerpf(Plan.FOOT-.31,5.342,float(i)/24.)
		var x := _fault(y)
		var half := .618+.167*sin(y*2.464+phase)+rng.randf_range(-.119,.137)
		var row := PackedVector3Array()
		for q: float in [2.91,3.68,x-half*1.62,x-half*1.21,x-half,x,x+half,
				x+half*1.48,x+half*1.85,11.71,13.412]:
			var p := _ledge(q,y)
			if row.size() in [0,10]: p.z -= 3.46
			if row.size() in [2,7]: p.z += rng.randf_range(.181,.66)
			if row.size()==5: p.z += rng.randf_range(.145,.418)
			if row.size() in [1,9] and i==24: p.y += .93
			row.append(p)
		if i:
			for j in row.size()-1:
				var key := 2. if j in [4,5] else (1. if j in [3,6] else .0)
				_patch(prev[j],prev[j+1],row[j+1],row[j],key,1.)
		if y> -5.5 and y<4.4:
			for j in (4 if y<.1 else 2):
				var dx := rng.randf_range(-.728,.727)*half
				var root := _ledge(x+dx,y)+Z*.053
				var axis := Vector3(dx*.49,rng.randf_range(.18,.792),rng.randf_range(.59,1.174))
				_nugget(root,axis,rng.randf_range(.108,.324),true)
		prev = row
	# Cap the broken crown and carry it back to the next stratum.
	for j in prev.size()-1:
		var a := prev[j]
		var b := prev[j+1]
		var step := -Z*3.76-Y*.796
		_patch(a,b,b+step,a+step,.0,.94)
	for i in 26:
		var x := rng.randf_range(3.621,11.14)
		var p := _ledge(x,5.01)
		_nugget(p,Vector3(.16,rng.randf_range(.69,2.51),-.17),rng.randf_range(.24,.83),false)

func excavate(parent: Node3D, material: ShaderMaterial) -> void:
	_cut(Vector3(-15.87,0.,-23.514),Vector3(15.87,0.,-23.514),Z,19,true)
	_cut(Vector3(-14.36,0.,-17.821),Vector3(14.36,0.,-17.821),Z,23,false)
	for hand: float in [-1.,1.]:
		_cut(Vector3(hand*12.92,0.,-21.),Vector3(hand*12.92,0.,13.3),-X*hand,24,false)
	_cut(Vector3(-13.,0.,14.541),Vector3(13.,0.,14.541),-Z,18,false)
	_lode()
	_patch(Vector3(-13.,Plan.FOOT,-18.),Vector3(13.,Plan.FOOT,-18.),
			Vector3(13.,Plan.FOOT,12.),Vector3(-13.,Plan.FOOT,12.),.0,.38)
	# Talus touches the quarry floor. Periodically exposed stones break
	# the old tide stain and lend scale to the drop below the rail.
	for i in 41:
		var x := rng.randf_range(-8.55,8.45)
		var z := -11.42 if x<3. else -8.894
		var p := Vector3(x,Plan.FOOT-.087,z+rng.randf_range(-1.6,.89))
		_nugget(p,Vector3(.08,rng.randf_range(.688,3.512),.45),rng.randf_range(.371,1.25),false)
	face.mount(parent,"Strata",material)

func sump(parent: Node3D, paint: ShaderMaterial) -> MeshInstance3D:
	var wet := Surface.new()
	var x := 12.46
	for p: Vector3 in [Vector3(-x,0.,-18.),Vector3(x,0.,-18.),
			Vector3(x,0.,Plan.lip(x)+.24),Vector3(-x,0.,Plan.lip(-x)+.24)]:
		wet.vertex(p,Vector2.ZERO)
	wet.quad(0,1,2,3,false)
	return wet.mount(parent,"Sump",paint)
