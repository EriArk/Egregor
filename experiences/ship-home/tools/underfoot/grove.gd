# SPDX-License-Identifier: GPL-3.0-or-later
extends "form.gd"
## Litter, flowers and folded wood sorrel. Keep stems low enough to read
## as ground cover alongside the existing large plants and fruit trees.

func orchard(kind: int) -> void:
	glaze = .12
	match kind:
		0:
			_sorrel(Vector3(-.051,.078,.042),.057,.12)
			_sorrel(Vector3(.076,.105,.037),.08,1.17)
			_sorrel(Vector3(-.042,.043,-.075),.062,.58)
			_blossom(Vector3(-.014,.167,-.025),.06,ink("fff8cd"))
			_blossom(Vector3(.117,.11,-.065),.039,ink("ffd4bd"))
		1:
			# Triplets of overlapping heart-shaped leaflets, one furled bud.
			for i in 5:
				var p := ray(i*2.39)*(.072+.024*sin(i))+Y*(.098+.041*cos(i))
				_sorrel(p,.06+.01*sin(i*1.64),i*.38)
			var end := Vector3(.029,.167,-.014)
			tube(-Y*.008,end,.005,.003,ink("445628"),ink("bdc642"))
			_bud(end,Y)
		2:
			# One broken shoot still has its paired leaves. The lying leaf
			# curls away from the ground on a short kinked stalk.
			var at := Vector3(-.143,.003,-.014)
			var end := Vector3(.097,.037,.089)
			tube(at-Y*.01,end,.009,.006,ink("554139"),ink("966634"),5)
			for i in 3:
				var a: float = [-1.05,1.64,-.45][i]
				var p := at.lerp(end,[.57,.74,1.][i])
				_lance(p,ray(a),.162,.052,ink("315337"),ink("84ac49"))
			_lance(Vector3(-.054,-.003,-.071),ray(2.9),.183,.064,ink("a47832"),ink("ebbd52"))
			_blossom(Vector3(-.114,.032,.091),.051,ink("fff0cd"))

func orchard_second(kind: int) -> void:
	glaze = .17
	match kind:
		0:
			# A single flower tilting into the sun over unopened buds.
			_blossom(Vector3(.046,.147,-.024),.077,ink("fff3bb"),Vector3(.31,.91,-.27))
			var stem := Vector3(-.069,.118,.033)
			tube(Vector3(-.037,-.009,.018),stem,.005,.003,ink("304f27"),ink("98b44f"))
			_bud(stem,Vector3(-.45,.81,.31))
			_sorrel(Vector3(-.056,.057,-.061),.072,1.36)
			_sorrel(Vector3(.021,.075,.063),.067,.36)
			_lance(Vector3(.055,-.002,.032),ray(-.76),.119,.036,ink("3f6324"),ink("8fb82c"))
		1:
			# Low creeping crowns. Fresh green against browned older leaves.
			for i in 4:
				var p := ray(1.78*i)*.102+Y*(.043+.019*sin(i*1.75))
				_sorrel(p,.079+.009*cos(i*2.),.73*i)
			_lance(Vector3(-.043,-.004,-.042),ray(-.36),.223,.062,ink("844520"),ink("de973e"))
			_sorrel(Vector3(-.01,.105,.002),.052,1.62)
		2:
			# Tapered offshoot, one fruit bud and a yellow leaf caught
			# across the fork. Its tip curls up on the leeward side.
			var base := Vector3(.13,-.01,-.118)
			var fork := Vector3(-.047,.024,.016)
			var tip := Vector3(-.156,.063,.033)
			var bud := Vector3(-.067,.076,.116)
			tube(base,fork,.012,.009,ink("402825"),ink("906032"),5)
			tube(fork,tip,.009,.004,ink("824b24"),ink("9f6a47"),4)
			tube(fork,bud,.008,.004,ink("835733"),ink("b77e34"),4)
			_bud(bud,Vector3(-.43,.47,.72))
			_lance(tip,ray(-1.77),.11,.041,ink("285039"),ink("93ab3f"))
			_lance(tip,ray(1.95),.137,.049,ink("355d35"),ink("b1bf54"))
			_lance(base.lerp(fork,.73),ray(.66),.187,.056,ink("58853b"),ink("d9be46"))
			_lance(Vector3(-.037,-.004,-.114),ray(.26),.169,.043,ink("8e451e"),ink("eb9f3e"))

func _bud(p: Vector3, axis: Vector3) -> void:
	loft(p,axis.normalized(),5,[.0,.007,.011,.019,.009,.0],[.0,-.003,.006,.023,.043,.052],
			[ink("62712e"),ink("77872f"),ink("96a138"),ink("d9af59"),ink("ffde97"),ink("ffefd3")])

