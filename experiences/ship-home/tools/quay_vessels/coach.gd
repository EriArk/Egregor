# SPDX-License-Identifier: GPL-3.0-or-later
extends "cabin.gd"
## Through boarding from either side. Two inward-facing padded benches under
## a sprung awning, a raised lantern roof or a swept hard top respectively.
const PIERS: Array[float] = [-1.113,.936,2.44]

func vessel() -> void:
	planking()
	rails()
	drive()
	bridge()
	windlass()
	if passenger: saloon()

func bench(x: float, direction: float) -> void:
	var back := X*x+Y*.399
	var f := X*direction
	var frame := "elder" if family!=JET else "pearl"
	var cushion := "leather" if family!=WHEEL else "twill"
	plank(back+f*.222,Vector3(.637,.139,2.367),frame,.092,.014)
	badge(back+Y*.252,Vector3(2.315,.731,.091),frame,.084,END)
	for hand: float in HANDS:
		var foot := X*x+Z*hand*.966+f*.198
		badge(foot+Y*.166,Vector3(.471,.339,.148),"depth",.072)
		var rail := X*x+Z*hand*1.153+Y*.644
		rod(rail,rail+f*.411,.046,"brass",7)
		if not far:
			rod(rail+f*.411,rail+f*.411-Y*.221,.034,"bronzite",6)
			rod(rail+Y*.341,rail+Y*.341-Z*hand*1.153,.037,"brass",6)
	for j in 3:
		var seat := back+Z*(j-1)*.728
		plank(seat+f*.27+Y*.115,Vector3(.494,.104,.707),cushion,.073,.015)
		badge(seat+Y*.341+f*.081,Vector3(.691,.356,.105),cushion,.068,END)
		if not far:
			badge(seat+Y*.499+f*.082,Vector3(.681,.069,.111),"tan",.021,END)

# The ribs are sampled on the same cross section as the fabric, including
# the vent ridge over the fen seats and the stepped roof of the jet tender.
func section_at(x: float, z: float) -> Vector3:
	var k := absf(z)/1.46
	var y := 1.628+.355*sqrt(maxf(.0,1.-k*k))
	if family==WHEEL: y = 1.648+.211*(1.-k)+.223*(1.-smoothstep(.39,.476,k))
	if family==JET: y = 1.969-.228*maxf(.0,k-.517)*2.-.057*(x+1.3)
	return Vector3(x,y,z)

func canopy_row(x: float, offset: float) -> PackedVector3Array:
	var path := PackedVector3Array()
	for z: float in [-1.46,-1.378,-1.136,-.732,-.51,.0,.51,.732,1.136,1.378,1.46]:
		path.append(section_at(x,z)+Y*offset)
	return path

func saloon() -> void:
	bench(-1.074,1.)
	bench(2.389,-1.)
	plank(Vector3(.251,.026,0.),Vector3(1.056,.055,3.304),"depth",.066)
	for hand: float in HANDS:
		var h := Z*hand
		plank(Vector3(.251,.067,hand*1.508),Vector3(1.049,.038,.286),"brass",.035)
		if not far:
			for i in 2:
				plank(Vector3(.251,.092,hand*(1.436+.103*i)),Vector3(.916,.019,.045),"black")
		for x: float in PIERS:
			var foot := X*x+h*1.334
			var high := section_at(x,foot.z)
			rod(foot,high,.043,"brass",6,.035)
			rod(foot,foot+Y*.186,.082,"depth",7,.067)
			if not far:
				rod(high-Y*.337,section_at(x,hand*1.035),.024,"brass",6)
				rod(high-Y*.099,high,.068,"bronzite",7)
		# A grip fixed at the boarding gap. The front bay is protected
		# by a glazed end and a low rail just in front of the seat.
		var post := X*PIERS[1]+h*1.334
		rod(post+Y*.814,post+Y*.814+X*1.51,.046,"elder",7)
		if not far:
			tube(PackedVector3Array([post+Y*.545,post+Y*.614-X*.107,
					post+Y*1.147-X*.107,post+Y*1.221]),.033,"steel",false,6)
			var bay := Vector3(1.669,1.205,hand*1.32)
			rod(bay-X*.702,bay+X*.772,.018,"brass",6)
			rod(bay-Y*.381,bay+Y*.406,.024,"brass",6)
		var edge := PackedVector3Array()
		for x: float in [-1.287,-.009,1.397,2.626]:
			edge.append(section_at(x,hand*1.46))
		tube(edge,.054,"honey",false,7)
		if family==WHEEL and not far:
			for i in 10:
				var centre := Vector3(-1.081+.39*i,1.582,hand*1.46)
				badge(centre,Vector3(.375,.204,.042),"awning" if i%2 else "pearl",.091)
	var skin_key: String = ["sea","awning","pool"][family]
	var first := canopy_row(-1.287,.0)
	var last := canopy_row(2.626,.0)
	grid([first,last],skin_key)
	grid([canopy_row(-1.287,-.038),canopy_row(2.626,-.038)],"age",-1.)
	# Long fanlights throw a highlight down the roof from overhead.
	var z0: float = [.44,.375,.647][family]
	var a := section_at(-.938,.0).y
	var c := section_at(2.201,.0).y
	var top := Vector3(.632,(a+c)*.5+.023,0.)
	var rot := Basis(Z,atan2(c-a,3.139))*FLAT
	box(top,Vector3(3.139,z0*2.,.082),"brass",.0 if far else .106,.015,rot,2)
	box(top+Y*.049,Vector3(3.018,z0*2.-.11,.029),"screen",.0 if far else .073,.0,rot,2)
	for i in 4:
		var x := -.927+1.037*i
		var arch := canopy_row(x,.016)
		if not far: tube(arch,.024,"brass" if family!=JET else "pearl",false,5)
		var beam := section_at(x,.0)+Y*.086
		rod(beam-Z*z0,beam+Z*z0,.031,"honey",6)
	for index: int in [0,-1]:
		var row := first if index==0 else last
		var normal := -X if index==0 else X
		var bottom := canopy_row(row[0].x,-.038)
		grid([bottom,row],"honey",-normal.x)
		tube(row,.056,"brass",false,7)
		var soffit := X*row[0].x+Y*row[0].y
		rod(soffit-Z*1.46,soffit+Z*1.46,.047,"brass",6)
		var cap := Vector3(PIERS[index],1.296,0.)
		badge(cap,Vector3(2.593,.517,.075),"depth",.093,END)
		badge(cap+normal*.033,Vector3(2.45,.4,.045),"screen",.079,END)
		for hand: float in HANDS:
			var upright := X*PIERS[index]+Z*hand*.704
			rod(upright+Y*.93,section_at(PIERS[index],upright.z),.033,"age",6)
			rod(upright+Y*1.589-Z*hand*.306,upright+Y*1.589+Z*hand*.306,.031,"warm",7)
		if not far:
			for h: float in [-1.,1.]:
				var elbow := Vector3(PIERS[index],1.37,h*1.337)
				rod(elbow,soffit+Z*h*1.362,.029,"brass",6)
