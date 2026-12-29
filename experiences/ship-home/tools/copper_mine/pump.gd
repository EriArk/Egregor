# SPDX-License-Identifier: GPL-3.0-or-later
extends "smith.gd"
## The engraved observation board does not move with the sump. The white
## depth scale under it and the sliding float report the actual water level.

func staff() -> void:
	beam(Y*Plan.FOOT,Y*3.396,.318,.296,"depth")
	slab(Y*(Plan.FOOT+.317),Vector3(1.074,.669,.981),"stone",.14)
	beam(-Y*5.33+Z*.15,Y*.313+Z*.15,.244,.037,"pearl")
	for i in 24:
		var p := Y*(.024-i*.223)+Z*.173
		var long_bar := i%4==0
		box(p-X*(.013 if long_bar else .061),Vector3(.236 if long_bar else .116,.066,.022),
				"leather" if long_bar else "dark")
	for i in 2:
		var foot := Y*(.486+i*2.444)-Z*.128
		beam(foot,foot-X*.38-Z*.592,.133,.166,"bronzite")
	var p := Y*1.787
	panel(p,Vector3(1.074,2.684,.296),"copper",.146)
	panel(p+Z*.137,Vector3(.952,2.541,.096),"keel",.112)
	for i in 8:
		var mark := Y*(.832+i*.278)+Z*.197
		code = float(i+1)
		panel(mark,Vector3(.759,.151,.048),"mark",.042)
		rivet(mark+X*.424,Z,"brass",.025)
	code = .0
	for hand: float in HANDS:
		var piece := p+Y*hand*1.222
		beam(piece-X*.6,piece+X*.6,.113,.377,"brass")
	lamp(Y*3.287,.157,"tell")
	rod(Y*3.04,Y*3.336,.124,"brass",8)
	var centre := Plan.ROSE
	for sign_y: float in HANDS:
		rod(centre+Y*sign_y*.377,X*-.34+Y*(centre.y+.694*sign_y),.077,"brass",6)
	rod(centre-Z*.162,centre+Z*.082,.677,"bronzite",20)
	rod(centre+Z*.078,centre+Z*.103,.597,"depth",20)
	wheel_rim(centre+Z*.087,.629,.054,"brass")
	for j in 8:
		var arm := Y.rotated(Z,-j*TAU/8.)
		rod(centre+Z*.1+arm*.472,centre+Z*.14+arm*.472,.059,"pearl",7)

func notch() -> void:
	beam(Z*.16-Y*.137,Y*.41+Z*.16,.093,.064,"lightgold")
	rod(Y*.472+Z*.149,Y*.472+Z*.211,.121,"tell",8,.091)
	rod(Z*.081,Z*.224,.117,"brass",9,.087)
	rivet(Z*.22,Z,"tell",.065)

func buoy() -> void:
	# Open centre. The float can slide the whole length of the square rule.
	for sign_y: float in HANDS:
		rim(Y*sign_y*.105,Vector2(.99,.852),.213,.094,"brass",FLAT,2,6)
	rim(Vector3.ZERO,Vector2(.997,.864),.211,.101,"honey",FLAT,2,6)
	panel(Z*.452,Vector3(.761,.162,.142),"diffuser",.039)
	for hand: float in HANDS:
		var float_p := X*hand*.513
		rod(float_p-Y*.147,float_p+Y*.264,.134,"copper",8,.08)
		rod(float_p+Y*.243,float_p+Y*.332,.095,"lit",7)

func pipes() -> void:
	# Suction through a foot strainer. Bypass returns above the pit,
	# the repaired main continues through the west rock.
	var foot := Vector3(-8.715,-5.618,-5.283)
	bent(PackedVector3Array([foot,Vector3(-8.715,1.16,-5.283),
			Vector3(-8.715,1.16,-1.98),Vector3(-8.33,1.16,-1.98),
			Vector3(-8.33,1.16,-.702)]),.448,.202,"pool",10)
	for i in 5: collar(foot+Y*(.214+i*1.269),Y,.202)
	rod(foot-Y*.215,foot+Y*.341,.394,"bronzite",10,.276)
	for i in 4: collar(foot+Y*(.119*i-.184),Y,.299,"steel")
	var elbow := Vector3(-8.98,3.45,-2.745)
	var tip := Plan.OUTLET
	bent(PackedVector3Array([Vector3(-8.98,3.45,.318),elbow,
			Vector3(-8.98,1.931,-2.745),Vector3(-8.98,1.931,tip.z),
			Vector3(tip.x,1.931,tip.z),tip]),.474,.163,"copper",10)
	rod(tip-Y*.065,tip+Y*.208,.292,"brass",11,.188)
	collar(elbow+Z*.86,Z,.163)
	collar(elbow-Y*.83,Y,.163)
	for i in 4:
		code = i*.18
		collar(Vector3(-8.467+.479*i,1.931,tip.z),X,.163,"bypass")
	bent(PackedVector3Array([Vector3(-8.464,.827,2.21),
			Vector3(-8.464,.827,2.647),Vector3(-8.464,1.755,2.647),
			Vector3(-12.189,1.755,2.647)]),.314,.172,"pool")
	for i in 4:
		code = i*.19
		collar(Vector3(-9.017-i*.585,1.755,2.647),X,.172,"main")
	code = .0
	for i in 2:
		var p := Vector3(-8.989,0.,-1.891-i*1.523)
		beam(p,p+Y*1.96,.221,.234,"bronzite")
		beam(p+Y*1.01,p+Y*1.01+X*.46,.13,.17,"brass")

