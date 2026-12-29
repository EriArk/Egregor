# SPDX-License-Identifier: GPL-3.0-or-later
extends "sprig.gd"
## Flat, articulated paddles protect the arid steppe's flower faces.
## In the caldera the petals instead form a spiral around a warm core.

func sculpt(id: String, kind: int) -> void:
	if id=="steppe":
		palette("48513c","729653","cfda7e","cb283d","ff8871")
		_flatland(kind)
	else:
		palette("241e38","61314a","e66242","e82a24","ffb929")
		_ash(kind)

# Two swollen cheeks meet at a dark edge. A small cluster of pale
# areoles grows on each ridge. Branches attach at the rim of a pad.
func _pad(a: Vector3,b: Vector3,wide: Vector3,width: float,thick: float) -> void:
	var d := b-a
	var side := d.cross(wide).normalized()
	var across := side.cross(d).normalized()
	var centre := a.lerp(b,.56)
	for i in 10:
		var start := PI+TAU*i/10.
		var end := PI+TAU*(i+1)/10.
		var u := a+d*(.5+.5*cos(start))+across*width*sin(start)*(.91+.2*cos(start))
		var v := a+d*(.5+.5*cos(end))+across*width*sin(end)*(.91+.2*cos(end))
		for k: int in [-1,1]:
			var p := centre+side*k*thick
			var rim := green.lerp(edge,.63) if k<0 else green
			tri(u,v,p,dark.lerp(edge,(u-a).dot(d)/d.length_squared()),
					dark.lerp(edge,(v-a).dot(d)/d.length_squared()),rim)
			if i%2:
				var knot := p.lerp(u.lerp(v,.5),.51)
				tri(knot.lerp(u,.14),knot.lerp(p,.16),knot+side*k*.022+Y*.021,dark,IVORY,SUN)

func _flatland(kind: int) -> void:
	match kind:
		0:
			var neck := (Y*.38-X*.037)
			var arm := (Y*.661+X*.132-Z*.08)
			var bud := (Y*.51-X*.225+Z*.038)
			_pad(-Y*.018,neck,X,.155,.055)
			_pad(neck,arm,Z+X,.127,.049)
			_pad(neck,bud,X-Z,.109,.048)
			_pad(Y*.047,(X*.286+Y*.225),X+Z,.125,.044)
			gem(bud+(Y-X)*.035,Y-X,.054,.081,flower,lip,.061)
			gem(arm,Y+X*.6,.04,.059,green,edge)
			bloom(arm,Y+X*.69,.142,7,flower,lip,1,.032)
			bloom(bud,Y-X,.113,5,flower,Color("ffda41"),2,.042)
		1:
			# Ochre poppies arch out of the sun. Shell-fine petals leave
			# a dark eye around a crown of stamens.
			rosette(7,.32,.226,.049,.67)
			for i in 2:
				var d := ray(3.19*i+.1)
				var elbow := d*.194+Y*(.52-.193*i)
				var p := elbow-d*.066+Y*.162
				stalk([-Y*.02,elbow,p],.015,dark,green)
				leaf(elbow,elbow+d*.134+Y*.071,.033,.04,green,edge)
				for j in 7:
					petal(p,ray(.898*j),Y,.182-.058*i,.082+.029*cos(j*7.),
							.089-.021*i,-.034,flower,Color("ffb628"),i+1,.034,true)
				gem(p+Y*.024,Y,.062-.02*i,.036,Color("4a1e39"),SUN,.05,7)
		2:
			# The lower colony crawls along the ground. Colour is in
			# the fruit here, with only one terminal flower.
			for i in 2:
				var d := ray(.315+i*2.63)
				var p := d*.197+Y*(.213-.059*i)
				var top := p+Y*(.245-.082*i)-d*.044
				_pad(-Y*.017,p,d+Z,.089,.051)
				_pad(p,top,d-Z,.108,.041)
				for j in 2:
					var axis := (Y+Z*(.84-1.68*j)).normalized()
					gem(top+axis*.049,axis,.037,.064,flower,lip,.065)
			var bud := Y*.19+Z*.113
			_pad(-Y*.02,bud,X,.096,.053)
			bloom(bud,Y+Z*.51,.129,6,flower,lip,2,.03)
		3:
			rosette(6,.328,.31,.031,.7)
			stalk([-Y*.02,Y*.31],.013,dark,green)
			for i in 3:
				var d := ray(2.54*i)
				var p := d*.057+Y*(.47+.17*cos(3.72*i))
				var q := p+X*.193+Y*.188
				stalk([-Y*.019,p,q],.012,dark,edge)
				for j in 5:
					var t := float(j)/5.
					var at := p.lerp(q,t)
					var end := at+(X*.048+Z*(.053*signf(cos(j*3.)))+Y*.11)*(1.-.4*t)
					leaf(at,end,.027,.023,green,Color("ffe29b"))
			bloom(Y*.31,Y,.124,5,flower,lip,2)

func _fire(at: Vector3, size: float, group: int, n: int) -> void:
	var crown := at+Y*.211*size
	stalk([at,crown],.049*size,green,flower)
	for i in n:
		var t := float(i)/n
		var d := ray(i*2.39996)
		var p := at.lerp(crown,t)
		var reach := (.131-.072*t)*size
		petal(p,d,Y,reach,(.082+.052*t)*size,.064*size,.011*size,flower.lerp(lip,t*.72),
				lip.lerp(IVORY,t*.48),group,.12+.26*t)
	gem(crown,Y,.044*size,.109*size,lip,IVORY,.43)

func _ash(kind: int) -> void:
	match kind:
		0:
			var p := Y*.537-X*.038
			var b := Y*.309+X*.176+Z*.01
			rosette(9,.38,.375,.076,.28)
			stalk([-Y*.021,p],.034,dark,green)
			stalk([-Y*.021,b],.022,dark,green)
			_fire(p,1.,1,12)
			_fire(b,.62,2,8)
		1:
			# A branch of ember berries at different stages of ripeness.
			rosette(6,.31,.202,.058,.92)
			var elbow := Y*.347-X*.048
			stalk([-Y*.021,elbow],.019,dark,green)
			for i in 3:
				var d := ray(2.39996*i)
				var fork := elbow+(d*.129+Y*(.206-.102*i))
				var end := fork+d*.078+Y*.114
				stalk([elbow,fork,end],.017,dark,edge)
				leaf(fork,fork+Y*.061-d*.143,.036,.043,dark,edge)
				gem(end,d+Y,.054,.083,flower,lip,.44)
				gem(fork,Y,.043,.063,green,flower,.19)
			_fire(elbow,.58,2,8)
		2:
			rosette(9,.376,.168,.071,.51)
			rosette(7,.197,.29,.057,2.83)
			var bud := Y*.214
			stalk([-Y*.016,bud],.03,dark,green)
			_fire(bud,.73,2,10)
		3:
			rosette(7,.32,.257,.053,1.42)
			flower = Color("fd5624")
			lip = Color("ffe74b")
			for i in 2:
				var d := ray(2.85*i)
				var p := d*.136+Y*(.346-.18*i)
				stalk([-Y*.015,p],.022,dark,green)
				_fire(p,.72-.12*i,i+1,10)
