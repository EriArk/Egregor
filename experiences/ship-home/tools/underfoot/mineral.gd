# SPDX-License-Identifier: GPL-3.0-or-later
extends "form.gd"
## Ash caldera, Glass reef and Ochre mesas. All profiles are in metres.

func ember(kind: int) -> void:
	match kind:
		0:
			# A blister split along a dog-legged fault. The near lip is
			# already black. A little trapped heat shows between its halves.
			glaze = .52
			_clinker()
			glaze = .17
			chip(Vector3(.123,-.012,-.142),ray(-.6)*.064,.043,.066,ink("231923"),ink("855142"))
			_flake(Vector3(-.18,.0,.065),.94,.103,.043,ink("b78e78"))
			_flake(Vector3(.165,.0,.096),-.49,.094,.049,ink("98614d"))
		1:
			glaze = .86
			# Conchoidal glass around a collapsed gas pocket. A second,
			# smaller bubble has quenched without opening.
			var axis := Vector3(-.18,.97,.08).normalized()
			loft(Vector3(-.028,-.025,-.026),axis,8,
					[.127,.139,.098,.073,.061,.049,.0],[.0,.067,.125,.134,.119,.072,.055],
					[ink("211721"),ink("3a2631"),ink("53404e"),ink("96766d"),
					ink("341d29"),ink("1d1520"),ink("92331d",.24)],.17,.83)
			loft(Vector3(.108,-.017,.051),Y,7,[.065,.079,.047,.0],[.0,.056,.091,.096],
					[ink("281820"),ink("412735"),ink("6a5461"),ink("b4856c")],.31,.84)
			glaze = .17
			_flake(Vector3(.121,.0,-.145),.44,.092,.049,ink("b06c4f"))
			chip(Vector3(-.15,-.01,.128),ray(.7)*.072,.036,.052,ink("20151b"),ink("685263"))
		2:
			# Wind-peeling sheets of fine ash over the last broken plate.
			glaze = .27
			chip(Vector3(-.025,-.015,-.01),ray(-.5)*.125,.065,.062,ink("3b1f25"),ink("915342"))
			chip(Vector3(-.148,-.01,.1),ray(.21)*.072,.055,.057,ink("281921"),ink("534151"))
			chip(Vector3(.202,-.008,-.06),ray(.53)*.057,.038,.051,ink("231722"),ink("6d5562"))
			_flake(Vector3(-.145,.001,-.057),-.45,.132,.056,ink("be9277"))
			_flake(Vector3(.085,.004,.033),-.54,.121,.066,ink("a76745"))
			_flake(Vector3(.066,-.001,.124),.045,.103,.041,ink("bc8b6c"))
			_flake(Vector3(.004,.023,-.024),-1.1,.079,.044,ink("654550"))

