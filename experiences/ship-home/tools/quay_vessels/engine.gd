# SPDX-License-Identifier: GPL-3.0-or-later
extends "yard.gd"
## Shallow draught engines. Attach fittings to the bearing or to a moving
## member at its rest pose. No separate draw or node per moving part.

func drive() -> void:
	var axle: Vector4 = Boat.DRIVES[family]
	var p := Vector3(axle.x,axle.y,0.)
	if family==JET:
		for hand: float in HANDS: nozzle(p+Z*axle.z*hand,hand)
		return
	joint = DRIVE
	var beam := 1.61 if family==PACKET else 1.45
	rod(p-Z*beam,p+Z*beam,.106,"bronzite",10)
	joint = FIXED
	if family==WHEEL: buckets(p,2.43)
	for hand: float in HANDS:
		if family==PACKET:
			buckets(p+Z*axle.z*hand,.432)
			paddle_box(p,hand)
			crosshead(p,hand)
		else:
			bearing(p,hand)

# Radial floats, their straps and the iron wheel bands rotate together.
func buckets(p: Vector3, width: float) -> void:
	joint = DRIVE
	var count := 8 if family==PACKET else 10
	var rim_radius := .742 if family==PACKET else .77
	for j in count:
		var a := TAU*j/count
		var rot := Basis(Z,a)
		var mount := p+rot.x*rim_radius
		box(mount+rot.x*.042,Vector3(.212,.067,width),
				"elder" if j%2 else "copper",0.,0.,rot)
		for hand: float in HANDS:
			var end := p+Z*hand*(width*.5-.048)
			rod(end,end+rot.x*rim_radius,.045,"bronzite",4,.026)
			if not far:
				box(end+rot.x*(rim_radius-.014),Vector3(.14,.093,.038),"brass",0.,0.,rot)
	for hand: float in HANDS:
		var h := Z*hand
		var end := p+h*(width*.5-.048)
		hoop(end,X*rim_radius,Y*rim_radius,.048,"honey",count*3)
		rod(end-h*.046,end+h*.047,.19,"sea",7 if far else 12,.121)
		if not far: hoop(end+h*.04,X*.125,Y*.125,.024,"brass",14)
	joint = FIXED

func paddle_box(p: Vector3, hand: float) -> void:
	var h := Z*hand
	# Concentric sheet rolled over the wheel. The open cheek exposes the
	# cranks, and the flange lands on the hull either side of the axle.
	var count := 9 if far else 20
	var under := PackedVector3Array()
	var upper := PackedVector3Array()
	for i in count+1:
		var a := lerpf(.142,PI-.142,float(i)/count)
		var n := X*cos(a)+Y*sin(a)
		under.append(p+.953*n)
		upper.append(p+1.06*n)
	var shell := []
	for z: float in [.932,1.60]:
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		for i in count+1:
			low.append(under[i]+h*z)
			high.append(upper[i]+h*z)
		grid([low,high],"pearl",-hand if z>1. else hand)
		shell.append(high)
		if not far and z>1.:
			tube(high,.024,"brass",false,5)
			tube(low,.023,"copper",false,5)
	grid(shell,"sea",hand)
	grid([under_out(under,h*.932),under_out(under,h*1.60)],"bronzite",-hand)
	for sign_x: float in HANDS:
		var foot := p+X*sign_x*.995+h*1.269+Y*.166
		plank(foot,Vector3(.119,.10,.697),"depth")
		if far: continue
		rod(foot-h*.231,foot+h*.311,.039,"brass",6)
		for i: int in [4,7]:
			var a := i*PI/22.
			var n := X*sign_x*cos(a)+Y*sin(a)
			rod(p+1.07*n+h*.94,p+1.07*n+h*1.595,.02,"brass",5)

