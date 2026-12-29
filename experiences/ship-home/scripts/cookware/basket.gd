# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Vegetables resting across the same 260 mm knife lane. Leaf and clove
## sections run from the tip at the back to the trimmed heel at the front.
const Sections := preload("sections.gd")
const Garden := preload("garden.gd")
const Carving := preload("carving.gd")


static func tomatoes(m: Sections, tint: Color) -> void:
	var skin := Garden.PEPPER
	for i in 3:
		var pose := Transform3D(Basis(Vector3.UP,.41*i),Vector3((i-1)*86.6,0,0))
		m.frame = pose
		var rim := Sections.oval(40.5,37.5,20)
		for j in rim.size():
			var a := TAU*j/rim.size()
			rim[j] *= 1.+.036*cos(5.*a)+.012*sin(3.*a+i)
		if i==1:
			var pulp := Color("fc9a6a")
			m.loft(rim,[Vector2(.36,0),Vector2(.75,7),Vector2(.98,22),Vector2(1,35),
				Vector2(.97,43),Vector2(.88,44),Vector2(.74,44.5)],
				[skin.darkened(.35),skin.darkened(.16),skin,tint,skin,tint,pulp])
			_chambers(m,pose,pulp)
			continue
		m.loft(rim,[Vector2(.34,0),Vector2(.76,6),Vector2(.97,18),Vector2(1,30),
			Vector2(.88,44),Vector2(.61,51),Vector2(.42,53),Vector2(.19,51),Vector2(.1,48)],
			[skin.darkened(.35),skin.darkened(.14),skin,tint,tint,tint.lightened(.16),
			tint,tint.lerp(Carving.YOLK,.43),skin.darkened(.26)])
		# Five sepals rise out of the dimple and fold over the shoulders.
		var star := Sections.oval(23,21,10)
		for j in range(1,10,2): star[j] *= .28
		var green := Garden.SAGE
		m.loft(star,[Vector2(.21,47),Vector2(1,54.5),Vector2(.46,55),Vector2(.12,53.8)],
			[green.darkened(.52),green,green.lightened(.28),green.darkened(.19)])
		m.frame = pose*Transform3D(Basis(Vector3.BACK,.27),Vector3(0,52,0))
		m.loft(Sections.oval(3.3,3.3,7),[Vector2(1,-2),Vector2(.82,5.5),Vector2(.69,6.6)],
			[green.darkened(.36),green,Carving.RICE])


static func _chambers(m: Sections, pose: Transform3D, pulp: Color) -> void:
	var pocket := PackedVector2Array([Vector2(-11,0),Vector2(-5,-6),Vector2(3,-9),
		Vector2(8,-6),Vector2(10,1),Vector2(7,7),Vector2(1,9),Vector2(-6,6)])
	for j in 5:
		var axis := Basis(Vector3.UP,TAU*j/5.)
		var at := pose*Transform3D(axis,axis*Vector3(16,44,0))
		m.frame = at
		m.loft(pocket,[Vector2(1,0),Vector2(.94,1.1),Vector2(.68,1.6)],
			[Garden.PEPPER.darkened(.18),Garden.PEPPER,pulp.lerp(Carving.YOLK,.34)])
		for side: int in [-1,1]:
			m.frame = at*Transform3D(Basis(Vector3.UP,side*.37),Vector3(1,1,side*3.2))
			m.loft(Sections.oval(3.1,1.5,6),[Vector2(1,0),Vector2(.69,1.7)],
				[Carving.YOLK,Carving.MILK])


static func onions(m: Sections, tint: Color) -> void:
	var skin := Color("985579")
	var layer := tint.lerp(skin,.67)
	for i in 3:
		var rim := Sections.oval(39.5,37,20)
		for j in rim.size():
			var a := TAU*j/rim.size()
			rim[j] *= 1.+.028*cos(6.*a)+.018*sin(3.*a+i)
			rim[j].x *= 1.+.21*sin(a)
		m.frame = Transform3D(Basis(Vector3.UP,(i-1)*.22),Vector3((i-1)*86.6,0,0))
		if i==1:
			# A pinched neck and a trimmed, pale bundle of leaf bases.
			var start := m.points.size()+1
			m.loft(rim,[Vector2(.32,0),Vector2(.76,5),Vector2(1,23),Vector2(.96,32),
				Vector2(.72,42),Vector2(.38,49),Vector2(.17,54),Vector2(.15,59),Vector2(.12,59.4)],
				[skin.darkened(.35),skin,skin,layer,layer,tint,layer,tint,Carving.MILK])
			for j in 8:
				for k in range(0,20,4):
					var idx := start+j*20+k
					m.shades[idx] = m.shades[idx].lightened(.26)
			continue
		# One continuous cut surface with thin violet membranes between
		# fleshy scales. No intersecting discs or coplanar overlays.
		var profile: Array[Vector2] = [Vector2(.35,0),Vector2(.77,8),Vector2(.99,24),Vector2(1,39)]
		var colors: Array[Color] = [skin.darkened(.27),skin,layer,skin]
		for j in 5:
			var r := .96-j*.18
			profile.append_array([Vector2(r,40.),Vector2(r-.045,40.6),Vector2(r-.14,40.8)])
			colors.append_array([layer,tint,Carving.MILK])
		m.loft(rim,profile,colors)