func ember_second(kind: int) -> void:
	match kind:
		0:
			# Broken toe of the same flow. The small split mass lies at
			# a slant between two irregular spalls and an iron-red crust.
			glaze = .64
			_clinker()
			for i in points.size():
				var p := points[i]
				points[i] = Vector3(.68*p.x-.029,.81*p.y-.22*p.x*smoothstep(.0,.038,p.y),.92*p.z+.017)
			glaze = .22
			chip(Vector3(.109,-.016,.061),ray(-.79)*.135,.072,.105,ink("211620"),ink("735161"))
			chip(Vector3(-.12,-.013,-.129),ray(.22)*.094,.048,.067,ink("291923"),ink("ac5842"))
			chip(Vector3(-.183,-.014,.052),ray(1.36)*.084,.041,.095,ink("281d28"),ink("784e4a"))
			_flake(Vector3(.029,-.002,-.144),-.64,.071,.04,ink("af8876"))
		1:
			# Three stretched vesicles, the youngest still closed. Unlike
			# the deeper single vent, only the rim has held any heat.
			glaze = .91
			_breach(Vector3(-.055,-.027,-.037),Vector3(-.21,1.,-.31),.103,.137,.73)
			_breach(Vector3(.1,-.026,.018),Vector3(.26,1.,.26),.082,.094,.65)
			loft(Vector3(-.033,-.022,.084),Y,6,[.077,.064,.0],[.0,.084,.093],
					[ink("241b24"),ink("5b454d"),ink("a77e65")],1.01,.69)
			glaze = .28
			chip(Vector3(-.17,-.012,.079),ray(-.86)*.072,.045,.057,ink("332229"),ink("95666b"))
			_flake(Vector3(.074,-.001,-.114),-.25,.095,.052,ink("7d5b51"))
		2:
			# A brittle scroll of cooling ash. Broken edges expose rusty
			# red oxide underneath a lighter, almost silvery skin.
			glaze = .41
			chip(Vector3(.037,-.021,.012),ray(.47)*.145,.082,.082,ink("2f1b28"),ink("643a40"))
			chip(Vector3(.181,-.014,-.022),ray(-1.04)*.067,.059,.067,ink("241821"),ink("594956"))
			_flake(Vector3(.011,.022,.039),-.076,.133,.069,ink("b3846f"))
			_flake(Vector3(.035,.011,-.06),-.48,.093,.053,ink("d6a889"))
			_flake(Vector3(-.127,.0,-.083),.27,.112,.042,ink("77535a"))
			_flake(Vector3(-.154,-.002,.047),.81,.076,.059,ink("946752"))
			chip(Vector3(.048,-.008,.122),ray(.31)*.06,.031,.048,ink("271620"),ink("8b5a4e"))

func _breach(p: Vector3, up: Vector3, r: float, h: float, squash: float) -> void:
	loft(p,up.normalized(),6,[r,r*1.13,r*.76,r*.55,r*.47,.0],
			[.0,h*.44,h*.95,h,h*.81,h*.27],[ink("1e151e"),ink("4c3442"),ink("795058"),
			ink("ca6638",.18),ink("582d2a"),ink("130e18")],.53,squash)

func _clinker() -> void:
	var fault := [Vector3(-.056,.05,-.131),Vector3(.008,.102,-.045),
			Vector3(-.021,.119,.032),Vector3(.052,.059,.111)]
	for side: int in [-1,1]:
		var apex := Vector3(.072*side,.13-.014*side,-.018)
		var edge := PackedVector3Array()
		for p: Vector3 in fault:
			edge.append(p+X*.006*side+Y*.004*side)
		edge.append(Vector3(.123*side,.053,.087))
		edge.append(Vector3(.155*side,.072,-.027))
		edge.append(Vector3(.089*side,.057,-.13))
		for i in edge.size():
			var a := edge[i]
			var b := edge[(i+1)%edge.size()]
			var c := a.lerp(apex,.32)+Y*.014
			var d := b.lerp(apex,.32)+Y*.014
			var jaw := ink("804943",.047) if i < 3 else ink("43323e")
			var cap := ink(["695461","4b414e","423645","845449","493d49","50404b","8e6963"][i])
			strip(Vector3(a.x,-.016,a.z),Vector3(b.x,-.016,b.z),b,a,ink("1e1420"),jaw)
			strip(a,b,d,c,jaw,cap.lightened(.07))
			tri(c,d,apex,cap.darkened(.23),cap,ink("8e7772"))
	for j in 3:
		var a: Vector3 = fault[j] - Y*.005
		var b: Vector3 = fault[j+1] - Y*.005
		var core := ink("e64818",.83)
		strip(a-X*.006,a+X*.006,b+X*.006,b-X*.006,
				ink("963412",.18) if j == 0 else core,ink("af3812",.21) if j == 2 else core)

	for j in [0,3]:
		var rim: Vector3 = fault[j]-Y*.005
		var low := Vector3(rim.x,-.012,rim.z)
		strip(low-X*.006,low+X*.006,rim+X*.006,rim-X*.006,ink("25141a"),ink("b43a17",.29))

