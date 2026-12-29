# SPDX-License-Identifier: GPL-3.0-or-later
extends "motifs.gd"
## Hand cut sections of the same C-shaped basin. Centre and visitor
## corridor are empty. The sill between the two cheeks is below low tide.
func cut(id: String) -> void:
	init(id)
	ridge(-191.,-67.,.023,.74,.029,11,bed)
	ridge(-71.,24.,.059,.79,.032,10,bed)
	ridge(22.,57.,.11,.71,.013,5,bed)
	ridge(124.,168.,.09,.74,.015,6,bed)
	match family:
		"orchard": limestone()
		"autumn": shale()
		"prism": geode()
		"fen": peat()
		"reed": shoal()
		"steppe": sandstone()
		"ember": basalt()
	# At range retain the rock strata, alcoves and main silhouette.
	# The next objects are the very small intertidal inhabitants.
	coarse = faces.duplicate()
	wrack()
	strandline()

func limestone() -> void:
	ridge(-175.,-113.,.17,.98,.157,7,lip)
	ridge(-145.,-81.,.03,.51,.093,6,pearl)
	ridge(-86.,-43.,.10,.97,.064,5,bed)
	ridge(-49.,-15.,.27,.99,.204,6,lip)
	ridge(15.,42.,.28,.88,.086,6,bed)
	var p := seat(Vector3(-.93,.128,.033),.285,.292,-.46,10,lip)
	rosette(p,.167,.092,10)
	var q := seat(Vector3(.931,.137,-.128),.268,.203,-.38,9,bed)
	coil(q,.131,-.3)
	colony(q+Z*.094-X*.067,.012,4,leaf)
	var t := seat(Vector3(.674,.081,-.32),.136,.121,.24,7,lip)
	valve(t,.09,-.98,bud)

func shale() -> void:
	for j in 5:
		var a := -182.+j*30.8
		ridge(a,a+39.,.24,.96,.10+.075*sin(5.*j+.4),4,bed if j%2 else lip)
	ridge(-103.,-28.,.071,.49,.066,9,lip)
	ridge(-8.,38.,.48,.94,.158,5,bed)
	ridge(127.,161.,.36,.97,.137,4,lip)
	var p := seat(Vector3(.883,.104,.049),.268,.214,1.26,7,lip)
	plume(p,.111,9,false)
	p = seat(Vector3(-.92,.184,-.084),.170,.342,-.69,6,bed)
	coil(p,.097,2.3)
	p = seat(Vector3(-.671,.108,-.285),.268,.113,-.36,6,lip)
	colony(p,.022,6,bud)

func geode() -> void:
	ridge(-182.,-127.,.20,.96,.196,3,bed)
	ridge(-120.,-57.,.25,.95,.158,3,lip)
	ridge(-58.,12.,.38,.88,.128,6,bed)
	ridge(21.,58.,.19,.83,.053,4,bed)
	var p := seat(Vector3(-.937,.080,.008),.26,.312,.36,6,bed)
	glass(p,.059,.136,8)
	var q := seat(Vector3(.895,.092,-.194),.277,.205,.58,5,bed)
	glass(q,.044,.119,6)
	for j in 3:
		var o := Vector3(-.52+.221*j,.003,-.467-.037*j)
		shard(o,Vector3(.058,.189-.012*j,.013),.044,4,pearl.lerp(bud,.38))
	p = seat(Vector3(.938,.095,.235),.219,.149,-.45,6,lip)
	coil(p,.107,.23)

func peat() -> void:
	ridge(-185.,-122.,.23,.93,.133,7,bed)
	ridge(-104.,-82.,.14,.82,.047,4,dark)
	ridge(-61.,-5.,.19,.96,.177,9,bed)
	ridge(19.,52.,.092,.94,.074,5,bed)
	ridge(122.,152.,.09,.93,.053,5,lip)
	var p := seat(Vector3(-.846,.113,.104),.266,.333,.19,11,bed)
	colony(p,.036,6,leaf)
	var q := seat(Vector3(.948,.092,.085),.249,.33,-.21,10,dark)
	lily(q,.098,4)
	rosette(q+X*.083,.073,.104,9)
	p = seat(Vector3(-.728,.141,-.30),.226,.134,-.52,7,bed)
	lily(p,.08,4)
	shard(p,Y*.075,.022,6,bud)