func under_out(points: PackedVector3Array, offset: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for point in points: out.append(point+offset)
	return out

func crosshead(p: Vector3, hand: float) -> void:
	var h := Z*hand
	var pin := p+X*Boat.THROW
	var shoe := pin+X*Boat.LINK
	joint = DRIVE
	rod(p+h*1.582,p+h*1.64,.143,"brass",10)
	rod(p+h*1.612,pin+h*1.612,.082,"copper",7)
	rod(pin+h*1.602,pin+h*1.738,.047,"brass",8)
	joint = ROD
	rod(pin+h*1.678,shoe+h*1.678,.049,"steel",6,.034)
	for centre: Vector3 in [pin,shoe]:
		rod(centre+h*1.642,centre+h*1.716,.084,"brass",9)
		if not far: rod(centre+h*1.716,centre+h*1.745,.047,"bronzite",7)
	joint = SHOE
	badge(shoe+h*1.578,Vector3(.189,.207,.104),"copper",.031)
	rod(shoe+h*1.53,shoe+h*1.68,.044,"bronzite",7)
	joint = FIXED
	for up: float in HANDS:
		rod(shoe-X*.54+h*1.584+Y*up*.134,shoe+X*.208+h*1.584+Y*up*.134,.026,"steel",5)
	for dx: float in [-.36,.208]:
		var foot := shoe+X*dx
		# Keep the backplate inside z=1.50. Only the upper and lower
		# flanges reach the ways, leaving the sliding shoe's channel open.
		badge(foot+h*1.183,Vector3(.092,.324,.632),"depth",.029)
		for up: float in HANDS:
			var seat := foot+h*1.541+Y*up*.15
			box(seat,Vector3(.087,.047,.155),"depth")
			if not far: rivet(seat+h*.078,h,"lightgold",.021)

func bearing(p: Vector3, hand: float) -> void:
	var h := Z*hand
	var axle := p+h*1.343
	for up: float in HANDS:
		# Stay outside the 1.215 m blade ends through the entire sweep.
		var anchor := p+X*1.26+Y*(up*.31-.022)+h*1.346
		rod(anchor,axle,.097,"depth",6,.072)
		if not far: rod(anchor+Y*.058,axle+Y*.045,.029,"brass",5)
	rod(axle-h*.087,axle+h*.079,.2,"sea",10)
	rod(axle+h*.081,axle+h*.119,.157,"brass",9)
	joint = DRIVE
	rod(axle+h*.106,axle+h*.171,.079,"bronzite",6)
	if not far: rod(axle+h*.153-Y*.063,axle+h*.153+Y*.063,.024,"lightgold",6)
	joint = FIXED
	# A high spray hood leaves the turning floats visible from the quay.
	plank(p+X*.76+Y*1.016+h*.627,Vector3(.962,.103,1.254),"sea",.095)
	rod(axle,p+X*.4+Y*1.02+h*1.273,.044,"bronzite",6)
	rod(p+X*.302+Y*1.016,p+X*.302+Y*1.016+h*1.25,.054,"brass",6)
	badge(p+X*1.288+Y*.628+h*.973,Vector3(.31,.71,.422),"pearl",.046)

func nozzle(p: Vector3, hand: float) -> void:
	var h := Z*hand
	# Flared shroud with an actual bore. Rotor blades are pitched in
	# opposite directions on each side of the keel to cancel torque.
	var bands := [[.91,.448,"depth"],[.51,.489,"sea"],[.18,.55,"honey"],
		[-.195,.55,"brass"],[-.276,.5,"black"],[-.276,.432,"steel"],
		[.39,.414,"bronzite"],[.65,.396,"keel"]]
	var prev := PackedVector3Array()
	var count := 9 if far else 18
	for band: Array in bands:
		var row := PackedVector3Array()
		for j in count:
			var t := TAU*j/count
			row.append(p+X*band[0]+(Y*cos(t)+Z*sin(t))*band[1])
		if not prev.is_empty(): grid([prev,row],band[2],-1.,true)
		prev = row
	rod(p+X*.94,p-X*.021,.129,"bronzite",9)
	joint = DRIVE
	rod(p+X*.046,p-X*.243,.174,"copper",12,.093)
	rod(p-X*.233,p-X*.291,.095,"brass",9,.061)
	for j in 6:
		var rot := Basis(X,j*TAU/6.)*Basis(Y,hand*.58)
		box(p+rot.y*.258-X*.088,Vector3(.046,.292,.134),"steel",.0,.0,rot)
	joint = FIXED
	var head := p+X*.994+Y*.966
	plank(head,Vector3(1.03,.355,.864),"depth",.167,.024)
	plank(head+Y*.169,Vector3(.89,.063,.772),"pool",.137)
	var exhaust := PackedVector3Array([head-X*.39,p+X*.337+Y*.966,
			p+X*.201+Y*.836,p+X*.201+Y*.474])
	tube(exhaust,.113,"copper",false,9)
	if far: return
	for j in 5:
		rod(head+X*(.34-j*.157)+Y*.196-h*.278,head+X*(.34-j*.157)+Y*.196+h*.278,.032,"bronzite",6)
	hoop(p-X*.159,Y*.549,Z*.549,.025,"copper",16)
	hoop(p+X*.201+Y*.608,X*.114,Z*.114,.025,"brass",12)
