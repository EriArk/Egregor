# SPDX-License-Identifier: GPL-3.0-or-later
extends "form.gd"
## Marsh margins. Rust-banded horsetails and cast shells occur on the
## reed flats. The fen has pale gills, dark waxy cups and coiled fronds.

func reed(kind: int) -> void:
	match kind:
		0:
			_tail(Vector3(-.037,.0,.0),Vector3(.12,1.,-.09),.244)
			_tail(Vector3(.064,.0,.035),Vector3(.47,1.,.22),.169)
			_sedge(Vector3(-.066,.0,.03),5)
		1:
			glaze = .74
			_valve(Vector3(-.047,.004,-.012),-.21,.17,ink("d69762"))
			_valve(Vector3(-.073,.004,.015),2.5,.124,ink("92b2a1"))
			chip(Vector3(-.075,-.012,-.051),ray(.43)*.089,.049,.061,ink("424640"),ink("97a187"))
			chip(Vector3(.146,-.015,-.087),ray(-.51)*.058,.04,.058,ink("4d3e3c"),ink("9d7663"))
		2:
			# Split straw. Open centres, pale pith, broken stubble and
			# sheltering young sedge make a small tuft in the dried mud.
			glaze = .21
			for i in 3:
				var d := ray(i*2.13)
				var axis := (Y+d*(.12+.37*i)).normalized()
				var h := [.14,.068,.109][i] as float
				_stubble(d,axis,h,.14*i)
			_sedge(Vector3(-.056,.0,.034),7)
			_sedge(Vector3(.113,.0,.092),5)

func reed_second(kind: int) -> void:
	match kind:
		0:
			# A single leaning horsetail rooted among fresh rushes. The
			# bronze spore cone has begun to split at the shoulder.
			var base := Vector3(.021,.0,-.034)
			var axis := Vector3(-.61,1.,.18).normalized()
			_tail(base,axis,.224)
			var end := base+axis*.207-Y*.013
			loft(end,axis,6,[.008,.022,.016,.0],[.0,.023,.047,.059],
					[ink("5e4827"),ink("ba7632"),ink("dec351"),ink("ffdc86")],.2,.75)
			_sedge(base,8)
			_sedge(Vector3(.104,.0,.061),5)
			_stubble(ray(1.27),Vector3(.29,.81,.51).normalized(),.099,.17)
		1:
			glaze = .61
			# One large ridge scallop, pale green nacre turning to rust at
			# the hinge. Wet pebbles collect around the heavy lower edge.
			_valve(Vector3(-.079,.005,.013),-.45,.212,ink("91b0a0"))
			chip(Vector3(-.119,-.017,-.058),ray(.23)*.099,.071,.069,ink("43402f"),ink("7d8c6e"))
			chip(Vector3(-.107,-.011,.077),ray(1.14)*.101,.059,.092,ink("413936"),ink("be9571"))
			chip(Vector3(.136,-.012,.047),ray(-.43)*.067,.046,.052,ink("343e3c"),ink("646b5d"))
			_stubble(ray(2.21),Vector3(-.22,1.,.24).normalized(),.073,.32)
		2:
			glaze = .22
			# Last year's straw bent nearly flat. One long tip has caught
			# in the upright leaves on the sheltered side.
			_stubble(ray(-2.98),Vector3(-.64,.41,-.26).normalized(),.163,1.45)
			_stubble(ray(1.17),Vector3(.39,.84,.31).normalized(),.128,.41)
			var joint := Vector3(.083,.036,-.017)
			tube(Vector3(-.084,-.009,.068),joint,.017,.014,ink("605331"),ink("de9e4b"),5)
			tube(joint,Vector3(.185,.085,-.033),.014,.012,ink("7a4d24"),ink("f9d291"),5)
			_sedge(Vector3(-.02,.0,-.037),9)
			blade(joint,Vector3(.126,.102,.021),Vector3(.142,.112,.115),X*.017,
					Y*.008,ink("975126"),ink("ffc962"))

func _stubble(d: Vector3, axis: Vector3, h: float, phase: float) -> void:
	loft(d*.037-Y*.018,axis,5,[.021,.019,.013,.01],
			[.0,h,h+.002,h*.37],[ink("615338"),ink("d49549"),ink("ffe08b"),ink("583a24")],phase)
	blade(d*.037+axis*(h*.54)-Y*.018,d*.093+axis*h-Y*.018,d*.13+axis*(h*.68),d.cross(Y)*.014,
			Y*.008,ink("976931"),ink("fad16f"))