func shoal() -> void:
	ridge(-173.,-141.,.36,.92,.083,5,bed)
	ridge(-103.,-79.,.046,.83,.022,4,lip)
	ridge(-72.,-7.,.26,.99,.062,7,bed)
	ridge(8.,43.,.15,.88,.116,6,lip)
	ridge(131.,169.,.32,.96,.137,5,bed)
	var p := seat(Vector3(-.923,.053,-.117),.246,.32,.21,11,bed)
	plume(p,.158,11,true)
	plume(p+X*.084-Z*.088,.122,8,true)
	p = seat(Vector3(.809,.063,-.249),.284,.209,.52,9,lip)
	lily(p,.102,5)
	plume(p+X*.119,.146,9,true)
	p = seat(Vector3(.912,.184,.247),.159,.186,.1,8,lip)
	coil(p,.092,-1.87)

func sandstone() -> void:
	ridge(-187.,-84.,.4,.98,.183,9,bed)
	ridge(-197.,-82.,.18,.64,.129,10,lip)
	ridge(-132.,-53.,.015,.49,.121,8,pearl)
	ridge(-77.,-18.,.47,.99,.129,5,lip)
	ridge(-62.,12.,.071,.71,.09,7,bed)
	ridge(14.,32.,.32,.92,.076,4,lip)
	var p := seat(Vector3(-.964,.149,.119),.259,.267,.4,6,lip)
	coil(p,.165,-1.3)
	p = seat(Vector3(.892,.108,-.054),.21,.31,-.641,7,bed)
	valve(p,.151,2.17,pearl)
	colony(p-X*.079-Z*.064,.018,4,leaf)

func basalt() -> void:
	# Oblong hexagonal pillows, eroded low enough to retain small pools.
	for j in 10:
		var a := deg_to_rad(-164.+j*16.)
		var o := contour(a,.47)
		o.y = .09+.101*absf(sin(1.55*j))
		var p := seat(o,.171,.106,atan2(.57*cos(a),-sin(a)),6,bed if j%3 else lip)
		if j%3==1: shard(p,Vector3(.071,.036,.007),.029,5,bud)
		if j==4: coil(p,.062,1.38)
	ridge(-171.,-117.,.45,.967,.16,5,dark)
	ridge(-83.,-23.,.44,.94,.129,5,dark)
	ridge(124.,147.,.26,.92,.103,3,bed)
	var side := seat(Vector3(-.986,.107,.076),.239,.257,-.5,6,bed)
	colony(side,.048,5,leaf)
	side = seat(Vector3(.943,.064,.029),.226,.234,.12,7,dark)
	glass(side,.049,.154,7)
	side = seat(Vector3(.799,.076,.381),.212,.119,.28,6,lip)
	coil(side,.091,.18)

# Two tide thresholds and two islets. Each coast starts on the same
# axis, but the opening can fork, meander or run along the strand.
# [inner left x,z, inner right x,z, left bank x,z, right bank x,z,
#  turn of the stone on each bank, height of the two inner rocks].
const TONGUES := {
	"orchard":[-.626,.232,.64,.137,-.84,.456,.926,.612,-.80,-.23,.054,.043],
	"autumn":[-.732,.284,.59,.225,-1.016,.455,.717,.677,-.22,.81,.102,.029],
	"prism":[-.726,.058,.675,.298,-.886,.392,1.03,.514,.53,-.72,.035,.097],
	"fen":[-.611,.293,.687,.269,-.682,.663,.837,.451,-.36,.15,.074,.113],
	"reed":[-.639,.116,.727,.28,-.91,.34,.64,.718,-1.1,1.42,.031,.072],
	"steppe":[-.761,.093,.749,.053,-1.061,.427,.845,.337,.05,-.56,.023,.029],
	"ember":[-.682,.181,.674,.209,-.73,.534,.882,.741,.73,-.91,.095,.045],
}

func wrack() -> void:
	var shelf: Array = TONGUES[family]
	var left := seat(Vector3(shelf[0],shelf[10],shelf[1]),.193,.141,-.553,8,bed)
	var right := seat(Vector3(shelf[2],shelf[11],shelf[3]),.162,.14,.682,8,lip)
	if family in ["fen","orchard","reed"]:
		rosette(left,.087,.106,8)
		valve(right,.114,2.35,pearl)
	else:
		valve(left,.146,-.58,pearl)
		colony(right,.019,4,leaf)
	var pocket := seat(Vector3(shelf[4],.069,shelf[5]),.157,.281,shelf[8],7,bed)
	if family in ["orchard","ember","prism"]:
		colony(pocket,.027,4,bud)
	else:
		coil(pocket,.112,.73)
	var old := seat(Vector3(shelf[6],.062,shelf[7]),.246,.19,shelf[9],8,lip)
	valve(old-.045*X,.128,.627,bud)
	for at: Vector3 in [left,right,pocket,old]:
		for j in 4:
			var d := turn(j*1.2+between(-.41,.28))
			var c := pearl if j%2 else lip
			chip(at+d*between(.072,.104),between(.021,.037),c,j*1.7)
