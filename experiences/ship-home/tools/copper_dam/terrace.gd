# SPDX-License-Identifier: GPL-3.0-or-later
extends "cutter.gd"
## The terrace is a single level deck. Ornament is flush with the stone.
## Keep the spans between the four observation points entirely open.
var rng := RandomNumberGenerator.new()

func build(dest: String) -> int:
	rng.seed = 399103
	paving()
	entrance()
	rail(Z*(P.RAIL-.138),X,17.1,8,true)
	rail(Z*(P.BACK+.138),X,17.1,8,false)
	for s: float in [-1.,1.]:
		arcade(s)
		rail(X*s*(P.HALF+.138)+Z*1.5,Z,20.30,10,false)
	flush(dest,"terrace")
	return total

func floor_arc(p: Vector3, r: float, w: float, c: Color, n: int, a := 0., sweep := TAU) -> void:
	for i in n:
		var u := X.rotated(Y,a+i*sweep/n)
		var v := X.rotated(Y,a+(i+1)*sweep/n)
		quad(p+u*(r-w*.5),p+u*(r+w*.5),p+v*(r+w*.5),p+v*(r-w*.5),c)

func line(a: Vector3, b: Vector3, w: float, c: Color) -> void:
	var d := a.direction_to(b).cross(Y)*w*.5
	quad(a-d,a+d,b+d,b-d,c)

func paving() -> void:
	block(Vector3(0,-.57,1.50),Vector3(18.13,1.06,20.81),INK,.29)
	for k in 18:
		var z := P.RAIL+(k+.5)*1.10
		for j in 10+k%2:
			var start := maxf(-P.HALF,-P.HALF+(j-.5*(k%2))*1.66)
			var end := minf(P.HALF,-P.HALF+(j+1.-.5*(k%2))*1.66)
			var p := Vector3((start+end)*.5,-.016,z)
			var u := X*((end-start)*.5-.016)
			var v := Z*.535
			var c := SLAB if absf(p.x)>7.1 or k==0 or k==17 else TILE
			c = c.darkened(rng.randf_range(.0,.135))
			quad(p-u*.95-v*.93,p+u-v*.93,p+u+v,p-u*.95+v,c)
			var edge := c.lightened(.22)
			quad(p-u-v,p+u-v,p+u-v*.93,p-u-v*.93,edge)
			quad(p-u-v*.93,p-u*.95-v*.93,p-u*.95+v,p-u+v,c.darkened(.20))
	# Two chased channels between the gate and the spill. Short branches
	# terminate in the two service medallions, each on its own axis.
	for s: float in [-1.,1.]:
		for x: float in [1.61,6.77]:
			var a := Vector3(s*x,-.006,P.RAIL)
			var b := Vector3(s*x,-.006,P.BACK)
			line(a,b,.248,DEEP)
			line(a+Y*.004,b+Y*.004,.137,MALACHITE)
			for j: float in [-1.,1.]:
				var off := X*j*.096+Y*.005
				line(a+off,b+off,.021,BRASS)
			for k in 10:
				var p := a.lerp(b,(k+.5)/10.)+Y*.011
				quad(p-X*.104,p-Z*.176,p+X*.104,p+Z*.176,COPPER)
		var q: Vector3 = P.PLACES.clue if s<0. else P.PLACES.station
		var v := Vector3(s*1.63,-.005,q.z)
		var t := q-X*s*1.12-Y*.005
		line(v,t,.182,DEEP)
		line(v+Y*.005,t+Y*.005,.057,COPPER)
		var p := Vector3(7.77*s,0,-6.55)
		for i in 4:
			var centre := p+Z*(i*4.67)
			floor_arc(centre,.469,.085,PETROL,12)
			floor_arc(centre+Y*.005,.343,.052,COPPER,12)
			for j in 6:
				var e := X.rotated(Y,TAU*j/6.)
				line(centre+e*.11,centre+e*.26,.043,STONE)
	for name: String in P.PLACES:
		marker(P.PLACES[name],name)

func marker(p: Vector3, key: String) -> void:
	var o := p+Y*.005
	floor_arc(o,.877,.298,DEEP,32)
	floor_arc(o+Y*.003,1.053,.039,COPPER,32)
	floor_arc(o+Y*.004,.758,.041,BRASS,32)
	var c := LAMP if key in ["clue","door"] else AQUA
	for i in 16:
		var a := i*TAU/16.
		var u := X.rotated(Y,a)
		var v := Y.cross(u)
		var q := o+u*.91+Y*.012
		quad(q-u*.10,q-v*.056,q+u*.10,q+v*.056,c if i%2==0 else COPPER)
		if i%4==0:
			var e := o+u*1.113+Y*.007
			quad(e-u*.109,e-v*.072,e+u*.192,e+v*.072,BRASS)
	floor_arc(o+Y*.008,.625,.041,c,14,.27,PI-.54)
	# Rising tides repeated on the return pad and along the sill.
	for k in 2:
		var a := o-X*.397+Z*(.046+.131*k)
		for j in range(1,13):
			var b := o+X*((j/12.-.5)*.794)+Z*(.046+.131*k+.069*sin(j*PI/6.))
			line(a,b,.043,BONE)
			a = b

