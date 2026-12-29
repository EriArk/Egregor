# SPDX-License-Identifier: GPL-3.0-or-later
extends "smith.gd"
## Riveted headstocks on two inclined bents. All members are in the pit
## frame so lowering the car does not lift the bridge, guides or rafters.
func head() -> void:
	for sign_z: float in HANDS:
		var face := Z*sign_z
		for hand: float in HANDS:
			var h := X*hand
			var footing := h*3.152+face*1.759
			var start := footing-Y*1.012
			var eave := h*2.461+face*1.444+Y*9.603
			var shoulder := start.lerp(eave,.676)
			var heel := h*2.013+face*1.168-Y*1.012
			slab(footing-Y*3.819,Vector3(1.296,5.655,1.271),"stone",.142)
			slab(start,Vector3(1.497,.302,1.446),"copper",.112)
			beam(start,eave,.446,.423,"depth")
			beam(start+face*.212,eave+face*.212,.25,.057,"pool")
			beam(start+face*.25,eave+face*.25,.051,.037,"brass")
			beam(heel+face*.63,shoulder,.278,.246,"chestnut")
			# The inner brace lands on a cross tie above the pier.
			beam(start,heel+face*.63,.292,.381,"bronzite")
			for i in 4:
				var pos := start.lerp(eave,.13+.181*i)
				panel(pos,Vector3(.555,.224,.567),"copper")
				if sign_z>0.:
					for dx: float in HANDS: rivet(pos+Z*.286+X*dx*.164,Z,"brass",.044)
				if i<3:
					var from := heel+face*.63
					var top := start.lerp(eave,.311+.181*i)
					beam(from.lerp(shoulder,(.13+.181*i)/.676),top,.112,.193,"brass")
			beam(shoulder,Vector3(hand*.986,6.273,sign_z*1.524),.224,.265,"elder")
			lamp(footing+Y*.52+face*.303,.103,"beacon")
			slab(footing+Y*.478+face*.221,Vector3(.467,.094,.557),"brass")
		var sill := face*1.528+Y*6.266
		beam(sill-X*3.544,sill+X*3.544,.316,.416,"chestnut")
		beam(sill-X*3.534+face*.22,sill+X*3.534+face*.22,.089,.058,"lightgold")
		beam(sill-X*3.197+Y*3.258,sill+X*3.197+Y*3.258,.278,.435,"depth")
		for hand: float in HANDS:
			var pivot := Plan.PULLEY+face*1.482
			beam(sill+X*(Plan.PITCH+1.112*hand),pivot,.172,.192,"bronzite")
		rod(Plan.PULLEY+face*1.36,Plan.PULLEY+face*1.623,.294,"brass",12)
		rod(Plan.PULLEY+face*1.614,Plan.PULLEY+face*1.705,.194,"bronzite",8,.156)
		var panel_p := sill-X*1.124+Y*1.638
		for h: float in HANDS:
			beam(panel_p+X*(.988*h)+Y*1.527,panel_p-X*(.988*h)-Y*1.526,.122,.172,"elder")
		panel(panel_p+face*.09,Vector3(1.282,1.382,.176),"pool",.19)
		if sign_z>0.:
			wheel_rim(panel_p+Z*.19,.555,.069,"copper")
			tide_sign(panel_p+Z*.207,.891)
	rod(Plan.PULLEY-Z*1.56,Plan.PULLEY+Z*1.56,.134,"bronzite",10)
	var cable := PackedVector3Array()
	for j in 25:
		var theta := j*PI/24.
		cable.append(Plan.PULLEY+Plan.PITCH*(X*cos(theta)+Y*sin(theta)))
	tube(cable,.043,"tan",false,6)
	for hand: float in HANDS:
		var right := X*hand
		# Twin T rails constrain the cage independently of the main rope.
		for z: float in HANDS:
			var rail := right*1.291+Z*z*1.214
			beam(rail+Y*Plan.FOOT,rail+Y*6.094,.157,.117,"steel")
			beam(rail+Z*z*.069+Y*Plan.FOOT,rail+Z*z*.069+Y*6.094,.251,.061,"bronzite")
		for i in 3:
			var tie := right*2.428+Y*(6.304+i*1.577)
			beam(tie-Z*1.542,tie+Z*1.542,.241,.289,"sea",X)
		var runner := X*(Plan.PITCH*2.)+Z*hand*.528
		beam(runner-Y*1.24,runner+Y*6.091,.12,.102,"bronzite")
		beam(runner+Y*6.12,runner+Z*hand*1.13+Y*6.12,.139,.139,"copper",X)
		beam(runner-Y*1.196,X*3.22+Z*hand*1.701-Y*1.196,.179,.16,"bronzite")
	# The ladder runs up the outside of the west bent. Keep the sweep of
	# the loaded cart free from the deck to the stone portal.
	var ladder := Vector3(-3.773,0.,-1.117)
	slab(ladder-Y*.08,Vector3(.907,.16,.909),"sea",.052)
	for hand: float in HANDS:
		var foot := ladder+Z*hand*.304
		beam(foot,foot+Y*7.011,.074,.088,"brass")
	for i in 18:
		var p := ladder+Y*(.211+i*.354)
		rod(p-Z*.31,p+Z*.31,.034,"steel",5)
	for height: float in [.0,2.75,5.63]:
		var post := Vector3(-3.087+height*.065,height,-1.728+height*.03)
		beam(ladder+Y*height-Z*.304,post,.105,.082,"bronzite")
	slab(Vector3(-2.969,6.296,0.),Vector3(1.477,.158,3.48),"pool")
	for z: float in [-.648,1.61]:
		var p := Vector3(-3.608,6.32,z)
		rod(p,p+Y*.874,.053,"brass",6)
	rod(Vector3(-3.608,7.193,-.648),Vector3(-3.608,7.193,1.61),.058,"brass",6)

