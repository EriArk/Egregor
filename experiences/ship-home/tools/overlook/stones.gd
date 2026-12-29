# SPDX-License-Identifier: GPL-3.0-or-later
extends "loom.gd"
## Weathering, pressure and cleavage shape three very different stones.
const SLATE := Color("32345c")
const AMETHYST := Color("9041c6")
const ICE := Color("52f6ff")
const LILAC := Color("ffa4f3")
const SEA := Color("237fbb")
const BASALT := Color("282031")
const HOT := Color("ff9229")
const OXIDE := Color("9b3628")
const STRAW := Color("ffdd78")
const SAND := Color("eeb264")
const SHALE := Color("733339")
const CHALK := Color("fff0b7")

# The inner and outer faces of a split geode meet at its blue and rose
# bands. Thin inward-growing prisms stop short of the floating opals.
func _geode() -> void:
	for i in 23:
		var a := lerpf(-.76,3.83,i/22.)
		var f := Vector3(-cos(a),-sin(a),.12*cos(a*2.))
		var r := .74+.08*sin(a*4.1)+rand(-.06,.09)
		for j in 11:
			var u: float = [1.,1.24,1.39,1.46,1.26,1.09,.98,.86,.71,.68,1.][j]
			var t: float = [-.39,-.35,-.19,.06,.24,.33,.29,.36,.21,-.22,-.39][j]
			var tint: Color = [AMETHYST,SLATE,SEA,SLATE,AMETHYST,LILAC,AMETHYST,ICE,SEA,ICE,AMETHYST][j]
			var shine: float = [.12,.0,.12,.0,.09,.49,.17,.68,.28,.42,.12][j]
			vertex(source+f*(r*u)+Z*t,tint.darkened(rand(.0,.17)),shine,0.)
		if i: join(11,false)
	# Close both broken tips with rough facets; x/y cover the bevels.
	for i in 2:
		var end := i*22*11
		for j in range(1,9):
			tri(end,end+j,end+j+1)
	for j in 21:
		var a := lerpf(-.64,3.67,j/20.)
		var f := Vector3(-cos(a),-sin(a),0.)
		var p := source + f*.56 + Z*rand(-.17,.19)
		shard(p,p-f*rand(.13,.345)+Z*.11,rand(.047,.096),5,AMETHYST,
				ICE if j%3 else LILAC,.72,.51)

func prism(edge: bool) -> void:
	if not edge:
		source = Vector3(.0,1.53,.05)
		_geode()
		shard(-Y*.31,Y*.94,.65,7,SLATE,SEA,.12,.84)
	# Large sister blades, each with a distinct violet foot and icy tip.
	for i in (5 if edge else 14):
		var f := radial(i*2.4)
		var p := f*(.15 if edge else .48) - Y*.18
		var span := rand(.066,.13) if edge else rand(.12,.31)
		var h := rand(.31,.78) if edge else rand(.54,1.53)
		if not edge and i in [1,4]: h += 1.36
		var tint := LILAC if i%3==0 else ICE
		shard(p,p+f*(.18 if edge else .51)+Y*h,span,6,
				AMETHYST if i%2 else SEA,tint,.51,rand(.57,.85),i*.37)

func _oats(p: Vector3, size: float, count: int) -> void:
	for i in count:
		var ray := radial(i*2.4)
		var q := p + (ray*rand(.26,.79) + Y*rand(.27,.83))*size
		var arch := p+Y*size*.97+ray*.091
		leaf(p,arch,q,ray.cross(Y)*size*.073,SHALE,STRAW,.18,.94)
		if i%3: continue
		var tip := q + Y*size*.52
		stem([p,arch.lerp(q,.49),tip],[.016,.011,.007],SHALE,SAND,4,.82)
		leaf(tip-Y*.086,tip+Y*.18,tip+Y*.29+X*.13,ray.cross(Y)*.063,
				Color("da6528"),CHALK,.42,1.)

# Deflation scours a through-hole through each fin. Bulging sides have a
# dark inner lip and a thin, pale cap visible from either side of the pass.
func _flute(centre: Vector3, span: float, angle: float) -> void:
	var pivot := Basis(Y,angle)
	var first := pos.size()
	const N := 28
	const SECTION := 11
	for i in N+1:
		if i==N:
			for j in SECTION:
				var k := first+j
				vertex(pos[k],palette[k].linear_to_srgb(),effects[k].x,.0)
			join(SECTION)
			break
		var a := TAU*i/N
		var f := pivot*Vector3(.71*sin(a)+.14*cos(a),cos(a),0.)
		var r := 1.+sin(3.*a-.14)*.11+cos(5.*a)*.064+rand(-.051,.051)
		for j in SECTION:
			var u: float = [1.,.94,.83,.76,.62,.53,.49,.45,.52,.78,.93][j]
			var z: float = [.03,.27,.36,.35,.43,.36,.28,.09,-.22,-.31,-.22][j]
			var c: Color = [SHALE,SAND,SHALE,SAND,SAND,CHALK,STRAW,SHALE,SHALE,SAND,SHALE][j]
			var height := (.55+.45*cos(a))
			var dye := c.lerp(SHALE,rand(.0,.2)+.31*(1.-height))
			vertex(centre+(f*r*u+pivot.z*z)*span,dye,.48 if j==6 else .015,0.)
		if i: join(SECTION)