func _flake(at: Vector3, angle: float, size: float, width: float, ash: Color) -> void:
	var x := ray(angle)*size
	var z := ray(angle+PI*.5)*width
	var edge := [at-x+z*.31+Y*.018,at-x*.65-z*.74,at+x*.34-z+Y*.009,
			at+x-z*.47+Y*.036,at+x*.64+z*.11+Y*.022,at+x*.86+z*.71+Y*.033,at-x*(.21+.36*sin(angle*2.4))+z*.68]
	for i in edge.size():
		var a: Vector3 = edge[i]
		var b: Vector3 = edge[(i+1)%edge.size()]
		strip(a-Y*.012,b-Y*.012,b,a,ink("2e1c23"),ash.darkened(.29))
		tri(a-Y*.012,b-Y*.012,at-Y*.006,ink("301d25"),ash.darkened(.71),ash.darkened(.43))
		tri(a,b,at+Y*.009,ash,ash.lightened(.094),ash.darkened(.41))

func prism(kind: int) -> void:
	glaze = .91
	match kind:
		0:
			# Chalcedony lining a broken hollow tube. The dark cavity and
			# thin frosted bevel read differently under grazing light.
			_geode(Vector3(-.05,-.038,.0),Vector3(.26,1.,.13),.116,.188)
			_geode(Vector3(.089,-.03,-.053),Vector3(.58,1.,-.27),.065,.122)
			_scale(Vector3(-.11,.0,-.052),-2.3,.126,.061,.092)
		1:
			# A stone rose built of intersecting bevelled plates.
			for i in 7:
				_scale(-Y*.008,TAU*i/7.,.19-.03*sin(i*4.3),.066,.073+.025*sin(i*1.84))
			for i in 3:
				_scale(-Y*.006,.56+i*TAU/3.,.085,.049,.138+.028*cos(i*2.))
		2:
			# Graduated mica flakes lifted at their free edges.
			for i in 5:
				_scale(Vector3((i-2)*.062,-.016,-.028*sin(i)),.66+.32*i,
						.172+.044*cos(i),.087,.053+.031*sin(i*4.8))
			_scale(Vector3(.016,-.01,.043),-1.23,.236,.098,.081)
			chip(Vector3(.177,-.01,-.086),ray(-.36)*.076,.052,.064,ink("38365b"),ink("92a9cf",.16))
			chip(Vector3(-.125,-.01,-.118),ray(.3)*.085,.043,.081,ink("514075"),ink("86d5df",.2))

func prism_second(kind: int) -> void:
	glaze = .83
	match kind:
		0:
			# One broken tube reveals a low fan of pale companion teeth.
			_geode(Vector3(-.029,-.028,.01),Vector3(-.41,1.,.26),.101,.139)
			_scale(Vector3(.011,-.008,.024),.72,.172,.071,.145)
			_scale(Vector3(.021,-.011,-.012),-.19,.206,.056,.094)
			_scale(Vector3(.028,-.012,-.02),-.81,.095,.049,.153)
			chip(Vector3(-.072,-.013,-.124),ray(.53)*.103,.047,.058,ink("2c2852"),ink("6895c0"))
			chip(Vector3(-.173,-.014,-.036),ray(-.47)*.061,.047,.062,ink("3c4370"),ink("a8e1e3",.19))
		1:
			# Young crescent. Only the inner scales have turned upright.
			for i in 5:
				_scale(Vector3(-.052,-.009,.026),-1.79+i*.73,.17+.052*sin(i*.71),.065,.042+.035*sin(i*1.51))
			for i in 3:
				_scale(Vector3(-.061,-.009,.032),-1.36+i*1.22,.09,.057,.119+.042*cos(i))
			_scale(Vector3(-.063,-.01,.015),2.72,.124,.052,.067)
			chip(Vector3(-.14,-.011,-.089),ray(.89)*.089,.052,.082,ink("28365a"),ink("6db9bf",.1))
		2:
			# Cleavage lamellae. One end of the slab is still buried.
			chip(Vector3(.034,-.02,-.046),ray(.16)*.169,.091,.076,ink("38395d"),ink("526c94"))
			for i in 5:
				_scale(Vector3(.131-i*.052,-.008,-.046),.82+.14*i,
						.132+.051*sin(i),.052+.009*i,.031+.022*i)
			_scale(Vector3(-.079,-.01,-.086),3.08,.142,.049,.043)
			_scale(Vector3(.053,-.014,-.072),-2.,.12,.071,.055)
			chip(Vector3(-.184,-.012,.073),ray(.43)*.061,.039,.046,ink("454172"),ink("74c3da",.2))

