# SPDX-License-Identifier: GPL-3.0-or-later
extends "cutter.gd"
## Left is a record of the original drive position. The brass index is
## independent of the reversing witness, its flood float and the hoist.
func build(dest: String) -> int:
	drum(P.GAUGE_BASE)
	drum(P.ENGINE_BASE)
	gauge()
	hoist()
	flush(dest,"instruments")
	index()
	flush(dest,"index")
	float_arm()
	flush(dest,"float")
	windlass()
	flush(dest,"wheel")
	ram()
	flush(dest,"ram")
	return total

func drum(base: Vector3) -> void:
	block(base+Y*.10,Vector3(2.63,.20,1.27),INK,.20)
	block(base+Y*.22,Vector3(2.55,.10,1.21),STONE,.18)
	block(base+Y*.39,Vector3(2.51,.25,1.14),PETROL,.17,.91)
	block(base+Y*.54,Vector3(2.45,.12,1.13),COPPER,.14)
	block(base+Y*.617,Vector3(2.39,.054,1.06),PALE,.14)
	for i in 7:
		var c := base+X*(i-3)*.256+Y*.398+Z*.56
		bar(c-X*.057-Y*.083,c+X*.057+Y*.083,.044,.041,JADE)
	# Central flow seal set into both plinths.
	coin(base+Y*.39+Z*.597,.219,.06,OXIDE,12)
	coin(base+Y*.39+Z*.639,.178,.041,DEEP,12)
	wave(base+Y*.39+Z*.669,.133,AQUA)

func wave(p: Vector3, half_span: float, c: Color) -> void:
	for j in 2:
		var a := p-X*half_span+Y*(j-.5)*.071
		for k in range(1,9):
			var b := p+X*half_span*(k*.25-1.)+Y*((j-.5)*.071+.026*sin(k*PI*.25))
			bar(a,b,.017,.018,c)
			a = b

func gauge() -> void:
	var o := P.DIAL
	# A cut basalt seat. The upper arc is the broken stone ring of the
	# public flow gauge, with a bronze repair closing the fracture.
	block(o-Y*.29-Z*.312,Vector3(1.67,1.24,.75),STONE,.11,.94)
	coin(o-Z*.235,.85,.61,MALACHITE,32)
	arc(o-Z*.139,.818,.162,.52,PALE,28,-.12,PI+.27)
	arc(o+Z*.11,.805,.073,.12,RED,28,.066,TAU-.27)
	coin(o+Z*.097,.755,.13,OXIDE,32)
	coin(o+Z*.164,.716,.063,INK,40)
	arc(o+Z*.201,.724,.021,.024,BRASS,40)
	arc(o+Z*.206,.508,.024,.026,COPPER,40)
	coin(o+Z*.201,.452,.026,PETROL,32)
	coin(o+Z*.219,.391,.022,MALACHITE,32)
	arc(o+Z*.237,.365,.013,.012,JADE,32)
	for k in 8:
		var a := Y.rotated(Z,-TAU*k/8.)
		var b := Z.cross(a)
		var p := o+a*.62+Z*.207
		polygon([p+a*.084,p+b*.084,p-a*.084,p-b*.084],Z*.034,COPPER)
		polygon([p+a*.058,p+b*.058,p-a*.058,p-b*.058],Z*.046,PALE)
		for j in range(1,4):
			var d := a.rotated(Z,-TAU*j/32.)
			bar(o+d*.61+Z*.21,o+d*(.69 if j==2 else .66)+Z*.21,.016,.022,BONE)
		var pin := o+a.rotated(Z,PI/8.)*.794
		coin(pin+Z*.17,.032,.028,BRASS,6)
		# Paired claw inlays in the hollow of the dial.
		bar(o+a*.22+Z*.239,o+a*.307+b*.067+Z*.239,.025,.015,JADE)
		bar(o+a*.22+Z*.239,o+a*.307-b*.067+Z*.239,.025,.015,JADE)
	# Lamp and pressure line on the outside edge, away from the witness.
	var tap := o-X*.831-Z*.31
	rod(tap-Y*.95,tap+Y*.29,.096,.082,COPPER)
	coin(tap+Y*.32,.149,.15,OXIDE,8,Y)
	rod(tap+Y*.39,tap+Y*.657,.145,.097,LAMP)
	rod(tap+Y*.657,tap+Y*.78,.175,.043,BRASS)
	tube()