func _tail(p: Vector3, direction: Vector3, h: float) -> void:
	var d := direction.normalized()
	loft(p-Y*.013,d,4,[.016,.013,.016,.011,.013,.009,.0],
			[.0,h*.39,h*.43,h*.7,h*.73,h*.94,h*1.08],
			[ink("614727"),ink("8caa3f"),ink("493526"),ink("bec953"),ink("74402b"),ink("e6b446"),ink("ffcf6c")])
	for i in 2:
		var rim := p+d*h*(.39+.31*i)-Y*.012
		for j in 5:
			var spoke := ray(j*TAU/5.+.73*i)*h*(.31-.12*i)
			tri(rim,rim+spoke+Y*.059,rim+Y*.019,ink("758137"),ink("e7de6c"),ink("c39a37"))
			tri(rim,rim+spoke-Y*.006,rim+Y*.019,ink("663e27"),ink("c0bf56"),ink("adbd40"))

func _sedge(p: Vector3, count: int) -> void:
	for i in count:
		var d := ray(i*2.29+count)
		var h := .119+.066*sin(i*1.36)
		blade(p-Y*.014,p+d*.033+Y*h*.67,p+d*(.10+.064*cos(i))+Y*h,
				d.cross(Y)*.017,Y*.007,ink("455b2b"),ink("bfd463"))

func _valve(p: Vector3, yaw: float, size: float, base: Color) -> void:
	var hinge := p-Y*.011
	var last := hinge
	var rim := hinge
	for j in 17:
		var a := lerpf(-1.08,1.08,j/16.)
		var reach := size*(1.-a*a*.27)
		var v := ray(yaw+a)*reach
		var bulge := .38-.11*a*a
		var high := p+v*.54+Y*reach*(bulge+.049*(j%2))
		var lip := p+v+Y*reach*(.084+.045*(j%2))
		if j:
			var hue := base.lightened(.19) if j%2 == 0 else base.darkened(.16)
			tri(hinge,last,high,ink("624632"),hue,hue)
			strip(last,high,lip,rim,hue,ink("fff2c9"))
		else:
			tri(hinge,high,lip,base.darkened(.5),base,ink("fff8df"))
		last = high
		rim = lip
	tri(hinge,last,rim,base.darkened(.52),base,ink("fff0c4"))

func fen(kind: int) -> void:
	match kind:
		0:
			glaze = .42
			_cap(Vector3(-.048,.0,.0),.091,.154,9)
			_cap(Vector3(.097,.0,.057),.062,.089,7)
			_cap(Vector3(-.005,.0,-.125),.042,.063,5)
		1:
			glaze = .62
			# A colony of water-filled goblets. The lip glows faintly.
			for i in 3:
				var d := ray(i*2.14)
				var r := .086-.019*i
				_cup(d*.078,Y+d*.36,r)
			for i in 5:
				var d := ray(i*2.42)
				blade(-Y*.004,d*.083+Y*.02,d*.162+Y*.047,d.cross(Y)*.068,
						Y*.024,ink("152f28"),ink("4a8368"))
		2:
			glaze = .19
			_crozier(Vector3(.014,.0,.024),.44,.217)
			_crozier(Vector3(-.021,.0,-.031),2.97,.128)
			for i in 6:
				var d := ray(2.399*i)
				blade(-Y*.008,d*.105+Y*.036,d*(.16+.05*sin(i))+Y*(.059+.041*cos(i)),
						d.cross(Y)*.058,Y*.013,ink("1c362f"),ink("64a779"),.39)

