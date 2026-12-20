# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each of the six hats shares a single surface with its pins, piping, folded
## ribbon and any occupational insignia.
const Loom := preload("loom.gd")
const LEATHER := Vector2(0,0)
const STRAW := Vector2(1,0)
const FELT := Vector2(2,0)
const RIBBON := Vector2(3,0)
const BRASS := Vector2(4,0)
const PETAL := Vector2(5,0)
const LEAF := Vector2(6,0)
const LINEN := Vector2(7,0)
const QUILL := Vector2(8,0)
var _form := Loom.new()

func hat(cut: String) -> ArrayMesh:
	match cut:
		"straw": _straw()
		"top": _top()
		"toque": _toque()
		"sage": _sage()
		"cap": _cap()
		_: _band()
	return _form.done()

func _rim(rows: Array, dye: String, kind: Vector2, flatten := .94, roll := .0, tilt := .0, x_tilt := .0) -> void:
	const N := 52
	var tint := Color(dye).srgb_to_linear()
	var weave := .0
	for j in rows.size():
		var radius: float = rows[j][0]
		var level: float = rows[j][1]
		var shade: float = rows[j][2] if rows[j].size()>2 else 1.
		if j: weave += Vector2(radius-rows[j-1][0],level-rows[j-1][1]).length()
		for i in N:
			var u := float(i)/N
			var phi := TAU*u-PI
			var offset := roll*smoothstep(140.,213.,radius)*(.45*cos(2.*phi)+.23*cos(5.*phi))
			var x := radius*sin(phi)
			var z := radius*cos(phi)*flatten
			var y := level + offset + tilt*z + x_tilt*x
			var pigment := Color(tint.r*shade,tint.g*shade,tint.b*shade)
			_form.vertex(Vector3(x,y,z),pigment,Vector2(u,weave),kind)
	_form.close(N,rows.size())

func _straw() -> void:
	# The brim has a warm underside and a rolled hem. A slight buckle
	# along its front edge keeps it from looking lathe-perfect in profile.
	_rim([[.2,211],[79,210],[112,206],[127,201],[139,189],[146,168],[151,146],[157,99,.82],[164,93,.9],
		[201,85],[224,77],[231,75],[233,72],[233,68,.93],[231,65,.79],[225,65,.64],[192,71,.49],[146,83,.45],[121,91,.46]],
		"edb85f",STRAW,.948,17.,.138,-.032)
	_rim([[151,158,.66],[154,157],[155,152],[158,129],[163,109],[164,102],[158,100,.63]],
		"ab4929",RIBBON,.948,0.,.138,-.032)
	_rim([[155,150],[157,146],[157,143]],"d67335",RIBBON,.948,0.,.138,-.032)
	_rim([[160,119],[163,116],[164,107],[163,106]],"efad4b",RIBBON,.948,0.,.138,-.032)
	var n := Vector3(-.39,.22,.91).normalized()
	var facing := Basis.looking_at(-n,Vector3.UP)
	var origin := Vector3(-77,143,136)
	for i in 2:
		var angle := .64 if i==0 else -.23
		var leaf_axis := facing * Basis(Vector3.BACK,angle)
		_form.ellipsoid(origin-leaf_axis.x*31.,Vector3(33.,12.-2.*i,4.),Color("58702d" if i else "63812c").srgb_to_linear(),LEAF,leaf_axis)
	for i in 6:
		var petal_axis := facing * Basis(Vector3.BACK,TAU*i/6.+.13)
		var span := Vector3(9.8,15.,6.)
		_form.ellipsoid(origin+petal_axis.y*17.+n*5.,span,Color("fff6d9").srgb_to_linear(),PETAL,petal_axis,12)
	_form.ellipsoid(origin+n*11.,Vector3(11.,11.,8.),Color("ffa900").srgb_to_linear(),PETAL,facing,14)