func _geode(p: Vector3, up: Vector3, r: float, h: float) -> void:
	loft(p,up.normalized(),6,[r*.86,r,r*.85,r*.68,r*.51,r*.38,.0],
			[.0,h*.59,h*.92,h,h*.97,h*.45,h*.39],[ink("332b54"),ink("515b94"),
			ink("56a7c5",.08),ink("d7fff9",.38),ink("83d9e9",.2),ink("5b5d9b"),ink("362d64")],.42)

func _scale(p: Vector3, angle: float, length: float, w: float, rise: float) -> void:
	var z := ray(angle+PI*.5)*w
	var x := ray(angle)*length + Y*rise
	var joint := p + x*.64
	var point := p + x
	var ridge := joint + Y*.027 - z*.26
	var moon := ink("d4f3ed",.28)
	var edge := ink("86becf",.17)
	var heel := ink("3c3466")
	for j: int in [-1,1]:
		var mid := joint + z*j
		var corner := point + z*.49*j
		var colour := ink("6695bf") if j == -1 else ink("7067ad")
		tri(p,mid,ridge,heel,colour,edge)
		strip(ridge,mid,corner,point,colour,moon)
		tri(p,mid-Y*.019,mid,heel,heel,edge)
		strip(mid-Y*.019,corner-Y*.012,corner,mid,heel,edge)
		strip(point-Y*.012,corner-Y*.012,corner,point,colour,moon)
		tri(p,mid-Y*.019,corner-Y*.012,heel,heel,colour.darkened(.31))
		tri(p,corner-Y*.012,point-Y*.012,heel,colour.darkened(.31),edge)

func steppe(kind: int) -> void:
	match kind:
		0:
			# Folded silver-blue leaves. The last short spear is still closed.
			glaze = .3
			for i in 12:
				var dir := ray(i*2.39996)
				var tilt := float(i)/12.
				var out := dir*(.208-.13*tilt)
				var base := -Y*.009
				var mid := out*.46+Y*(.039+.058*tilt)
				var tip := out+Y*(.053+.134*tilt+.022*sin(i*1.72))
				var side := dir.cross(Y)*(.039-.02*tilt)
				var body := ink("527267").lerp(ink("9db26c"),tilt)
				blade(base,mid,tip,side,-Y*.016,ink("384d43"),body.lightened(.21))
				tri(tip,tip-dir*.016+side*.24,tip+dir*.022+Y*.006,ink("ffc768"),ink("c59346"),ink("7e4222"))
			tube(Vector3.ZERO,Vector3(.021,.205,-.006),.022,.001,ink("728956"),ink("ffe18c"),5)
		1:
			# A prostrate clump of foxtails, complete with a bent rachis,
			# opposed grains and the long awn of each grain.
			_grass(8)
			for i in 2:
				var d := ray(.48+i*1.22)
				var side := d.cross(Y)
				var joint := d*.051+Y*(.135-.044*i)
				var stalk := d*.104+Y*.068
				tube(-Y*.015,joint,.006,.004,ink("944829"),ink("ffc86c"))
				tube(joint,joint+stalk,.004,.003,ink("c47e39"),ink("e8c384"))
				_grains(joint,stalk,side,9)
		2:
			glaze = .1
			chip(Vector3(-.023,-.013,.013),ray(-.27)*.178,.116,.098,ink("713925"),ink("d28954"))
			chip(Vector3(-.065,.052,.016),ray(-.35)*.113,.067,.067,ink("884d36"),ink("e7ac76"))
			chip(Vector3(.161,-.011,.081),ray(-.37)*.086,.065,.07,ink("903d2b"),ink("c0794c"))
			_flake(Vector3(.119,-.002,-.102),.36,.092,.049,ink("b76a3b"))
			_flake(Vector3(-.006,.002,-.125),-.51,.087,.062,ink("ecae68"))
			_flake(Vector3(-.117,-.004,-.139),-.14,.063,.042,ink("cf7944"))
			_grass(6,Vector3(-.143,.0,.053))