func fall() -> void:
	rod(Vector3.ZERO,Vector3.DOWN,.187,"jet",9,.231)

func engine() -> void:
	slab(Y*.158,Vector3(4.533,.316,2.144),"stone",.224)
	slab(Y*.356,Vector3(4.207,.133,2.039),"copper",.177)
	panel(Y*1.276-Z*.202,Vector3(3.618,1.893,1.163),"depth",.213)
	panel(Y*1.422+Z*.391,Vector3(3.507,1.666,.069),"pool",.138)
	panel(Y*1.408+Z*.435,Vector3(3.268,1.482,.042),"keel",.14)
	# Stiff paired uprights and a cast arch supporting the pump cylinder.
	for x: float in [-1.819,.055,1.861]:
		var v0 := X*x+Z*.393
		beam(v0+Y*.36,v0+Y*3.617,.206,.311,"pool")
		for y: float in [.564,2.302,3.413]:
			panel(v0+Y*y,Vector3(.331,.174,.376),"brass")
			rivet(v0+Y*y+Z*.198,Z,"lightgold",.044)
	beam(Vector3(-1.89,3.594,.46),Vector3(1.993,3.594,.46),.213,.52,"chestnut")
	slab(Vector3(.088,3.794,.0),Vector3(4.107,.243,1.13),"sea",.129)
	bent(PackedVector3Array([Vector3(-1.787,2.243,-.246),Vector3(-1.787,3.454,-.246),
			Vector3(1.691,3.454,-.246),Vector3(1.691,2.199,-.246)]),.441,.161,"copper",10)
	for dx: float in HANDS:
		lamp(Vector3(1.772*dx,3.903,.0),.144,"beacon")
	rod(Plan.FLY-Z*.386,Plan.FLY+Z*.053,.211,"brass",10)
	var pump := Vector3(Plan.FLY.x,3.127,Plan.FLY.z+.166)
	rod(pump,pump+Y*.796,.237,"pool",10,.284)
	for i in 3:
		collar(pump+Y*(.084+.311*i),Y,.246)
		rod(pump-Z*.548+Y*(.084+.311*i),pump+Y*(.084+.311*i),.122,"bronzite",6)
	# Two aligned intake pipes, illuminated unions for temporary power.
	for sign_x: float in HANDS:
		var p := Plan.TUBE+X*sign_x*.396
		rod(p,p+Y*1.747,.049,"brass",7)
		for j in 3:
			code = float(j)*.21
			collar(p+Y*(j*.711+.118),Y,.064,"main" if sign_x>0. else "bypass")
	code = .0
	var base_p := Plan.TUBE
	for h: float in [.0,1.572]:
		var q := base_p+Y*h
		rod(q-Y*.088,q+Y*.07,.353,"brass",10)
		panel(q-Z*.151,Vector3(1.019,.12,.269),"copper")
	# Scale runs just to one side of a real filling indicator.
	for i in 9:
		var p := base_p+X*.31+Z*.258+Y*(.129+i*.164)
		rod(p-X*(.238 if i%2==0 else .141),p+X*.084,.019,"pearl",4)
		rod(p+X*.084,p+X*.084-Z*.273,.018,"brass",4)
	var dial := Plan.DIAL
	rod(dial-Z*.647,dial-Z*.086,.67,"bronzite",20)
	rod(dial-Z*.089,dial-Z*.016,.606,"age",20)
	wheel_rim(dial-Z*.036,.638,.066,"brass",24)
	for i in 17:
		var n := Y.rotated(Z,1.99-3.98*i/16.)
		rod(dial+n*.516,dial+n*(.376 if i%4==0 else .446),.026,"depth",5)
	for h: float in HANDS:
		rod(dial+X*h*.408-Y*.254,dial+X*h*.408-Y*.254+Z*.036,.071,
				"main" if h>0. else "bypass",8)
	panel(Vector3(.068,1.414,.63),Vector3(.479,1.021,.131),"copper",.122)
	tide_sign(Vector3(.068,1.414,.707),.695)
	valve(Vector3(-.007,.658,.929),.217,"leather")

func wheelcase() -> void:
	gear(Vector3.ZERO,.722,8,"brass","copper")
	rod(Z*.079,X*Plan.THROW+Z*.079,.087,"leather",7)
	rod(X*Plan.THROW+Z*.038,X*Plan.THROW+Z*.223,.069,"bronzite",8)

func link() -> void:
	beam(Vector3.ZERO,Y*Plan.BAR,.112,.064,"steel")
	for p: Vector3 in [Vector3.ZERO,Y*Plan.BAR]:
		rod(p-Z*.05,p+Z*.047,.117,"copper",10)
		rod(p+Z*.045,p+Z*.086,.059,"lightgold",7)

func piston() -> void:
	rod(Vector3.ZERO,Y*.829,.095,"steel",9)
	rod(Vector3.ZERO,Y*.161,.138,"brass",9,.108)

func needle() -> void:
	rod(Y*-.157+Z*.037,Y*.464+Z*.037,.067,"leather",5,.021)
	rod(-Z*.032,Z*.113,.107,"brass",9,.073)
	rivet(Z*.112,Z,"dark",.063)

func column() -> void:
	rod(Vector3.ZERO,Y,.233,"level",12)