func fen_second(kind: int) -> void:
	match kind:
		0:
			# One broad, overhanging cap and a curled frond at its base.
			glaze = .49
			_cap(Vector3(-.052,.0,-.03),.112,.149,10)
			_crozier(Vector3(.087,.0,.071),-.81,.123)
			for i in 5:
				var d := ray(i*2.4+.83)
				blade(-Y*.005,d*.083+Y*.034,d*.174+Y*(.028+.028*sin(i)),
						d.cross(Y)*.049,Y*.021,ink("1b402f"),ink("477966"),.33)
		1:
			# A heavy cup tipped to one side grows against a young one.
			glaze = .74
			_cup(Vector3(.034,.0,-.019),Vector3(.71,.61,.23),.109)
			_cup(Vector3(-.083,.0,.041),Vector3(-.13,.67,.46),.062)
			for i in 8:
				var d := ray(i*2.391+.71)
				blade(Vector3(.0,-.009,-.016),d*.085+Y*.036,d*(.123+.043*cos(i))+Y*(.065+.034*sin(i)),
						d.cross(Y)*.042,-Y*.02,ink("152c2a"),ink("509378"))
			chip(Vector3(-.079,-.008,-.129),ray(.37)*.084,.058,.063,ink("292435"),ink("56596c"))
		2:
			# First frond to unfurl, with a ladder of paired pinnae.
			glaze = .17
			_crozier(Vector3(-.063,.0,-.025),.29,.187)
			var mid := Vector3(.046,.111,.036)
			var end := Vector3(.164,.145,.081)
			tube(-Y*.008,mid,.009,.006,ink("253628"),ink("549d52"))
			tube(mid,end,.006,.003,ink("539a59"),ink("b2d97a"))
			for i in 6:
				var p := mid.lerp(end,i/6.)
				var tip := Vector3(.071,-.018,.011)*(1.-i*.047)
				for side: int in [-1,1]:
					var off := Vector3(-.34,.33,.94)*(.085-.01*i)*side
					blade(p,p+tip*.36+off*.63+Y*.013,p+tip*.78+off,X*.015,Y*.009,ink("265642"),ink("9abb62"))
			for i in 6:
				var d := ray(.84+i*2.39)
				blade(-Y*.01,d*.093+Y*.028,d*.132+Y*(.06+.044*sin(i)),
						d.cross(Y)*.048,Y*.018,ink("20352e"),ink("3c9060"))

func _cup(p: Vector3, axis: Vector3, r: float) -> void:
	loft(p-Y*.012,axis.normalized(),7,[r*.31,r*.76,r,r*.86,r*.61,.0],
			[.0,r*.92,r*1.18,r*1.14,r*.71,r*.67],
			[ink("1c332c"),ink("316460"),ink("acecbb",.41),ink("5cbaa7",.33),
			ink("133134"),ink("20525b",.09)],.51,.91)

func _cap(p: Vector3, r: float, h: float, n: int) -> void:
	var lean := X*r*.27
	var top := p+lean+Y*h
	tube(p-Y*.013,top,r*.27,r*.14,ink("363337"),ink("d1dda4"),5)
	var edge := ink("9fdec1",.23)
	loft(top,Y,n,[r*.16,r,r*.94,r*.68,.0],[-r*.43,-r*.25,-r*.086,r*.19,r*.32],
			[ink("5d7568"),edge,ink("4ca49b",.12),ink("35666d"),ink("66415a")],.2,.93)
	for i in n:
		var d := ray(.2+i*TAU/n)
		tri(top-Y*.44*r,top+d*r*.88-Y*r*.28,top+d*r*.51-Y*r*.49,
				ink("294443"),edge,ink("93b589",.14))

func _crozier(p: Vector3, yaw: float, h: float) -> void:
	var d := ray(yaw)
	var side := d.cross(Y)
	var prev := p-Y*.014
	var last_edge := prev+side*h*.094
	var last_spine := prev+d*h*.06
	# Hand-drawn involute profile. A dark inside fold sits beneath the vein.
	for xy: Vector2 in [Vector2(-.16,.41),Vector2(-.17,.76),Vector2(-.085,.92),Vector2(.095,1.),
			Vector2(.28,.97),Vector2(.4,.81),Vector2(.371,.66),Vector2(.225,.594),
			Vector2(.126,.677),Vector2(.16,.79),Vector2(.231,.79)]:
		var point := p+(d*xy.x+Y*xy.y)*h
		var across := (point-prev).cross(side).normalized()
		var edge := point + side*h*.121
		var spine := point + side*h*.059 + across*h*.08
		var dye := ink("316749").lerp(ink("9bd473",.12),xy.y)
		strip(prev,last_edge,edge,point,dye.darkened(.4),dye)
		strip(last_edge,last_spine,spine,edge,dye,dye.lightened(.14))
		strip(last_spine,prev,point,spine,dye.darkened(.36),dye)
		prev = point
		last_edge = edge
		last_spine = spine