func tube() -> void:
	var o := P.STAFF
	block(o-Z*.261,Vector3(.69,1.86,.49),PETROL,.072)
	block(o-Z*.023,Vector3(.379,1.58,.045),INK)
	for s: float in [-1.,1.]:
		rod(o+X*s*.163-Y*.75+Z*.044,o+X*s*.163+Y*.75+Z*.044,.026,.026,BRASS,6)
		var p := o+Y*s*.774
		coin(p,.231,.132,RED,10,Y)
		coin(p-Y*s*.061,.215,.053,BRASS,10,Y)
		coin(p+Y*s*.094,.167,.064,MALACHITE,10,Y)
	rod(o+Y*.878,o+Y*1.036,.139,.099,COPPER,8)
	rod(o+Y*.986,o+Y*.986-Z*.497,.104,.104,COPPER,8)
	rod(o+Y*1.049-Z*.474,o-Y*1.04-Z*.474,.109,.109,JADE,8)
	block(o+Y*.842+Z*.184,Vector3(.261,.148,.098),MALACHITE,.014)
	wave(o+Y*.842+Z*.24,.098,STATE)
	# Eleven full graduations like those on the public relic. Between
	# each pair is a shorter half tick cut into the stone.
	var rule := o+X*.321
	block(rule+Z*.037,Vector3(.25,1.57,.113),OXIDE,.027)
	block(rule+Z*.101,Vector3(.202,1.51,.023),DEEP)
	for j in 21:
		var size := .18 if j%10==0 else (.118 if j%2==0 else .065)
		var p := rule+Y*(j-10)*.061+Z*.126-X*.10
		bar(p,p+X*size,.036 if j%10==0 else .021,.016,MILK if j%10==0 else BONE)
	bar(rule+X*.142-Y*.727+Z*.099,rule+X*.142+Y*.727+Z*.099,.044,.058,BRASS)

func index() -> void:
	# Pivot sits on the dial axis. A broad enamel lance and a single
	# illuminated socket read at a distance and from either approach.
	var o := Z*.285
	polygon([o-X*.086,o+Y*.415-X*.092,o+Y*.538,o+Y*.415+X*.092,o+X*.086],Z*.045,COPPER)
	polygon([o-X*.177+Y*.352,o+Y*.573,o+X*.177+Y*.352],Z*.058,BRASS)
	polygon([o-X*.047,o+Y*.375-X*.047,o+Y*.49,o+Y*.375+X*.047,o+X*.047],Z*.066,MILK)
	polygon([o-X*.101+Y*.376,o+Y*.512,o+X*.101+Y*.376],Z*.078,MILK)
	var tip := o+Y*.642
	arc(tip,.123,.035,.049,BRASS,8)
	gem(tip+Z*.033,.099,.105,.045,READ)
	coin(o,.158,.107,OXIDE,16)
	coin(o+Z*.068,.128,.063,BRASS,16)
	coin(o+Z*.109,.087,.043,JADE,12)
	gem(o+Z*.137,.046,.056,.034,AQUA)

func float_arm() -> void:
	var a := X*.46+Z*.17
	coin(a,.076,.104,COPPER,8)
	bar(a-Z*.019,a-X*.348-Z*.019,.032,.026,BRASS)
	polygon([a-X*.357,a-X*.197+Y*.066,a-X*.197-Y*.066],Z*.047,LAMP)
	var b := Z*.082
	coin(b,.091,.055,BRASS,10,Y)
	rod(b+Y*.026,b+Y*.111,.079,.022,STATE,8)
	rod(b-Y*.026,b-Y*.079,.079,.054,RED,8)

