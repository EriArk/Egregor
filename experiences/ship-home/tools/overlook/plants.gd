# SPDX-License-Identifier: GPL-3.0-or-later
extends "loom.gd"
## Orchard blossom, amber fans, night lilies and rain pitchers. +X faces
## the opening on the left bank. Models are turned, never negatively scaled.
const BARK := Color("4c2133")
const ROOT := Color("302438")
const FERN := Color("176452")
const JADE := Color("9bdf70")
const ROSE := Color("ff7992")
const CREAM := Color("fff6ce")
const CITRON := Color("ffb82e")
const LAPIS := Color("30367b")
const POOL := Color("0a746e")
const AQUA := Color("62fff1")
const PEARL := Color("d5ffee")
const INDIGO := Color("794393")
const RED := Color("9e1a49")
const COPPER := Color("ed5325")
const STRAW := Color("ffd260")

func _tuft(p: Vector3, size: float, n: int, base: Color, tip: Color) -> void:
	for i in n:
		var axis := radial(i*2.39996+.27)
		var end := p+(axis*rand(.45,.96)+Y*rand(.29,1.07))*size
		leaf(p,p+(axis*.32+Y)*size,end,axis.cross(Y)*size*rand(.11,.25),
				base,tip.lerp(base,rand(0.,.41)),.07)

func _roots(dark: Color, light: Color) -> void:
	for i in 7:
		var f := radial(i*.88)
		var side := f.cross(Y)
		stem([-Y*.2+f*rand(.62,.9),f*.48+side*.04+Y*.075,f*.18+Y*.27,Y*.76],
				[.059,.092,.135,.084],dark,light,6)
		_tuft(f*.47-Y*.08,rand(.23,.46),4,dark,light)

func _flower(p: Vector3, normal: Vector3, r: float) -> void:
	var pose := Basis(Quaternion(Y,normal.normalized()))
	var n := pose.y
	for j in 5:
		var f := pose*radial(j*TAU/5.)
		var side := f.cross(n)
		var start := pos.size()
		var petal := p+(f*.69+n*.38)*r
		vertex(p,ROSE,.05,.63)
		vertex(petal-side*.41*r,ROSE.lerp(CREAM,.52),.11,.67)
		vertex(petal-n*.19*r,ROSE,.08,.67)
		vertex(petal+side*.41*r,CREAM,.15,.67)
		vertex(p+(f*1.11+n*.26-side*.23)*r,CREAM,.21,.76)
		vertex(p+(f*1.08+n*.22+side*.23)*r,CREAM,.21,.76)
		tri(start,start+1,start+2)
		tri(start,start+2,start+3)
		tri(start+1,start+4,start+2)
		tri(start+2,start+4,start+5)
		tri(start+2,start+5,start+3)
	for j in 3:
		var spread := .38*r if j==1 else .04*r
		ring(p+n*.2*r*j,pose.x*spread,pose.z*spread,CITRON,6,.58,.59)
		if j:join(6)

func _crown(p: Vector3, tint: Color, angle: float) -> void:
	# Scalloped clumps, dark at the base. Variation is analytic so a
	# change in their detail does not alter a later tree's silhouette.
	for j in 5:
		var r: float = [.035,.24,.36,.29,.029][j]
		var y: float = [-.24,-.15,.015,.17,.23][j]
		for k in 7:
			var a := k*TAU/7.+angle
			var f := radial(a)
			var h := y+r*.21*sin(a*4.+j*.81)
			var q := p+f*(r*(1.+.18*sin(5.*a)))+Y*h
			var dye := FERN.lerp(tint,j*.23).lightened(.08+.07*cos(3.*a))
			vertex(q,dye,.012,.49)
		if j:join(7)