func _top() -> void:
	_rim([[.2,210,.73],[89,208,.78],[109,210,.86],[123,215],[134,215],[141,211],[144,204],[146,193],[146,138],[151,104],[156,96,.75],
		[181,92,.74],[191,95,.86],[196,101],[199,104],[202,104],[204,101],[205,94],[202,87,.86],[197,84,.7],[173,79,.67],[117,85,.58]],
		"302b43",FELT,.91,0.,.108,.013)
	_rim([[145,143,.58],[149,142],[150,135],[157,107],[158,102],[156,98,.62]],"872931",RIBBON,.914,0.,.108,.013)
	_rim([[151,135],[152,134],[153,131]],"d98c47",RIBBON,.914,0.,.108,.013)
	_rim([[157,108],[159,106],[159,103]],"592438",RIBBON,.914,0.,.108,.013)
	var n := Vector3(.43,.13,.89).normalized()
	var frame := Basis.looking_at(-n, Vector3.UP)
	var here := Vector3(83,142,125)
	_form.ellipsoid(here, Vector3(24.,24.,6.),Color("e9a449").srgb_to_linear(),BRASS,frame,20)
	_form.ellipsoid(here+n*4., Vector3(20.,20.,4.),Color("733d25").srgb_to_linear(),LEATHER,frame,20)
	for i in 2:
		var a := frame * Basis(Vector3.BACK,-.84 if i else .50)
		var center := here+n*8.+a.y*5.
		_form.ellipsoid(center, Vector3(4.3,11.3,2.),Color("ffd16b").srgb_to_linear(),BRASS,a,12)
	_form.ellipsoid(here+n*8.-frame.y*7., Vector3(1.56,6.,2.),Color("ffca67").srgb_to_linear(),BRASS,frame,10)

func _band() -> void:
	_rim([[101,111],[113,107],[120,100],[135,79],[143,63],[144,57],[142,55,.79],[131,56,.5]],
		"b51527",RIBBON,.953,0.,.014,-.036)
	_rim([[118,104],[120,101],[125,96]],"de2825",RIBBON,.953,0.,.014,-.036)

## Bifocals sit below a smiling arch. Open eyes get full-size spectacles
## whose temples pass beside the eye, instead of halfway across the pupil.
func frames(reading: bool, glass := false) -> ArrayMesh:
	var gold := Color("e9ad46").srgb_to_linear()
	var edge := Color("924d28").srgb_to_linear()
	var r := 20.2 if reading else 35.
	for s:float in [-1.,1.]:
		var pupil := Vector3(44.*s,-27.,153.) if reading else Vector3(63.*s,-9.,145.)
		var frame := Basis(Vector3.UP,s*(.26 if reading else .364))
		frame *= Basis(Vector3.RIGHT,-.09 if reading else -.035)
		if glass:
			_form.ellipsoid(pupil,Vector3(r,r,2.),Color.WHITE,Vector2.ZERO,frame,24)
			continue
		for i in 29:
			var theta := TAU*i/28.
			var radial := frame.x*cos(theta) + frame.y*sin(theta)
			var c := pupil + radial*r
			for j in 6:
				var phi := TAU*j/6.
				var pos := c + 2.3*(radial*cos(phi)+frame.z*sin(phi))
				_form.vertex(pos,gold if j<4 else edge,Vector2.ZERO,BRASS)
		_form.close(6,29)
		var hinge := pupil + s*r*frame.x
		_form.ellipsoid(hinge,Vector3(3.6,3.2,3.1),gold,BRASS,frame,8,true)
		var bow := PackedVector4Array([Vector4(hinge.x,hinge.y,hinge.z,2.25)])
		if reading: bow.append(Vector4(92.*s,-24,126,2.2))
		bow.append(Vector4(126.*s,-14,96,2.36))
		bow.append(Vector4(158.*s,-14,41,.58))
		_form.sweep(bow,edge,BRASS,Vector3.UP,1.,3,6)
	if not glass:
		var z := 158. if reading else 157.
		var y := -26. if reading else -9.
		var span := 24. if reading else 31.
		_form.sweep([Vector4(-span,y,z,2.4),Vector4(-13,y+9.,z+4.,2.4),Vector4(0,y+11.,z+5.,2.3),Vector4(13,y+9.,z+4.,2.4),Vector4(span,y,z,2.4)],gold,BRASS,Vector3.UP,1.,3,8)
	return _form.done()

