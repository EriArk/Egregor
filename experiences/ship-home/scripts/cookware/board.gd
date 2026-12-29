# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Knife stock in millimetres. The counter owns both the knife and its
## witness marks at y=39 / 61. The fixed crowns stay below those marks.
const Sections := preload("sections.gd")
const Carving := preload("carving.gd")
const Garden := preload("garden.gd")
const Basket := preload("basket.gd")
var cache: Dictionary[String,ArrayMesh] = {}


func whole(key: String, tint: Color) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var m := Sections.new()
	match key:
		"steak","fillet": _joint(m,key=="fillet",tint)
		"tamago": _roll(m,tint)
		"tofu": _curd(m,tint)
		"tomato": Basket.tomatoes(m,tint)
		"onion": Basket.onions(m,tint)
		"garlic": Basket.cloves(m,tint)
		"lettuce": Basket.lettuce(m,tint)
		_:
			push_error("Unknown cutting board ingredient "+key)
			return null
	cache[key] = m.mesh()
	return cache[key]


static func _joint(m: Sections, fish: bool, tint: Color) -> void:
	# The fillet has the pan's broad left shoulder, slanting belly and
	# chevrons. Steak keeps the double shoulder and diagonal sear.
	var edge := PackedVector2Array([Vector2(-129,-4),Vector2(-116,-24),Vector2(-87,-34),
		Vector2(-44,-38),Vector2(13,-36),Vector2(93,-29),Vector2(129,-9),Vector2(117,5),
		Vector2(41,25),Vector2(-53,38),Vector2(-95,33),Vector2(-120,21)])
	if not fish:
		edge = PackedVector2Array([Vector2(-129,0),Vector2(-112,-23),Vector2(-69,-33),
			Vector2(-15,-29),Vector2(54,-38),Vector2(97,-32),Vector2(129,-9),Vector2(119,18),
			Vector2(75,32),Vector2(24,38),Vector2(-48,32),Vector2(-103,26)])
	var crust := Color("c66435") if fish else Color("743227")
	var flesh := Color("f29761") if fish else tint.lerp(Color("b95139"),.6)
	m.loft(edge,[Vector2(.83,0),Vector2(1,25),Vector2(.91,35)],
		[crust.darkened(.24),crust,flesh])
	var sear := Carving.RICE if fish else Color("602d23")
	for i in 4:
		var x := (i-1.5)*48.
		var z := -.09*x if fish else 0.
		var reach := 25.-absf(x)*.066
		if fish: reach -= .054*x
		for j in 3:
			var row := m.points.size()
			var mid := j==1
			var w := 4. if mid else 1.7
			var dx := (9. if mid else -4.) if fish else (1-j)*7.
			var p := Vector3(x+dx,34.,z+reach*(j-1))
			m.vertex(p-Vector3.RIGHT*w,sear)
			m.vertex(p+Vector3.UP*(3.4 if mid else 2.),sear.lightened(.09))
			m.vertex(p+Vector3.RIGHT*w,sear)
			if j: m.bridge(row-3,row,3)
			if j==0: m.triangle(row,row+2,row+1)
			if j==2: m.triangle(row,row+1,row+2)


static func _roll(m: Sections, tint: Color) -> void:
	# Two rolled ends share a continuous folded outer skin. The inset
	# layers shift towards the seam on the near side of the egg.
	var rim := PackedVector2Array([Vector2(-27,0),Vector2(26,0),Vector2(36,7),
		Vector2(37,24),Vector2(29,35),Vector2(10,37),Vector2(6,34),Vector2(2,37.4),
		Vector2(-15,37),Vector2(-34,32),Vector2(-37,10)])
	var n := rim.size()
	var seam := Color("d87d29")
	var filling := tint.lerp(Carving.MILK,.37)
	var shoulder := 0
	for side: int in [-1,1]:
		var tip := m.vertex(Vector3(side*129.,18,4),filling)
		for j in 3:
			var row := m.points.size()
			var k: float = [.45,.84,1.][j]
			var x: float = [127.5,128.4,120.][j]
			var tone: Color = [seam,filling,Carving.YOLK][j]
			for i in n:
				var pt := rim[i].lerp(Vector2(4,18),1.-k)
				var shade := tone
				if j==2:
					if i in [0,1,3,6,9]: shade = seam
					if i in [4,8]: shade = tint
					if i in [5,7]: shade = filling
				m.vertex(Vector3(side*x,pt.y,pt.x),shade)
			if j==0: m.fan(tip,row,n,side<0)
			elif side<0: m.bridge(row-n,row,n)
			else: m.bridge(row,row-n,n)
		if side<0: shoulder = m.points.size()-n
		else: m.bridge(shoulder,m.points.size()-n,n)