func _sorrel(p: Vector3, size: float, angle: float) -> void:
	tube(-Y*.012,p,.004,.003,ink("456033"),ink("a8ba45"))
	var tint := ink("629038").lerp(ink("93bf45"),.5+.49*sin(angle*3.8))
	for i in 3:
		var x := ray(angle+TAU*i/3.)*size
		var z := x.cross(Y)
		var notch := p+x*.82+Y*.016
		var ridge := p+x*.53+Y*.009
		for signum: int in [-1,1]:
			var shoulder := p+x*.57+z*.54*signum+Y*.022
			var tip := p+x+z*.26*signum+Y*.028
			var vein := tint.lightened(.32)
			tri(p,shoulder,ridge,ink("254d33"),tint,vein)
			tri(ridge,shoulder,tip,vein,tint,tint.lightened(.16))
			tri(ridge,tip,notch,vein,tint.lightened(.16),tint.darkened(.09))

func _blossom(p: Vector3, size: float, petal: Color, axis := Y) -> void:
	var tilt := Basis(Quaternion(Y,axis.normalized()))
	tube(-Y*.012,p,.005,.003,ink("375829"),ink("839836"))
	for i in 5:
		var d := tilt*ray(TAU*i/5.)*size
		var tip := p+d+tilt.y*(.016+.011*sin(i*3.6))
		blade(p,p+d*.54+tilt.y*.012,tip,d.cross(tilt.y)*.38,-tilt.y*.008,ink("ec9c4d"),petal,.72)
	loft(p,tilt.y,5,[.0,size*.23,size*.27,.0],[-.003,.005,.012,.019],
			[ink("ba6621"),ink("bc5e21"),ink("ffbd1c"),ink("fff39a")])

func _lance(p: Vector3, d: Vector3, length: float, width: float, shade: Color, light: Color) -> void:
	var z := d.cross(Y)
	var low := p
	var high := p+d*length+Y*.056
	var centre := p+d*(length*.49)+Y*.013
	var mid := shade.lerp(light,.64)
	for j: int in [-1,1]:
		var a := centre + z*width*j + Y*(.014+.007*j)
		var b := high.lerp(a,.4)+z*width*.26*j-Y*.008
		# Split the actual fold along its vein. A separate ribbon would
		# shimmer at grazing angles and cast a disconnected contact.
		var rib := centre+z*.0037*j
		var vein := centre+Y*.004
		tri(low,vein,rib,shade,light.lightened(.47),mid)
		tri(vein,high,rib,light.lightened(.47),light,mid)
		tri(low,rib,a,shade,light,mid)
		tri(rib,b,a,light,mid.lightened(.13),mid)
		tri(rib,high,b,light,light.lightened(.19),mid)


func autumn(kind: int) -> void:
	match kind:
		0:
			_maple(Vector3(-.071,.005,.014),-.33,.191,ink("c64423"))
			_maple(Vector3(.049,.001,-.07),-2.21,.146,ink("eb8f21"))
			_key(Vector3(.061,.0,.118),.29,.127)
		1:
			# Two joined samaras. One wing is lifted by the twig.
			tube(Vector3(-.198,-.004,-.053),Vector3(.14,.017,.114),
					.012,.006,ink("593428"),ink("956043"),5)
			_key(Vector3(-.04,.009,.039),-1.45,.177)
			_key(Vector3(.115,.0,-.125),1.25,.15)
			_lance(Vector3(-.059,.0,-.107),ray(2.88),.169,.053,ink("933822"),ink("eba127"))
		2:
			# Copper curl with an amber leaf caught under its rolled edge.
			_lance(Vector3(-.12,.001,.086),ray(-.14),.247,.057,ink("9c3321"),ink("f39925"))
			_maple(Vector3(.06,.009,.012),-1.71,.15,ink("dc6523"))
			_curl(Vector3(-.151,.0,-.071),.34,.233,.05)
			_curl(Vector3(.155,.0,.117),-1.19,.171,.033)