func steppe(edge: bool) -> void:
	if edge:
		_oats(-Y*.1,.71,9)
		shard(-Y*.18,Y*.25,.23,6,SHALE,SAND,.12,.85)
		return
	source = Vector3(.04,1.86,0.)
	_flute(source,1.21,.23)
	_flute(source-X*.62-Y*.82-Z*.39,.72,-.48)
	for i in 3:
		var p := -X*(i*.26)+Z*rand(-.19,.19)
		var size := 1.-i*.16
		for j in 10:
			var y: float = [-.31,.15,.23,.29,.55,.66,.76,.84,1.04,1.28][j]
			var r: float = [.7,.65,.61,.57,.53,.56,.5,.48,.42,.23][j]
			var c: Color = [SHALE,SHALE,SAND,OXIDE,SAND,SHALE,CHALK,SAND,OXIDE,SAND][j]
			for k in 10:
				var a := k*TAU/10.
				var belt := Vector3(sin(a)*r+.09*sin(y*4.),y,cos(a)*r*.78)
				belt.y += .082*cos(a*3.) + .061*sin(2.*a+i)
				vertex(p+belt*size,c.darkened(.17+.12*sin(a*5.+y)),.0,.0)
			if j: join(10)
	for i in 10:
		var f := radial(i*2.4)
		var cut := f*rand(.52,.88)-Y*.15
		shard(cut,cut+Y*rand(.21,.49),rand(.11,.23),5,SHALE,SAND,.02,.8,i)
	for i in 8:
		var ray := radial(i*.79)
		_oats(ray*.56-Y*.08,rand(.34,.72),7)

# Fractured clinker with a glowing tube inside it. No spherical fireballs
# or point lights. Cooling slabs retain a trace of molten rock at a seam.
func _chimney(p: Vector3, height: float, radius: float, n: int) -> void:
	var tilt := p*rand(.06,.43)
	var roof := PackedFloat32Array()
	var ribs := PackedFloat32Array()
	for i in n:
		roof.append(rand(.79,1.12))
		ribs.append(rand(.83,1.17))
	for j in 12:
		var u: float = [-.15,.20,.52,.61,.64,.71,.96,1.,.95,.82,.66,.66][j]
		var r: float = [1.44,1.12,.96,1.01,.94,1.04,1.12,.94,.71,.68,.57,.012][j]
		var c: Color = [BASALT,OXIDE,BASALT,OXIDE,HOT,OXIDE,BASALT,OXIDE,HOT,OXIDE,HOT,CHALK][j]
		var energy: float = [0.,.02,.0,.08,.91,.17,.01,.12,.95,.41,.87,1.36][j]
		for k in n:
			var axis := radial(-k*TAU/n)
			var y := u*height*lerpf(1.,roof[k],clampf(u,.0,1.))
			var at := p+tilt*u+axis*(radius*r*ribs[k])+Y*y
			vertex(at,c.darkened(.19 if k%3==0 else .0),energy,.0)
		if j: join(n)

func ember(edge: bool) -> void:
	if edge:
		_chimney(Vector3.ZERO,.31,.24,7)
		shard(X*.17-Y*.09,Y*.61+X*.34,.104,5,BASALT,HOT,.54)
		return
	source = Y*1.35
	_chimney(Vector3.ZERO,1.43,.56,15)
	for i in 10:
		var f := radial(i*2.4)
		var r := rand(.18,.29)
		var h := rand(.32,1.21)
		_chimney(f*.642,h,r,6)
		var p := f*.75-Y*.19
		var top := f*rand(.94,1.18)+Y*(h+rand(.18,.65))
		if i==1 or i==4: top.y+=.91
		shard(p,top,r*.74,6,BASALT,OXIDE if i%3 else HOT,.31,.76)
	for i in 9:
		var f := radial(i*2.4)
		var heel := f*.84 - Y*.14
		shard(heel,heel+Y*rand(.2,.46),rand(.11,.27),6,BASALT,OXIDE,.14,.83,i)