func orchard(edge: bool) -> void:
	if edge:
		_tuft(-Y*.08,.51,9,FERN,JADE)
		stem([-Y*.07,Y*.23+X*.08,Y*.45],[.035,.022,.018],FERN,JADE,4,.8)
		_flower(Y*.45,Y+Z*.6,.18)
		return
	_roots(ROOT,FERN)
	# A knotted trunk and a low crook, with several forks above the light.
	var crook := Vector3(-.11,1.21,.05)
	var fork := Vector3(.12,1.91,0.)
	stem([-Y*.28,Y*.14,X*.1+Y*.69,crook,Vector3(-.04,1.68,0.),fork,Y*2.65],
			[.48,.31,.199,.181,.162,.14,.06],BARK,Color("a56734"),10)
	for j in 4:
		var f := radial(j*PI*.5)
		stem([f*.38-Y*.19,f*.26+Y*.18,f*.15+X*.10+Y*.64,crook+f*.13,fork+f*.08],
				[.057,.078,.061,.052,.041],Color("612e39"),Color("ce8151"),5)
	source = Vector3(.88,2.14,.06)
	for i in 8:
		var a := i*2.4
		var f := radial(a)
		var p := f*rand(.52,.86)+Y*(1.89+.188*i)
		if i==0: p = source
		if i==7: p = Vector3(-.06,3.37,.01)
		var foot := crook if i<3 else fork
		stem([foot,foot.lerp(p,.52)-Y*.19,p-Y*.21,p],
				[.096,.077,.058,.021],BARK,Color("a96e47"),6,.23)
		for j in 3:
			var q := p+radial(a+j*2.12)*.213+Y*rand(-.13,.04)
			var tint := Color("338253").lerp(JADE,rand(.04,.68))
			_crown(q,tint,a-j)
		for j in 8:
			var ray := radial(a+j*.79)
			var root := p+ray*.19
			leaf(root,root+ray*.3+Y*.45,root+ray*.43+Y*rand(-.21,.4),
					ray.cross(Y)*.145,FERN,JADE.lerp(CREAM,rand(0.,.45)),.1,.83)
		for j in 3:
			var ray := radial(a+j*2.1)
			var normal := (Y*rand(.27,1.6)+ray).normalized()
			_flower(p+ray*.36+Y*.143,normal,rand(.15,.23))
		# Pendent racemes at the lower branches.
		if i%2==0:
			var q := p+f*.3
			stem([q,q-Y*.54],[.017,.009],FERN,CITRON,4,.8,.11)
			for j in 6:
				var ray := radial(j*2.4)
				var base := q-Y*(.24+.047*j)
				leaf(base,base+ray*.18-Y*.041,base+ray*.122-Y*.146,
						ray.cross(Y)*.072,ROSE,CITRON,.33,.75)
			oval(q-Y*.54,Vector3(.044,.063,.044),CITRON,.44,.74,Basis.IDENTITY,5)

# Corrugations run from the petiole right out to the split margin.
func _fan(p: Vector3, size: float, turn: Basis, tone: float) -> void:
	var under := BARK.lerp(RED,.46)
	var middle := RED.lerp(COPPER,tone)
	var rim := COPPER.lerp(STRAW,tone)
	for j in 21:
		var a := (j-10)*.121
		var f := turn*Vector3(sin(a),cos(a),.09)
		var h := (1.-.14*absf(a)-.15*exp(-a*a*41.))*rand(.91,1.02)
		var ridge := .042 if j%2 else -.042
		for k in 5:
			var u: float = [.0,.29,.77,.94,1.][k]
			var dye: Color = [under,middle.darkened(.26),middle,rim,CREAM.lerp(rim,.24)][k]
			var curl := turn.z*(ridge*u-.24*u*u+.094*sin(a*3.)*u)
			vertex(p+(f*h*maxf(.025,u)+curl)*size,dye.lightened(.13 if j%2 else .0),
					u*u*.25, .22+.77*u)
		if j: join(5,false)

func autumn(edge: bool) -> void:
	if edge:
		_tuft(-Y*.06,.31,7,RED,CITRON)
		_fan(Y*.053,.44,Basis(X,.51),.83)
		return
	_roots(BARK,COPPER)
	var fork := Vector3(-.11,.97,0.)
	stem([-Y*.26,Y*.04,fork,Vector3(.03,1.59,.01),Y*2.23],
			[.34,.29,.16,.12,.05],BARK,RED,9)
	for i in 9:
		var f := radial(i*2.4)
		var tip := f*(.54-.02*i)+Y*(.77+.177*i)
		if i==8:tip = Vector3(-.04,2.41,-.09)
		var a := Y*.36 if i<4 else fork
		stem([a,a.lerp(tip,.48)-Y*.19,tip],[.091,.072,.018],BARK,STRAW,6,.46)
		var turn := Basis(Y,-i*2.4)*Basis(Z,-rand(.1,.78))*Basis(X,rand(-.64,.64))
		_fan(tip,rand(.67,.96),turn,rand(.1,.91))
		if i==6: source = tip
		if i%2==0:
			var knot := tip-Y*.1
			stem([tip,knot,knot-Y*.45+f*.16],[.025,.016,.008],BARK,CITRON,5,.69)
			for k in 6:
				var q := knot-Y*.068*k+f*.026*k
				var side := radial(k*2.4)
				leaf(q,q+side*.16-Y*.08,q+side*.07-Y*.22,
						side.cross(Y)*.066,RED,STRAW,.46,.9)

# Each hooded petal carries a second shape in UV. The attached roots stay
# still while the tips part, bend back and reveal the anthers underneath.
func _petal(a: float, r: float, outer: bool) -> void:
	var f := radial(a)
	var side := f.cross(Y)
	var first := pos.size()
	var dye := INDIGO if outer else POOL
	var lip := Color("ffa0df") if outer else AQUA
	for j in 8:
		var u: float = j/7.
		var half_width := (.032+.26*pow(sin(u*PI),.79))*r
		var radius := (.083+.2*sin(u*PI)+.135*u)*r
		var bend := (.18+.75*u)*r
		var closed := u*r
		var raised := (sin(u*2.78)*.47+.11*u)*r
		for k in range(-2,3):
			var ridge := (.5-.29*absf(k))*half_width
			var point := source + f*(radius+ridge) + Y*closed + side*half_width*k*.5
			var vein := .55 if k==0 else (.37 if absi(k)==2 else .04)
			var tint := LAPIS.lerp(dye,.78).lerp(lip,u*u).lerp(PEARL,vein*u)
			vertex(point,tint,.09+u*(.27+vein*.68),.24)
			bud.append(Vector2(bend-radius-.097*r,raised-closed))
		if j: join(5,false)
	assert(bud.size()==pos.size() and pos.size()==first+40)

