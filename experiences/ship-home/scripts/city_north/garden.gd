# SPDX-License-Identifier: GPL-3.0-or-later
extends "fabric.gd"
## Open-ended winter gardens. The glazing is opaque, like the cabin glass;
## the clerestories and the space between the piers are genuinely open.
func build(kit: K, w: float, d: float) -> void:
	start(kit)
	var nursery := k.kind == "nursery"
	var apex := Vector3(.86 if nursery else 0.,9.85 if nursery else 8.92,0)
	for sign_x: float in K.SIDES:
		var rim := Vector3((w-.27)*sign_x,4.53,0)
		var bend := Vector3((w-1.04)*sign_x,7.27,0)
		var shoulder := Vector3(sign_x*2.37,8.58 if nursery else 8.31,0)
		var arch: Array[Vector3] = [rim,bend,shoulder,apex]
		_vault(arch,d,nursery,sign_x)
		k.seal()
		_plot(w,d,sign_x,nursery)
		k.seal()
	var spine := apex+Y*.06
	k.box(spine,Vector3(.58,.31,2.*d+.63),IVORY,K.ENAMEL)
	k.box(spine+Y*.17,Vector3(.29,.08,2.*d+.21),k.paint,K.ENAMEL)
	k.solid(spine,Vector3(.58,.34,2.*d+.63))
	for sign_z: float in K.SIDES:
		var p := spine+Z*sign_z*(d+.33)
		k.rod(p-Z*sign_z*.104,p+Z*sign_z*.104,.15,GLOW,K.LIT,-1.,8)
	k.seal()

func _vault(arch: Array[Vector3], d: float, nursery: bool, side: float) -> void:
	var steps := 4 if nursery else 3
	var spacing := 2.*d/steps
	for i in steps+1:
		var z := Z*(i*spacing-d)
		var head := z+arch[0]
		var foot := head-Y*head.y
		k.box(foot+Y*2.28,Vector3(.315,4.56,.38),k.paint,K.ENAMEL)
		k.solid(foot+Y*2.28,Vector3(.346,4.56,.38))
		k.use(K.CARVING)
		k.pad(foot+Y*.347,Vector3(.57,.69,.63),.114,IVORY,K.ENAMEL)
		k.box(head-Y*1.37-X*side*.159,Vector3(.086,1.85,.125),GLOW,K.LIT)
		k.use(K.FRAME)
		for j in arch.size()-1:
			var a := arch[j]+z
			var b := arch[j+1]+z
			k.beam(a,b,.251,.286,IVORY if i%2 == 0 else k.paint,K.ENAMEL)
			if i == steps:
				continue
			if j == 2 and i == 1:
				# Open ventilation bay in the ridge, not a transparent pane.
				continue
			var end := Z*spacing
			var light := i%2 == 0
			var glass := LAKE if (light and nursery) or (not light and not nursery) else LENS
			k.face(a,b,b+end,a+end,glass if j != 1 else k.paint,K.GLASS)
			if j == 1:
				k.use(K.CARVING)
				for t: float in [.21,.79]:
					var rail := a.lerp(b,t)+Y*.068
					k.beam(rail,rail+end,.074,.091,BRONZE,K.METAL,X)
				k.use(K.FRAME)
	# Each pitched pane is a local gravity surface. The ridge vent has
	# its own two contacts on either side, and one for the exposed ribs.
	for j in arch.size()-1:
		var a := arch[j]
		var b := arch[j+1]
		var axis := K.span(a,b)
		var run := a.distance_to(b)
		var centre := (a+b)*.5
		if j < 2:
			k.solid(centre,Vector3(run,.22,d*2.+.26),axis)
		else:
			k.solid(centre+Z*(spacing*.5-d),Vector3(run,.22,spacing+.26),axis)
			k.solid(centre+Z*spacing,Vector3(run,.22,(steps-2)*spacing+.26),axis)
		k.box(a,Vector3(.175,.181,2.*d+.42),BRONZE,K.METAL)
		k.use(K.CARVING)
		k.box(a-Y*.111,Vector3(.071,.076,2.*d+.12),GLOW if j == 0 else k.accent,
				K.LIT if j == 0 else K.ENAMEL)
		k.use(K.FRAME)

func _plot(w: float, d: float, side: float, nursery: bool) -> void:
	var centre := X*side*(w*.5+1.04)
	var half := Vector2(w*.5-1.49,d*.54)
	var p := centre+Z*side*d*.135
	# Two side verandas face into the public walk. Planks have no separate
	# collision edges, and finish well clear of the axial street mosaic.
	for j in 9:
		var strip := centre+Z*(j-4)*d*.214+Y*.018
		mat(strip,2.*half.x+.23,d*.214-.026,K.OAK if j%2 else WALNUT,K.WOOD)
	cushion_bed(p,half,JADE if nursery else k.paint,GLOW)
	var level := p+Y*.487
	tree(level,4.14+.47*side if nursery else 3.48-.46*side,1.4+side,ICE if nursery else CORAL)
	for sign_z: float in K.SIDES:
		var leaf := level+Z*sign_z*(half.y-1.12)
		preload("../city_gardens/botany_street.gd").underplant(k,leaf,1.12,side,MALACHITE,9)
		preload("../city_gardens/botany_street.gd").underplant(k,leaf+Y*.18,.69,sign_z,LIME,6)
		k.use(K.CARVING)
		for i in 4:
			var ray := X.rotated(Y,i*1.57)
			var petal := leaf+ray*.65+Y*(.78+.37*sin(i*2.1))
			stem(leaf,petal,.027,.013,K.MOSS)
			spray(petal,.29,i*.78,k.accent if nursery else CORAL,5)
			bud(petal+Y*.055,GLOW,K.LIT)
		k.use(K.FRAME)
	k.place(centre-Z*side*d*.691,-side*PI*.5)
	home.bench(Vector3(0,0,-.862),2.74,k.paint)
	k.use(K.CARVING)
	home.table(Vector3(0,0,.163),1.86,.717,.68)
	k.use(K.INSIDE)
	home.folio(Vector3(-.457,.68,.12),k.paint,.27)
	home.tea(Vector3(.51,.68,.26),k.accent)
	home.phial(Vector3(.22,.68,.018),.284,TEAL)
	k.place()
	k.use(K.FRAME)
	# A pair of under-eave hanging nests, attached to the bronze beam.
	for sign_z: float in K.SIDES:
		var hanger := Vector3(side*(w-.27),4.53,sign_z*d*.47)
		var pot := hanger-Y*1.56
		k.use(K.CARVING)
		k.rod(pot,hanger,.031,BRONZE,K.METAL,-1.,4)
		k.drum(pot,.276,.413,k.paint,K.TILE,.44,7)
		preload("../city_gardens/botany_street.gd").underplant(k,pot+Y*.157,.69,side+sign_z,LIME)
		for i in 3:
			var ray := X.rotated(Y,TAU*i/3.)
			var top := pot+Y*.16+ray*.51
			var end := top-Y*(.72+.16*i)
			stem(end,top,.033,.026,K.MOSS)
			spray(end,.196,i,K.MOSS,5)
		k.use(K.FRAME)