func hoist() -> void:
	var o := P.WHEEL
	# Two bearings on a fork support the wheel over the plinth.
	for s: float in [-1.,1.]:
		bar(o+X*s*.52-Y*.83-Z*.32,o-Z*.32,.224,.46,STONE)
		bar(o+X*s*.51-Y*.83-Z*.088,o-Z*.088,.085,.032,BRASS)
	coin(o-Z*.29,.348,.60,PETROL)
	coin(o-Z*.073,.282,.149,COPPER)
	coin(o-Z*.149,.196,.59,OXIDE)
	arc(o-Z*.205,.755,.115,.28,JADE,24,-.46,PI+.92)
	for j in 15:
		var t := PI*j/14.
		var v := X*cos(t)+Y*sin(t)
		bar(o+v*.767-Z*.12,o+v*(.897 if j%7==0 else .851)-Z*.12,.054,.16,BRASS)
	var q := o+X*.982-Z*.244
	block(q-Y*.277,Vector3(.361,1.18,.458),MALACHITE,.067)
	for s: float in [-1.,1.]:
		var v := q+X*s*.149
		rod(v-Y*.819,v+Y*.656,.043,.043,BRASS)
	for k in 3:
		block(q+Y*(k*.487-.474),Vector3(.451,.098,.54),RED,.052)
		block(q+Y*(k*.487-.474)+Z*.281,Vector3(.27,.062,.055),BRASS)
	# Ratchet drum and a pipe vanishing into the floor below the runners.
	var d := q-Z*.041+Y*.37
	coin(d,.205,.558,OXIDE,12)
	coin(d+Z*.32,.152,.119,JADE,12)
	gem(d+Z*.39,.087,.123,.043,BYPASS)
	rod(q-Z*.199+Y*.34,q-Z*.455+Y*.34,.097,.097,JADE)
	rod(q-Z*.397+Y*.38,q-Z*.397-Y*1.33,.123,.123,COPPER)
	coin(q-Z*.397-Y*1.239,.188,.16,OXIDE,10,Y)
	# Counterweight and shielded companion shaft.
	coin(o-Z*.552,.578,.134,RED,20)
	arc(o-Z*.472,.51,.071,.066,BRASS,20)

func windlass() -> void:
	var o := Z*.18
	arc(o,.626,.105,.129,OXIDE,32)
	arc(o+Z*.067,.625,.064,.041,BRASS,32)
	for i in 6:
		var d := Y.rotated(Z,TAU*i/6.)
		rod(o+d*.127,o+d*.606,.073,.043,COPPER,8)
		bar(o+d*.272+Z*.055,o+d*.466+Z*.055,.034,.028,LAMP if i==0 else BONE)
		rod(o+d*.552,o+d*.695,.074,.079,RED,8)
		coin(o+d*.624+Z*.08,.049,.053,BRASS,8)
		if i%3==0:
			var p := o+d*.643
			rod(p+Z*.051,p+Z*.312,.053,.073,MALACHITE)
			coin(p+Z*.307,.083,.048,BRASS,10)
			coin(p+Z*.344,.059,.027,AQUA,10)
	coin(o,.21,.173,RED,12)
	coin(o+Z*.086,.173,.092,BRASS,12)
	coin(o+Z*.154,.128,.073,PETROL,12)
	gem(o+Z*.205,.068,.093,.052,STATE)

func ram() -> void:
	rod(-Y*.93,Y*.10,.085,.085,RED,8)
	for i in 8:
		block(-Y*i*.112+Z*.083,Vector3(.145,.054,.065),BRASS)
	coin(Y*.11,.125,.12,COPPER,10,Y)
	rod(Y*.17,Y*.37,.111,.093,STATE)
	rod(Y*.37,Y*.484,.151,.041,BRASS,8)
