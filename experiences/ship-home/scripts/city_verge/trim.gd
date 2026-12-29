# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Everything is cut on the two actual triangles of each panel. No decals,
## textures of our own, light nodes, or hidden blocking volumes in the beds.
const K = preload("../nearshore_arch/joinery.gd")
const Section = preload("survey.gd").Section
const Y := Vector3.UP
const JOINT := Color("494848")
const BRONZE := Color("cf975d")
var k: K
var leaf: Color
var sun: Color
var flower: Color
var drain: Color
var crossing: Color
var wood: bool
var serial := 0
var _a: PackedVector3Array
var _b: PackedVector3Array

func _init(kit: K, palette: Array) -> void:
	k = kit
	leaf = Color(palette[5])
	sun = Color(palette[6])
	flower = Color(palette[7])
	crossing = Color(palette[8])
	drain = Color("20363c").lerp(k.paint,.14)
	wood = k.kind in ["verge_residence","verge_utility"]

func finish(a: Section, b: Section) -> void:
	serial += 1
	_a = a.points
	_b = b.points
	var gate := (a.opening+b.opening)*.5
	var run := _a[2].distance_to(_b[2])
	var toe := _a[5].distance_to(_b[5])
	k.use(K.CARVING)
	if not _a[0].is_equal_approx(_b[0]):
		var cut := minf(.035,.027/_a[0].distance_to(_b[0]))
		_inlay(0,0.,cut,.015,.997,k.plaster.lerp(JOINT,.58),K.STONE)
	# A short cast grate over a dark continuous slot. At a meadow outlet
	# it runs all the way across the path. Brass studs mark the crossing.
	if run > .56 and (gate>.57 or serial%4==1):
		var n := clampi(ceili(run/.245),4,10)
		var pitch := (1. if gate>.57 else .45)/n
		for j in n:
			var start := (.0 if gate>.57 else .275)+j*pitch
			_inlay(2,start+.07*pitch,start+.76*pitch,.03,.97,
					BRONZE if j==0 else k.plaster.lightened(.11),K.METAL)
	if run > 1.18 and (serial%6==2 or gate>.76):
		var w := .37/run
		_inlay(1,.5-w,.5+w,.03,.97,drain,K.STONE)
		_inlay(1,.5-w*.76,.5+w*.76,.23,.77,k.light,K.LIT,.016)
	if gate>.65:
		var boards := 5 if wood else 2
		for j in range(1,boards):
			var t := float(j)/boards
			for band in [4,5]:
				_inlay(band,t-.005,t+.005,.01,.97,JOINT,K.STONE)
	elif gate<.36 and toe>1.12 and minf(a.width,b.width)>2.65:
		# Long groups with gaps for maintenance, never a hedge around
		# the entire district. Stems disappear first, the mass stays.
		if serial%7 not in [0,4]:
			_bower()
		else:
			_reeds(.35,-.32,.36)

# t follows the kerb, u runs outwards across a band. Interpolate with
# the same p-r diagonal as the floor even when the two widths differ.
func _on(band: int, t: float, u: float) -> Vector3:
	var p := _a[band]
	if t>=u:
		return p + (_b[band]-p)*t + (_b[band+1]-_b[band])*u
	return p + (_a[band+1]-p)*u + (_b[band+1]-_a[band+1])*t

func _inlay(band: int, begin: float, end: float, lo: float, hi: float,
		dye: Color, trade: int, lift := .009) -> void:
	var y := Y*lift
	k.face(_on(band,begin,lo)+y,_on(band,end,lo)+y,
			_on(band,end,hi)+y,_on(band,begin,hi)+y,dye,trade)

func _bed(t: float, side: float) -> Vector3:
	return _on(4,t,1.+side) if side<0. else _on(5,t,side)

func _bower() -> void:
	k.use(K.FRAME)
	var phase := float((serial*7)%13)/13.
	var t := .42+.16*phase
	var side := .14*sin(serial*2.1)
	var height := .26+.21*phase
	var length := .365+.043*cos(serial*3.)
	var dye := leaf.lerp(sun,.16+.39*phase)
	var tip := _bed(t+.035,side)+Y*height
	var feet := PackedVector3Array()
	var crown := PackedVector3Array()
	for i in 6:
		var d := Vector2.from_angle(TAU*i/6.+phase*.44)
		var spread := Vector2(d.x*length,d.y*(.49+.12*phase))
		feet.append(_bed(t+spread.x,side+spread.y)-Y*.045)
		crown.append(_bed(t+spread.x*.72,side+spread.y*.68)+Y*(height*(.54+.09*d.y)))
	for i in 6:
		var j := (i+1)%6
		k.face(feet[i],feet[j],crown[j],crown[i],dye.darkened(.18),K.LEAF)
		k.face(crown[i],crown[j],tip,tip,dye.lerp(sun,.22+.11*(i%2)),K.LEAF)
	k.use(K.CARVING)
	_reeds(t,side-.27,height+.16)
	if serial%3==1:
		_reeds(.79,.3,.38,3)

func _reeds(t: float, side: float, height: float, blades := 6) -> void:
	# Curled sword leaves picked out against the darker water edge.
	var root := _bed(t,side)
	for i in blades:
		var d := Vector2.from_angle(i*2.4+.47*serial)
		var h := height*(.75+.25*d.y)
		var fan := _bed(t+.17*d.x,side+.29*d.y)
		var point := fan+Y*h
		var a := root.lerp(fan,.31)+Y*h*.56
		var blade := (fan-root).cross(Y).normalized()*.055
		var tone := sun if i%2==0 else leaf.lightened(.24)
		k.face(root-Y*.015,a-blade,point,a+blade,tone,K.LEAF)
		if i%2==0 and serial%3!=0:
			var p := point-Y*.035
			var front := Vector3(blade.z,0,-blade.x)
			k.face(p-blade,p+front,point+Y*.056,p-front,flower,K.LEAF)
			k.face(p+blade,p-front,point+Y*.056,p+front,flower.lightened(.16),K.LEAF)