func entrance() -> void:
	var o := Vector3(0,2.98,P.ARCH)
	arch(o,4.04,.74,1.25,17,PALE)
	for s: float in [-1.,1.]:
		var foot := Vector3(4.08*s,0,P.ARCH)
		block(foot+Y*1.46,Vector3(.89,2.96,1.24),STONE,.14)
		block(foot+Y*.29,Vector3(1.19,.58,1.59),PETROL,.21)
		block(foot+Y*.62,Vector3(1.26,.13,1.63),BRASS,.22)
		block(foot+Y*2.81,Vector3(1.35,.36,1.61),MALACHITE,.19)
		block(foot+Y*3.04,Vector3(1.43,.13,1.71),COPPER,.21)
		for signum: float in [-1.,1.]:
			var p := foot+Z*signum*.62
			bar(p+Y*.66,p+Y*2.67,.29,.103,MALACHITE)
			bar(p+Y*.82,p+Y*2.54,.109,.129,LAMP)
		arc(o+Z*s*.56,3.71,.27,.41,JADE,24,0.,PI)
		arc(o+Z*s*.79,3.76,.061,.067,BRASS,24,0.,PI)
		arc(o+Z*s*.68,4.36,.094,.12,COPPER,24,0.,PI)
	for k in 9:
		var a := Y.rotated(Z,(k-4)*.33)
		gem(o+a*4.01-Z*.68,.146,.242,-.094,STATE)
	# A hanging lantern is above both the walker and the chase camera.
	var h := o+Y*3.77
	rod(h+Y*.36,h-Y*.28,.22,.13,RED)
	rod(h-Y*.28,h-Y*1.02,.51,.28,LAMP)
	rod(h-Y*1.02,h-Y*1.41,.37,.056,BRASS)
	coin(h-Y*.32,.56,.095,JADE,8,Y)

func rail(p: Vector3, d: Vector3, span: float, sections: int, front: bool) -> void:
	var a := p-d*span*.5
	var b := p+d*span*.5
	var y := .78 if front else 1.0
	bar(a+Y*.084,b+Y*.084,.31,.224,PETROL,Y)
	bar(a+Y*(y-.052),b+Y*(y-.052),.22,.153,PALE,Y)
	bar(a+Y*(y+.042),b+Y*(y+.042),.19,.059,COPPER,Y)
	bar(a+Y*(y*.51),b+Y*(y*.51),.054,.053,JADE,Y)
	for k in sections+1:
		var post := a.lerp(b,float(k)/sections)
		block(post+Y*y*.51,Vector3(.27,y,.27),PETROL)
		block(post+Y*(y+.091),Vector3(.36,.137,.36),COPPER,.06)
		if k%2 or (front and k==sections/2): continue
		coin(post+Y*(y+.167),.193,.065,JADE,8,Y)
		rod(post+Y*(y+.19),post+Y*(y+.474),.173,.134,LAMP,6)
		rod(post+Y*(y+.474),post+Y*(y+.604),.214,.047,BRASS,6)
		if k>0 and k<sections:
			for signum: float in [-1.,1.]:
				bar(post+Y*.24,post+Y*(y-.086)+d*signum*.67,.062,.116,STONE,Y)

func arcade(s: float) -> void:
	var axis := Z*s
	for j in 4:
		var p := Vector3(s*9.22,0,-7.14+5.65*j)
		var h := 3.80 if j==0 or j==3 else 3.54
		block(p+Y*.22,Vector3(1.68,1.81,1.85),PETROL,.27)
		block(p+Y*1.15,Vector3(1.72,.19,1.91),COPPER,.34)
		rod(p+Y*1.23,p+Y*h,.83,.56,STONE)
		coin(p+Y*(h-.17),.681,.21,MALACHITE,8,Y)
		coin(p+Y*h,.82,.17,BRASS,8,Y)
		# A line of light at the inner face catches the cast feet.
		bar(p-X*s*.75+Y*1.27,p-X*s*.53+Y*(h-.31),.24,.098,JADE,X)
		bar(p-X*s*.815+Y*1.38,p-X*s*.59+Y*(h-.39),.064,.071,AQUA,X)
		if j==0 or j==2:
			var o := p+Z*2.825+Y*3.71
			arch(o,2.81,.67,1.16,11,STONE,axis)
			arc(o-X*s*.52,2.49,.149,.31,JADE,18,0.,PI,axis,Y)
			arc(o-X*s*.71,2.51,.058,.059,BRASS,18,0.,PI,axis,Y)
			arc(o-X*s*.46,3.18,.14,.21,MALACHITE,18,0.,PI,axis,Y)
		else:
			var t := p+Y*h
			block(t+Y*.11,Vector3(1.67,.27,1.79),PETROL,.22)
			rod(t+Y*.23,t+Y*.98,.61,.48,MALACHITE)
			rod(t+Y*.98,t+Y*1.52,.52,.05,BRASS)
	# The gap between the arcades carries the exposed services.
	var front := Vector3(s*9.23,0,-1.62)
	for j in 2:
		var a := front+Y*(.53+j*.39)
		rod(a,a+Z*5.85,.16,.16,COPPER,8)
		for k in 3:
			coin(a+Z*(1.38+k*1.49),.208,.138,JADE,8)