static func cloves(m: Sections, tint: Color) -> void:
	# Longitudinal ribs converge at the hooked tip. The last two rows
	# form the dry basal plate at the broad end of each peeled clove.
	const N := 12
	var rows := [Vector4(-38,1.7,39,5),Vector4(-32,5,30,17),Vector4(-23,10,14,36),
		Vector4(-11,16,2,52),Vector4(5,20,0,55),Vector4(19,18.6,0,48),
		Vector4(30,13,5,33),Vector4(33,10,8,26),Vector4(34,8,10,21)]
	for i in 6:
		var hand := 1. if i%2 else -1.
		m.frame = Transform3D(Basis.IDENTITY,Vector3((i-2.5)*260./6.,0,1.8*sin(i)))
		var tip := m.vertex(Vector3(hand*10.,42.,-40),Carving.RICE)
		for j in rows.size():
			var p: Vector4 = rows[j]
			var row := m.points.size()
			var bend := hand*maxf(0.,-p.x-6.)*.29
			for k in N:
				var a := TAU*(k+.5)/N
				var rise := .5+.5*cos(a)/cos(PI/N)
				var x := p.y*sin(a)*(.98+.07*cos(a*3.))
				var shade := tint.lerp(Carving.RICE,.72*(1.-rise))
				if k%4==2: shade = shade.lerp(Color("d89b88"),.46)
				if j==7: shade = Carving.RICE.darkened(.22)
				m.vertex(Vector3(bend+x,p.z+rise*p.w,p.x),shade)
			if j==0: m.fan(tip,row,N,true)
			else: m.bridge(row-N,row,N)
		var heel := m.vertex(Vector3(0,20,34.6),Carving.RICE.darkened(.25))
		m.fan(heel,heel-N,N)


static func lettuce(m: Sections, tint: Color) -> void:
	# Each rib widens into a folded blade with a scalloped edge. Both
	# sides return into a flat sole at the cut stalk, not a paper plane.
	var rows := [Vector4(-39,6,39,2),Vector4(-32,16,43,2),Vector4(-22,20,39,2),
		Vector4(-13,17,32,2),Vector4(-2,20,23,2.5),Vector4(10,16,10,3),
		Vector4(24,10,0,5),Vector4(35,6,0,7)]
	var spans := PackedFloat32Array([-1.,-.66,-.2,0.,.2,.66,1.])
	var n := spans.size()
	for i in 6:
		var green := Garden.SAGE if i%2 else tint.lerp(Garden.SAGE,.32)
		m.frame = Transform3D(Basis.IDENTITY,Vector3((i-2.5)*260./6.,0,1.5*cos(i)))
		var tip := m.vertex(Vector3(0,41,-41),green)
		for j in rows.size():
			var p: Vector4 = rows[j]
			var row := m.points.size()
			var wave := cos(i*2.6+j*1.94)
			for bottom: bool in [false,true]:
				for k in n:
					var s := spans[n-1-k] if bottom else spans[k]
					var fold := p.y*(.39*s*s+.19*s*wave) if j<6 else 0.
					var rib := (3. if j<6 else 1.) if s==0. else 0.
					var y := p.z+fold+(0. if bottom else p.w+rib)
					var shade := green.lerp(tint,.55*absf(s))
					if s==0.: shade = tint.lerp(Carving.MILK,.66)
					if bottom: shade = shade.darkened(.28)
					m.vertex(Vector3(p.y*s,y,p.x),shade)
			if j==0: m.fan(tip,row,2*n,true)
			else: m.bridge(row-2*n,row,2*n)
		var heel := m.vertex(Vector3(0,3.5,36),Carving.MILK)
		m.fan(heel,heel-2*n,2*n)