func _toque() -> void:
	# Rounded crown with tucked linen pleats gathered into a stiff band.
	const N := 84
	var pastry := Color("fff5e5").srgb_to_linear()
	var rows := [[.3,244],[54,244],[95,241],[132,232],[161,215],[179,194],[184,171],[178,153],[161,138],[150,124],[121,118]]
	for row: Array in rows:
		var r: float = row[0]
		var gathering := smoothstep(60.,174.,r)
		for i in N:
			var t := TAU*i/N
			var phase: float = 11.*t + sin(5.*t)*.38 + row[1]*.016
			var fold := .78*sin(phase)+.22*cos(2.*phase)
			var radius := r*(1.+gathering*(.072*fold+.026*cos(3.*t-.31)))
			var x := radius*sin(t)
			var z := radius*cos(t)*.954
			var y: float = row[1] + z*.081 - x*.036 + 6.*gathering*fold
			var col := pastry.darkened(.14*gathering*(1.-fold))
			_form.vertex(Vector3(x,y,z),col,Vector2(float(i)/N,244.-row[1]),LINEN)
	_form.close(N,rows.size())
	_rim([[138,139],[149,140],[153,137],[155,132],[158,125],[164,94],[165,81],[163,78,.92],[139,79,.73]], "fff3df",LINEN,.958,0.,.123,-.027)
	_rim([[156,131],[157,130],[158,127],[156,126]],"dcc9a7",RIBBON,.958,0.,.123,-.027)
	_rim([[161,95],[166,93],[167,89],[166,86],[164,85]],"f1dfc5",RIBBON,.958,0.,.123,-.027)
	# A stitched ear of wheat sits at the baker's temple.
	var frame := Basis.looking_at(-Vector3(-.39,.13,.91).normalized(),Vector3.UP)
	frame *= Basis(Vector3.BACK,.48)
	var center := Vector3(-66,129,143)
	var grain := Color("c28239").srgb_to_linear()
	_form.ellipsoid(center,Vector3(1.2,21.,1.5),grain,RIBBON,frame,8,true)
	for j in 3:
		for side: float in [-1.,1.]:
			var leaf := frame*Basis(Vector3.BACK,-side*.64)
			var at := center+frame.x*side*4.+frame.y*(-8.+7.*j)+frame.z*1.
			_form.ellipsoid(at,Vector3(2.6,6.,1.8),grain,RIBBON,leaf,8,true)
	_form.ellipsoid(center+frame.y*14.,Vector3(3.,6.,1.8),grain,RIBBON,frame,8,true)

func _sage() -> void:
	# The centre of each tier follows the bend of the tip. The long side
	# of the brim curls up to leave the alchemist's hand and face clear.
	var rows := [[.3,231,149,1.99],[5,237,139,1.73],[11,243,124,1.43],[21,242,101,1.05],
		[31,236,79,.83],[42,228,57,.62],[57,211,38,.35],[76,195,23,.16],
		[105,174,10,0],[125,154,1,0],[135,137,0,0],[145,112,0,0],[151,90,0,0],[146,81,0,0]]
	var base := Color("244c52").srgb_to_linear()
	const N := 52
	for row: Array in rows:
		for i in N:
			var t := TAU*i/N
			var tilt := smoothstep(80.,155.,row[0])
			var r: float = row[0]*(1.+.026*cos(3.*t)+.012*cos(7.*t))
			var x: float = row[2]+r*sin(t)*cos(row[3])
			var z := r*cos(t)*.951
			var y: float = row[1]-r*sin(t)*sin(row[3])+(z*.09+x*.02+5.*sin(4.*t))*tilt
			var col := base.darkened(.10+.066*sin(t*3.))
			_form.vertex(Vector3(x,y,z),col,Vector2(float(i)/N,254.-row[1]),FELT)
	_form.close(N,rows.size())
	_rim([[136,105,.65],[158,102,.75],[179,97,.84],[205,85],[220,81],[229,82],[234,80],[233,74],[218,69,.78],[180,81,.69],[138,91,.61]],
		"244c52",FELT,.94,25.,.083,-.025)
	_rim([[232,79],[235,78],[235,76],[232,75]],"daa155",LEATHER,.94,25.,.083,-.025)
	_rim([[120,144,.71],[147,143],[152,136],[161,109],[162,103],[159,99,.65]],"953f27",RIBBON,.956,0.,.102,-.01)
	_rim([[151,137],[153,135],[155,132]],"e6a05c",LEATHER,.956,0.,.102,-.01)
	_rim([[158,114],[163,112],[164,108]],"d58646",LEATHER,.956,0.,.102,-.01)
	_feather()
	var gem := Vector3(-97,134,126)
	var frame := Basis.looking_at(-Vector3(-.53,.12,.84).normalized(),Vector3.UP)
	_form.ellipsoid(gem,Vector3(18.,20.,6.),Color("d89738").srgb_to_linear(),BRASS,frame,16)
	_form.ellipsoid(gem+frame.z*4.,Vector3(13.,16.,6.),Color("167f77").srgb_to_linear(),LEATHER,frame,16)