func wheel() -> void:
	gear(Vector3.ZERO,1.047,10,"copper","lightgold")
	wheel_rim(-Z*.103,1.071,.075,"bronzite")
	for i in 5:
		var p := X.rotated(Z,i*TAU/5.)*.861+Z*.077
		rod(p,p+Z*.071,.066,"diffuser",6)

func hoist() -> void:
	rod(Vector3.ZERO,-Y,.043,"tan",6)

func return_line() -> void:
	hoist()

func counterweight() -> void:
	panel(Vector3.ZERO,Vector3(.898,1.592,.813),"keel",.088)
	for i in 5:
		panel(Y*(.531-i*.261),Vector3(.99,.164,.937),"copper" if i%2 else "steel")
	rod(Y*.788,Y*.866,.109,"brass",8)

func cage() -> void:
	slab(-Y*.106,Vector3(2.802,.212,2.058),"depth",.113)
	for hand: float in HANDS:
		var h := Z*hand
		beam(h*Plan.RAIL-X*1.401+Y*.061,h*Plan.RAIL+X*1.401+Y*.061,.122,.094,"steel")
		var low := h*.946
		beam(low-X*1.4-Y*.088,low+X*1.4-Y*.088,.217,.197,"stop")
		beam(low-X*1.401+Y*2.101,low+X*1.401+Y*2.101,.195,.196,"brass")
		beam(low-X*1.225+Y*.596,low+X*1.225+Y*.596,.093,.093,"steel")
		beam(low-X*1.225+Y*.883,low+X*1.225+Y*.883,.071,.077,"copper")
		for sign_x: float in HANDS:
			var post := low+X*sign_x*1.238
			beam(post-Y*.086,post+Y*2.082,.179,.167,"honey")
			for height: float in [.083,1.951]:
				var runner := post+Y*height
				panel(runner,Vector3(.27,.247,.181),"copper")
				rivet(runner+h*.095,h,"brass",.047)
				# Rear faces of slide blocks stop just inside the fixed T rail.
				panel(runner+h*.122,Vector3(.207,.133,.148),"bronzite")
			beam(post+Y*2.187,Y*2.888,.092,.119,"brass")
		for index in 5:
			var strut := low+X*(index-2)*.386
			rod(strut+Y*.095,strut+Y*.85,.026,"brass",5)
		var sill := low+Y*2.165
		panel(sill,Vector3(2.216,.167,.204),"depth")
		panel(sill+h*.113,Vector3(1.565,.075,.033),"diffuser",.03)
	# A water-shedding cap, triangular sling and rope thimble.
	slab(Y*2.249,Vector3(2.863,.132,2.108),"sea",.159)
	slab(Y*2.316,Vector3(2.674,.072,1.925),"pool",.126)
	rod(Y*2.777,Y*Plan.TOP,.167,"bronzite",10,.073)
	for hand: float in HANDS: lamp(X*hand*1.04+Y*2.342,.115,"beacon")

func run() -> void:
	# Rails lead directly over the water to the lit mouth of the adit.
	var start := -X*1.413
	var end := -X*11.39
	for hand: float in HANDS:
		var h := Z*hand
		beam(start+h*.71-Y*.273,end+h*.71-Y*.273,.353,.223,"depth")
		beam(start+h*Plan.RAIL+Y*.061,end+h*Plan.RAIL+Y*.061,.122,.094,"steel")
	for i in 19:
		var p := start-X*(.178+i*.533)-Y*.069
		beam(p-Z*.86,p+Z*.86,.129,.213,"elder",X)
	for j in 3:
		var p := -X*(3.181+3.34*j)
		for hand: float in HANDS:
			var ground := p+Z*hand*.722
			beam(ground+Y*Plan.FOOT,ground-Y*.265,.243,.24,"chestnut")
			beam(ground-Y*2.419,ground-X*1.413-Y*.402,.178,.21,"brass")
			if j>0:
				beam(ground-Y*2.419,ground+X*1.413-Y*.402,.178,.21,"brass")
	# A cut stone portal with full daylight clearance for the returning ore.
	var pit := -X*9.671
	for hand: float in HANDS:
		var foot := pit+Z*hand*1.428
		beam(foot+Y*Plan.FOOT,foot+Y*3.614,.472,.711,"stone")
		beam(foot+X*.386+Y*.091,foot+X*.386+Y*3.521,.277,.184,"chestnut")
		lamp(foot+X*.51+Y*2.228,.157)
	var crown := pit+Y*3.535
	beam(crown-Z*1.988,crown+Z*1.988,.468,.902,"copper",X)
	slab(crown+Y*.34,Vector3(2.211,.236,4.134),"pool",.091)
	for i in 3:
		var p := crown-X*.192-Y*(.384+i*.192)
		beam(p-Z*1.296,p+Z*1.296,.112,.129,"age",X)