func _pod(p: Vector3, h: float, axis: Vector3) -> void:
	var bulb := p+axis*h*.32+Y*h*.84
	stem([p,p+axis*h*.28+Y*h*.45,bulb],[.072,.056,.039],LAPIS,POOL,6,.43)
	for j in 5:
		var ray := radial(j*TAU/5.)
		leaf(bulb-Y*.089,bulb+ray*.32+Y*.24,bulb+ray*.081+Y*.45,
				ray.cross(Y)*.137,LAPIS,AQUA,.58,.48)
	oval(bulb+Y*.206,Vector3(.128,.24,.128),PEARL,.91,.46,Basis.IDENTITY,7)

func fen(edge: bool) -> void:
	if edge:
		_tuft(-Y*.09,.39,9,LAPIS,POOL)
		_pod(-Y*.09,.33,X)
		return
	source = Y*1.46
	for i in 5:
		var axis := radial(i*1.257)
		stem([-Y*.21+axis*.44,Y*.33+axis*.22,Y*.87+axis.rotated(Y,.84)*.19,source],
				[.143,.12,.08,.051],LAPIS,POOL,6,.18,.14)
	_tuft(-Y*.08,1.08,21,INDIGO,POOL)
	for i in 5:
		var f := radial(i*1.257)
		_pod(f*.31-Y*.13,rand(.72,1.38),f)
	for j in 11:
		var f := radial(j*TAU/11.)
		var top := source+f*rand(.19,.37)+Y*rand(.51,.86)
		stem([source,source+f*.21+Y*.42,top],[.028,.018,.012],INDIGO,AQUA,5,.21,.48)
		oval(top,Vector3(.052,.107,.052),PEARL,1.1,.3,Basis.IDENTITY,5)
	oval(source+Y*.33,Vector3(.22,.35,.22),Color("8fffe2"),.84,.17,Basis.IDENTITY,8)
	bud.resize(pos.size())
	for i in 8:
		_petal(i*TAU/8.,1.24,true)
		_petal((i+.5)*TAU/8.,.94,false)

# Pitchers have a continuous inside wall and an everted lip. Every ring
# follows the bent neck, including the recessed water surface at its end.
func _pitcher(p: Vector3, h: float, f: Vector3, stretch: float, big: bool) -> void:
	var top := p+Y*h+f*stretch
	var neck := top-Y*(.47*h*.5)-f*.17
	var broad := .33 if big else .143
	stem([p,p+Y*h*.36+f*.31*stretch,neck],
			[broad*.44,broad*.26,broad*.25],FERN,Color("b6e16c"),7,.57)
	for i in 4:
		var foot := p.lerp(neck,.35+.067*i)
		var ray := f.rotated(Y,i*2.4)
		leaf(foot,foot+ray*.34+Y*.73,foot+ray*.61+Y*.34,ray.cross(Y)*.074,
				FERN,JADE,.15,.91)
	var turn := Basis(f.cross(Y),-.26)
	var y := turn.y
	var wall := Color("f66a43")
	var crest := Color("fff5ac")
	var n := 17 if big else 9
	var flare := 1.3 if big else .95
	for j in 10:
		var u: float = [-.13,.24,.58,.74,.88,1.,.97,.81,.61,.57][j]
		var w: float = [.22,.41,.56,.51,.81,1.,.84,.57,.41,.015][j]
		var dye: Color = [FERN,JADE,CITRON,wall,ROSE,crest,wall,RED,POOL,AQUA][j]
		for k in n:
			var a := k*TAU/n
			var ray := turn*radial(a)
			var rim := y*(.074*cos(a*4.)+.11*sin(a))*broad*w
			var q := neck.lerp(top,u)+ray*broad*w*flare+rim
			vertex(q,dye.lightened(.19 if k%2 else .0),.05+u*u*.38,.54+.35*u)
		if j: join(n)
	if big:
		source = top
		for i in 9:
			var ray := turn*radial(TAU*(i+.5)/9.)
			var a := top+ray*.39
			leaf(a,a+ray*.14-Y*.07,a+ray*.06-Y*.245,ray.cross(Y)*.083,
					CITRON,ROSE,.34,.87)

func reed(edge: bool) -> void:
	if edge:
		_tuft(-Y*.08,.55,13,FERN,JADE)
		_pitcher(-Y*.09,.72,X,.13,false)
		return
	_tuft(-Y*.11,1.12,23,FERN,JADE)
	for i in 7:
		var f := radial(i*2.4)
		_pitcher(f*.27-Y*.2,rand(1.1,1.92),f,rand(.26,.58),false)
	_pitcher(-Y*.22,2.36,X,.24,true)