static func _curd(m: Sections, tint: Color) -> void:
	# A longitudinal split leaves two pressed batons ready to cube.
	var edge := PackedVector2Array([Vector2(-129,-11),Vector2(-123,-17),
		Vector2(124,-17),Vector2(129,-12),Vector2(128,11),Vector2(122,17),
		Vector2(-121,17),Vector2(-128,13)])
	for side: int in [-1,1]:
		m.frame = Transform3D(Basis(Vector3.UP,side*.006),Vector3(0,0,side*18.6))
		var base := m.vertex(Vector3.ZERO,Carving.RICE)
		for j in 3:
			var row := m.points.size()
			var k: float = [.97,1.,.96][j]
			var y: float = [0.,31.,36.8][j]
			var shade: Color = [Carving.RICE,Carving.MILK,tint][j]
			for p in edge: m.vertex(Vector3(k*p.x,y,k*p.y),shade)
			if j==0: m.fan(base,row,8,true)
			else: m.bridge(row-8,row,8)
		# The diagonal between opposite corners divides the top into
		# two pentagons. Each surrounds a pressed-in curd pocket.
		var top := m.points.size()-8
		for hand: int in [1,-1]:
			var start := 1 if hand==1 else 5
			var hollow := m.points.size()
			var x := 54.+side*hand*19.
			for q: Vector2 in [Vector2(-5,-2),Vector2(3,-2),Vector2(6,1),Vector2(-3,3)]:
				m.vertex(Vector3(hand*(x+q.x),36.8,hand*(q.y-5.)),Carving.MILK)
			for j in 5:
				var a := top+(start+j)%8
				var b := top+(start+(j+1)%5)%8
				var c := hollow+mini(j,3)
				var d := hollow+mini((j+1)%5,3)
				m.triangle(a,b,c)
				if c!=d: m.triangle(b,d,c)
			var pit := m.vertex(Vector3(hand*x,34.,-5.*hand),Carving.RICE.darkened(.18))
			m.fan(pit,hollow,4)


## Cuts only replace the current surface. Never key a cache by player input.
static func stalks(cucumber: bool, marks: Array[float]) -> ArrayMesh:
	var m := Sections.new()
	var ends: Array[float] = marks.duplicate()
	ends.sort()
	ends.append(1.)
	var prev := 0.
	for mark: float in ends:
		# Same centre and 2 mm kerf as the counter's original slices.
		var half := maxf(1.,(mark-prev)*260.-2.)*.5
		var x := (mark+prev-1.)*130.
		if cucumber:
			_cucumber(m,x-half,x+half)
		else:
			for j in 3: _scallion(m,x-half,x+half,j)
		prev = mark
	return m.mesh()


# All rings advance along +X. The first and last vertices straddle the
# bottom at y=0. Sample the same fixed stations for every cut, so neither
# the stripes nor the curve move when a neighbouring piece gets shorter.
static func _rows(left: float, right: float) -> PackedFloat32Array:
	var rows := PackedFloat32Array([left])
	for x: float in [-111.,-78.,0.,47.,111.]:
		if x>left+.05 and x<right-.05: rows.append(x)
	rows.append(right)
	return rows


static func _cucumber(m: Sections, left: float, right: float) -> void:
	const N := 18
	var rows := _rows(left,right)
	var last := 0
	for j in rows.size():
		var x := rows[j]
		var row := m.points.size()
		var r := 32.-.025*absf(x)-.32*maxf(0.,absf(x)-111.)
		var center := Vector3(x,r*cos(PI/N),.032*(65.-absf(x)))
		for i in N:
			var a := TAU*(i+.5)/N
			var ridge := i%3==0
			var skin := Garden.SAGE if ridge else Color("398338")
			if i%6==3: skin = Color("89b74b")
			var bump := 1.3 if ridge and i not in [0,N-1] else 0.
			m.vertex(center+Vector3(0,-cos(a),sin(a))*(r+bump),skin)
		if j: m.bridge(last,row,N)
		if j==0 or j==rows.size()-1:
			_core(m,row,center,r,j==0)
		last = row


static func _core(m: Sections, rim: int, center: Vector3, r: float, left: bool) -> void:
	const N := 18
	var flesh := Color("d1e497")
	var last := rim
	for j in 3:
		var row := m.points.size()
		for i in N:
			var a := TAU*(i+.5)/N
			var lobe := .5+.5*cos(3.*a)
			var k := .87
			var shade := flesh
			if j>0:
				k = .33+.31*lobe if j==1 else .19+.22*lobe
				shade = Color("a6cb68") if j==1 else flesh
				if j==2 and lobe>.85: shade = Carving.MILK
			m.vertex(center+Vector3(0,-cos(a),sin(a))*r*k,shade)
		if left: m.bridge(row,last,N)
		else: m.bridge(last,row,N)
		last = row
	m.fan(m.vertex(center,flesh),last,N,left)


static func _scallion(m: Sections, left: float, right: float, stalk: int) -> void:
	# Three hollow sheaths. The inner wall returns to the pale cut lip,
	# so the dark centre is a real bore even on the narrowest slice.
	const N := 10
	var rows := _rows(left,right)
	# Keep the inner wall shaded even if both ends are fresh cuts.
	if rows.size()==2: rows.insert(1,(left+right)*.5)
	var last := 0
	for j in rows.size():
		var x := rows[j]
		var row := m.points.size()
		var green := clampf((x+111.)/158.,0.,1.)
		var r := 10.9-1.45*green
		var center := Vector3(x,r*cos(PI/N),(stalk-1)*(23.+.008*x))
		var skin := Carving.MILK.lerp(Garden.SAGE.lightened(.07*stalk),green)
		var edge := skin.lerp(Color("c6e887"),.57)
		for inside: bool in [false,true]:
			for i in N:
				var a := TAU*(i+.5)/N
				var tone := skin.lightened(.24) if i==(3+stalk) else skin
				var radius := r
				if inside:
					radius *= .47+.2*green
					tone = edge if j==0 or j==rows.size()-1 else skin.darkened(.47)
				m.vertex(center+Vector3(0,-cos(a),sin(a))*radius,tone)
		if j==0:
			m.bridge(row+N,row,N)
		else:
			m.bridge(last,row,N)
			m.bridge(row+N,last+N,N)
		if j==rows.size()-1: m.bridge(row,row+N,N)
		last = row