func _feather() -> void:
	# Asymmetric notches cut into both vanes. An ivory rachis follows
	# the same arc as the raised centre of the feather.
	const N := 10
	const ROWS := 26
	var spine := PackedVector4Array()
	for j in ROWS+1:
		var u := float(j)/ROWS
		var axis := Vector3(-94.-120.*u,135.+159.*u-50.*u*u,125.-68.*u+8.*sin(PI*u))
		var width := Vector3(.74,.64,-.23).normalized()
		var front := Vector3(-.31,.07,.96).normalized()
		var span := maxf(.23,pow(sin(PI*u),.72)*24.)
		if j%2==0:
			var center := axis+front*3.4
			spine.append(Vector4(center.x,center.y,center.z,2.25-2.1*u))
		for i in N:
			var a := TAU*i/N
			var side := -sin(a)
			var notch := .46 if (side>.0 and j in [8,18,21]) or (side<.0 and j in [14,16,22]) else 1.
			var p := axis+width*side*span*notch+front*minf(span,3.4)*cos(a)
			var tint := Color("ffb83b") if side<.0 else Color("eb7e30")
			if j in [17,18,22,23]: tint = Color("ffe4a5")
			_form.vertex(p,tint.srgb_to_linear(),Vector2(side,u),QUILL)
	_form.close(N,ROWS+1)
	_form.sweep(spine,Color("fff0cb").srgb_to_linear(),QUILL,Vector3.BACK,1.,1,6,.0,true)

func _cap() -> void:
	# A short, leather peak rolled down at the front, a raised cloth
	# crown, a gold chin cord and the port authority's enamel leaf pin.
	_rim([[.2,177],[79,178],[128,171],[157,160],[174,149],[176,141],[174,129],[161,109,.88],[143,102,.69]],
		"346778",FELT,.953,0.,.101,.008)
	_rim([[171,139],[177,138],[178,134],[176,131]],"dbb575",RIBBON,.953,0.,.101,.008)
	_rim([[145,118],[159,119],[163,114],[166,82],[164,76],[141,77,.79]],"1a3444",FELT,.955,0.,.109,.01)
	const N := 52
	var rows := [[.0,91],[.16,94],[.64,99],[.96,101],[1.,99],[.995,94],[.98,91],[.84,90],[.0,83]]
	for j in rows.size():
		for i in N:
			var t := TAU*i/N
			var lip: float = rows[j][0]
			var peak := pow(maxf(0.,cos(t)),2.4)
			var r := 158.+lip*(10.+62.*peak)
			var y: float = rows[j][1]+.101*cos(t)*r-45.*peak*lip
			var col := "d4a057" if j==4 else ("192636" if j<4 else "141c27")
			_form.vertex(Vector3(r*sin(t),y,.951*r*cos(t)),Color(col).srgb_to_linear(),Vector2.ZERO,LEATHER)
	_form.close(N,rows.size())
	var gold := Color("e4aa54").srgb_to_linear()
	var cord := PackedVector4Array()
	for j in 17:
		var t := lerpf(-1.1,1.1,float(j)/16.)
		var y := 116.-3.*cos(t)
		cord.append(Vector4(168.*sin(t),y,165.*cos(t),3.3))
	_form.sweep(cord,gold,BRASS,Vector3.UP,1.,2,8)
	for s: float in [-1.,1.]:
		var frame := Basis(Vector3.UP,s*1.1)
		_form.ellipsoid(Vector3(148.*s,114.,75.),Vector3(9.,9.,4.),gold,BRASS,frame)
	var pin := Vector3(0.,151.,161.)
	_form.ellipsoid(pin,Vector3(25.,27.,7.),gold,BRASS,Basis.IDENTITY,18)
	_form.ellipsoid(pin+Vector3.BACK*4.,Vector3(21.,23.,6.),Color("143d43").srgb_to_linear(),LEATHER,Basis.IDENTITY,18)
	for s: float in [-1.,1.]:
		var frame := Basis(Vector3.BACK,-.62*s)
		var p := pin+frame.y*11.+Vector3(0.,-4.,10.)
		_form.ellipsoid(p,Vector3(5.,11.,2.7),Color("f5ce78").srgb_to_linear(),BRASS,frame)
	_form.ellipsoid(pin+Vector3(0.,-9.,11.),Vector3(1.6,7.,2.),gold,BRASS,Basis.IDENTITY,8)