func cart() -> void:
	for dx: float in HANDS:
		var centre := X*dx*.597+Y*.36
		rod(centre-Z*.56,centre+Z*.56,.072,"bronzite",7)
		for hand: float in HANDS:
			var h := Z*hand
			var hub := centre+h*Plan.RAIL
			rod(hub-h*.068,hub+h*.065,.238,"tyre",12)
			rod(hub+h*.065,hub+h*.085,.119,"bronzite",7)
			rivet(hub+h*.071+Y*.173,h,"tyre",.034)
	slab(Y*.593,Vector3(1.788,.113,1.182),"bronzite",.071)
	slab(Y*.766,Vector3(1.658,.347,1.081),"depth")
	for hand: float in HANDS:
		panel(Y*.91+Z*hand*.55,Vector3(1.864,.573,.109),"copper",.097,Basis(X,hand*.24))
		panel(Y*.91+X*hand*.84,Vector3(1.171,.561,.128),"sea",.083,Basis(Z,-hand*.24)*Plan.FACE)
		beam(X*hand*.906+Y*1.168-Z*.668,X*hand*.906+Y*1.168+Z*.668,.122,.124,"brass",X)
		beam(X*.95+Y*1.168+Z*hand*.61,-X*.95+Y*1.168+Z*hand*.61,.125,.122,"brass")
	for i in 5:
		for j in 3:
			ballast(Vector3((i-2)*.329,1.103+.104*sin(2.15*i+j),(j-1)*.33),.367,i*3.4+j*2.)
	for i in 3:
		ballast(Vector3((i-1)*.382,1.392,.083*sin(i*3.)),.329,i*4.3)

func _eaves() -> void:
	for hand: float in HANDS:
		var side := Z*hand
		var p := Y*9.642+side*2.091
		beam(p-X*3.631,p+X*3.631,.212,.214,"brass")
		for x: float in HANDS:
			beam(p+X*x*2.444,p+X*x*2.444-side*.932,.181,.183,"chestnut",X)
			lamp(p+X*x*3.23+Y*.1,.134,"beacon")

func bonnet() -> void:
	_eaves()
	var last := Vector3.ZERO
	for i in 11:
		var a := PI*i/10.
		var p := Z*cos(a)*2.021+Y*(9.698+.973*sin(a))
		if i>0:
			var delta := p-last
			var rot := Basis(X,atan2(delta.y,-delta.z))
			box(last.lerp(p,.5),Vector3(7.106,.144,delta.length()+.042),"pool" if i%2 else "sea",0.,0.,rot)
			for h: float in HANDS:
				rod(last+X*h*3.51,p+X*h*3.51,.093,"brass",6)
		last = p

func gable() -> void:
	_eaves()
	for hand: float in HANDS:
		var rise := Vector3(0.,11.51,0.)
		var foot := Vector3(3.575*hand,9.662,0.)
		beam(foot,rise,.227,4.286,"sea")
		for j in 3:
			var bit := Z*(j-1)*2.118
			beam(foot+bit,rise+bit,.199,.186,"lightgold")
	beam(Y*9.629,Y*11.493,.163,.224,"copper")
	rod(Y*11.57-Z*2.322,Y*11.57+Z*2.322,.122,"brass",8)
	lamp(Y*11.681,.181)

func lantern() -> void:
	_eaves()
	slab(Y*9.776,Vector3(7.06,.241,4.248),"pool",.132)
	slab(Y*10.214,Vector3(4.818,.69,2.766),"depth",.119)
	slab(Y*10.591,Vector3(5.31,.179,3.338),"copper",.106)
	for j in 7:
		panel(Vector3((j-3)*.622,10.219,1.384),Vector3(.531,.354,.082),"diffuser",.067)
	for hand: float in HANDS:
		var foot := X*2.972*hand
		rod(foot+Y*9.881,foot+Y*11.111,.151,"bronzite",9,.108)
		rod(foot+Y*11.,foot+Y*11.267,.154,"brass",9,.235)