func steppe_second(kind: int) -> void:
	match kind:
		0:
			# Dwarf rosettes with hooked thorns, joined by a short runner.
			glaze = .22
			for i in 2:
				var heel := Vector3(.156*i-.069,-.008,.103*i-.017)
				var k := 1.-i*.31
				for j in 10:
					var d := ray(j*2.4+i*1.34)
					var low := d*(.122-.01*j)
					var tip := heel + (low*1.14+Y*(.038+.014*j))*k
					var end := tip+d*.026*k-Y*.017*k
					var spine := heel + (low*.56+Y*(.057+.009*j))*k
					blade(heel,spine,tip,d.cross(Y)*.037*k,-Y*.018*k,ink("2b5049"),ink("abc575"))
					tri(tip,tip-d.cross(Y)*.009-d*.008,end,ink("e9c35c"),ink("c79339"),ink("78472b"))
			chip(Vector3(-.007,-.008,.129),ray(-.26)*.065,.034,.044,ink("935234"),ink("ce8044"))
		1:
			# The old head bows under the last heavy grains. Two finer
			# sheaths are still rolled at the base of the single stalk.
			_grass(12,Vector3(-.038,.0,-.016))
			var heel := Vector3(-.044,-.013,-.018)
			var joint := Vector3(.002,.132,.017)
			var shoulder := Vector3(.073,.184,.038)
			var head := Vector3(.123,-.041,.031)
			tube(heel,joint,.008,.005,ink("934325"),ink("d18d48"))
			tube(joint,shoulder,.005,.004,ink("d18d48"),ink("ffde8a"))
			tube(shoulder,shoulder+head,.004,.003,ink("bd7736"),ink("e69c44"))
			_grains(shoulder,head,Vector3(.11,.73,.69).normalized(),11)
			blade(joint,Vector3(.069,.127,-.007),Vector3(.117,.081,-.056),Z*.023,Y*.007,ink("a57435"),ink("f6da8a"))
			blade(heel,Vector3(-.073,.107,.019),Vector3(-.163,.187,.058),Z*.018,-Y*.009,ink("8e4524"),ink("dfad4b"))
		2:
			# Wind-cut cornice over a bed of small rounded spalls.
			glaze = .15
			chip(Vector3(-.034,-.018,-.014),ray(.21)*.169,.106,.128,ink("713825"),ink("aa573e"))
			chip(Vector3(-.023,.053,-.011),ray(.17)*.147,.092,.052,ink("9a4e34"),ink("e39e5e"))
			chip(Vector3(-.011,.083,-.004),ray(.33)*.119,.067,.033,ink("ca7145"),ink("f3c187"))
			chip(Vector3(.152,-.012,-.044),ray(-.37)*.093,.057,.092,ink("783322"),ink("d68d58"))
			chip(Vector3(.021,-.009,.124),ray(.48)*.087,.061,.058,ink("95432e"),ink("e7aa68"))
			_flake(Vector3(-.153,.0,.089),-.94,.093,.056,ink("bd7745"))
			_flake(Vector3(.071,.001,-.109),.68,.107,.041,ink("eab675"))

func _grains(joint: Vector3, stalk: Vector3, side: Vector3, count: int) -> void:
	for j in count:
		var base := joint + stalk*(float(j)/(count+1.))
		var across := side*(.015 if j%2 == 0 else -.015)
		var mid := base + across + stalk*.17
		var end := base + across*1.22 + stalk*.34
		blade(base,mid,end,Y*.01,across*.6,ink("a84f22"),ink("ffe391"))
		tri(mid+Y*.01,end,base+across*2.1+stalk*.69,ink("d88236"),ink("ffdb88"),ink("ffefb9"))

func _grass(n: int, p := Vector3.ZERO) -> void:
	for i in n:
		var d := ray(i*2.39)
		blade(p-Y*.011,p+d*.056+Y*.098,p+d*(.12+.046*cos(i))+Y*(.077+.066*sin(i*1.36)),
				d.cross(Y)*.016,Y*.004,ink("89562e"),ink("f6c15d"))