func autumn_second(kind: int) -> void:
	match kind:
		0:
			# A broad wine-red leaf pinned by the foot of a slender twig.
			_maple(Vector3(-.035,.001,.012),-.73,.211,ink("b93421"))
			_curl(Vector3(-.119,-.004,.027),.71,.191,.057)
			tube(Vector3(-.178,-.007,-.095),Vector3(-.038,.041,.094),.008,.005,ink("51302a"),ink("cf7544"))
			_lance(Vector3(.019,-.003,.137),ray(-.44),.174,.047,ink("ce6414"),ink("ffca46"))
			_key(Vector3(.124,-.003,-.012),.35,.112)
		1:
			# Paired keys resting against the fork at the end of a branch.
			var fork := Vector3(-.068,.032,.023)
			tube(Vector3(.122,-.007,-.086),fork,.011,.008,ink("51362f"),ink("9e623b"),5)
			tube(fork,Vector3(-.169,-.002,-.046),.008,.005,ink("a4673d"),ink("633622"))
			tube(fork,Vector3(-.101,.006,.121),.008,.004,ink("9e5730"),ink("cb8958"))
			_key(Vector3(-.112,-.002,-.013),.07,.203)
			_lance(Vector3(.045,-.002,.075),ray(-.16),.144,.062,ink("7b3724"),ink("cc541e"))
			_curl(Vector3(.137,-.002,-.129),2.88,.207,.037)
		2:
			# Litter tucked into an eddy, several stages of desiccation.
			_curl(Vector3(-.065,-.005,.029),-1.82,.194,.057)
			_curl(Vector3(-.033,-.003,-.013),.71,.211,.064)
			_lance(Vector3(-.124,-.002,.016),ray(.65),.188,.051,ink("883525"),ink("f5b321"))
			_maple(Vector3(.083,.003,-.028),-.37,.138,ink("e38a13"))
			_key(Vector3(-.078,-.004,.068),3.46,.13)

func _maple(p: Vector3, angle: float, length: float, colour: Color) -> void:
	var heel := p+Y*.014
	var d := ray(angle)
	tube(p-d*(length*.55)-Y*.015,heel,.004,.003,ink("71321f"),ink("ffb451"))
	# Serrated silhouette, five lobes, pinched sinuses and raised veins.
	var outline := PackedVector3Array()
	for i in range(-2,3):
		var head := ray(angle+i*.92)*length
		var crosswise := head.cross(Y)
		var s := 1.-.163*absf(i)
		var tip := p+head*s+Y*(.032+.019*sin(i*3.71+angle))
		var dye := colour.darkened(.083*absf(i))
		outline.append(p+head*(.35*s)-crosswise*.20*s+Y*.012)
		outline.append(p+head*(.68*s)-crosswise*.23*s+Y*.018)
		outline.append(p+head*(.62*s)-crosswise*.11*s+Y*.021)
		outline.append(tip)
		outline.append(p+head*(.71*s)+crosswise*.109*s+Y*.021)
		outline.append(p+head*(.74*s)+crosswise*.208*s+Y*.012)
		outline.append(p+head*(.36*s)+crosswise*.178*s+Y*.009)
		var rib := heel.lerp(tip,.49)+Y*.012
		var vein := dye.lerp(ink("ffd477"),.69)
		var first := outline.size()-7
		var west := rib-crosswise*.023
		var east := rib+crosswise*.023
		for k in 6:
			tri(west if k<3 else east,outline[first+k],outline[first+k+1],dye,dye.lightened(.16),dye)
		tri(heel,outline[first],west,colour.darkened(.29),dye,dye.lightened(.08))
		tri(heel,east,outline[first+6],colour.darkened(.29),dye,dye.darkened(.16))
		if first > 0:
			tri(heel,outline[first-1],outline[first],colour.darkened(.35),dye,colour)
		tri(heel,east,west,vein,vein,dye)
		tri(east,tip,west,vein,colour,dye)


func _key(p: Vector3, angle: float, size: float) -> void:
	for signum: int in [-1,1]:
		var d := ray(angle+signum*.83)
		var base := p+d*.02-Y*.013
		loft(base,Y,5,[.018,.024,.0],[.0,.03,.048],[ink("723a1d"),ink("b26627"),ink("e8ac48")])
		var end := p+d*size+Y*.031
		var a := base + Y*.027
		var b := end + d.cross(Y)*(.029*signum) + Y*.022
		var z := d.cross(Y)*(.054*signum)
		blade(a,a.lerp(end,.59),b,z*.47,Y*.011,ink("a7521c"),ink("ffcf63"),.61)
		tri(a,end,b,ink("cc6935"),ink("a55723"),ink("ffda7d"))

func _curl(p: Vector3, angle: float, span: float, w: float) -> void:
	var dir := ray(angle)
	var crosswise := dir.cross(Y)
	var a := p
	var b := p
	for i in 8:
		var s := i/7.
		var c := p+dir*span*(s-.22*smoothstep(.71,1.,s))+Y*(.001+.087*s*s)
		var width := (.06+sin(s*PI))*w
		var left := c-crosswise*width+Y*width*.47
		var right := c+crosswise*width-Y*width*.17
		if i > 0:
			strip(a,b,right,left,ink("8e311a").lerp(ink("e8772e"),s),ink("df6320").lerp(ink("ffba54"),s))
		a = left
		b = right
