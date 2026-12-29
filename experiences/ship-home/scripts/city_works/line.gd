# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## The factory's workpiece is the documented reserve, never the player's
## numbered ship. Only an actual job can advance the tool or feed the mill.
## No independent stock, money or timers persist in this presentation.
const HOME := preload("../nearshore/channel.gd").HOME
const BED := Vector3(-110,0,40)
const CEILING := 14.7
var output: Node3D
var feeder: Node3D
var travelling: Node3D
var head: Node3D
var spindle: Node3D
var shaft: Node3D
var arc: Node3D
var lamps: Array[Node3D] = []
var active := false
var casting := false
var _time := 0.
var _start := 0
var _duration := 1.
var _fraction := .0
var _shown := false
var _last := -1

func mount(parent: Node3D, mask: int) -> void:
	hulls.clear()
	lamps.clear()
	begin("forming_jig",BED,mask,ACROSS)
	_support()
	_table()
	var stage := end(parent)
	begin("reserve_shell",Vector3(0,5.87,0),0)
	_shell()
	output = end(stage,false)
	output.visible = false
	begin("feedstock",Vector3(0,1.82,-23.),0)
	_feed()
	feeder = end(stage,false)
	feeder.visible = false
	begin("cross_travel",Y*CEILING,0)
	_bridge()
	travelling = end(stage,false)
	begin("crab",Vector3.ZERO,0)
	_tool()
	head = end(travelling,false)
	begin("piston",Vector3.ZERO,0)
	k.drum(Vector3.ZERO,.47,1.,NICKEL,K.METAL,.47,12)
	shaft = end(head,false)
	begin("collet",Vector3.ZERO,0)
	_spindle()
	spindle = end(head,false)
	begin("torch",Vector3(0,-5.13,0),0)
	k.drum(Vector3.ZERO,.262,.576,COOL,K.LIT,.092)
	k.drum(-Y*.31,.105,.524,AMBER,K.LIT,.039)
	arc = end(spindle,false)
	arc.visible = false
	for i in 6:
		begin("bill_"+str(i),Vector3(-10.1,3.25+i*.33,9.72),0)
		k.box(Vector3.ZERO,Vector3(.624,.198,.128),MINT if i<4 else GLOW,K.LIT)
		var lamp := end(stage,false)
		lamp.visible = false
		lamps.append(lamp)
	_time = 0.
	_last = -1
	_fraction = 0.
	_shown = false
	active = false
	casting = false
	_pose(true)

func _support() -> void:
	for s: float in K.SIDES:
		var rail := Vector3(s*5.18,.55,-10.)
		k.box(rail,Vector3(.7,1.1,39.),SHADOW,K.METAL)
		k.box(rail+Y*.65,Vector3(.82,.28,39.),NICKEL,K.METAL)
		k.solid(rail,Vector3(.82,1.55,39.))
		for i in 7:
			k.box(Vector3(s*5.18,.46,8.-i*6.),Vector3(1.18,.91,.67),TEAL,K.ENAMEL)
		for x in [2.25,9.5]:
			ink(Vector3(s*x,.021,-9.),.14,38.,SAFETY)
		var bar := Vector3(s*12.24,CEILING-.91,-10.)
		k.box(bar,Vector3(.9,.98,44.),STEEL,K.METAL)
		k.box(bar+Y*.57,Vector3(.86,.25,44.),BRONZE,K.METAL)
		k.seal()
	k.box(Vector3(0,.816,-23.),Vector3(11.43,1.63,13.),JADE,K.ENAMEL)
	k.solid(Vector3(0,.89,-23.),Vector3(11.68,1.78,13.))
	for i in 10:
		k.rod(Vector3(-5.8,1.612,-28.58+i*1.24),Vector3(5.8,1.612,-28.58+i*1.24),.244,NICKEL,K.METAL,-1.,6)
	k.seal()
	# Material readout on the public side of the enclosed production line.
	pier(Vector3(-10.1,0,9.2),1.22,5.76,.49)
	k.box(Vector3(-10.1,4.07,9.58),Vector3(.86,2.31,.149),GASKET,K.METAL)
	for i in 6:
		k.box(Vector3(-10.1,3.25+i*.33,9.677),Vector3(.68,.25,.055),TEAL,K.ENAMEL)
	k.seal()

func _table() -> void:
	var center := Y*2.64
	k.drum(Y*1.64,6.16,2.31,TEAL,K.ENAMEL,6.89,20)
	k.drum(center,7.26,.504,SHADOW,K.METAL,7.27,24)
	k.solid(Y*1.55,Vector3(11.5,3.1,11.5))
	turn(center,DECK,[[7.31,.1,STEEL,K.METAL],[7.31,.335,PAINT,K.ENAMEL],
		[7.2,.53,BRONZE,K.METAL],[6.81,.53,TEAL,K.ENAMEL],[6.76,.1,SHADOW,K.METAL]],6,RIM)
	_die(center)
	# A reusable ring jig fits the 6.285 m equatorial radius in the hull
	# design. Dies and locator pins remain present between shifts.
	for i in 16:
		var a := Basis(Y,i*TAU/16.)
		var seed := center+a*Z*6.58
		var tip := center+a*Z*6.13+Y*2.43
		k.box(seed+Y*.457,Vector3(1.04,.65,1.514),IVORY,K.ENAMEL,a)
		k.beam(seed+Y*.73,tip,.482,.371,TEAL,K.ENAMEL,a.x)
		k.box(tip,Vector3(1.032,.39,.762),BRONZE,K.METAL,a)
		k.box(tip+Y*.201,Vector3(.751,.132,.622),SHADOW,K.METAL,a)
		k.use(K.CARVING)
		k.rod(seed+a*Z*.321+Y*.58,tip+a*Z*.216,.129,NICKEL,K.METAL,.079,6)
		k.box(seed+a*Z*.772+Y*.48,Vector3(.42,.146,.042),GLOW,K.LIT,a)
		k.use(K.FRAME)
	k.seal()

# Split backing plates, concentric induction tracks and six radial slides.
# Bottom of a completed hull clears this nest; no phantom extra keel.
func _die(center: Vector3) -> void:
	var bed := center+Y*.277
	k.drum(bed,6.42,.103,STEEL,K.METAL,6.37,32)
	k.drum(bed+Y*.072,2.47,.17,TEAL,K.ENAMEL,2.32,24)
	k.hoop(bed+Y*.164,Y,2.29,.274,.09,BRONZE,K.METAL,24)
	k.hoop(bed+Y*.105,Y,5.35,.753,.088,SHADOW,K.METAL,32)
	k.hoop(bed+Y*.145,Y,4.77,.134,.134,NICKEL,K.METAL,32)
	k.hoop(bed+Y*.169,Y,3.36,.152,.183,BRONZE,K.METAL,24)
	k.drum(bed+Y*.146,1.17,.215,SHADOW,K.METAL,.956,16)
	k.drum(bed+Y*.186,.526,.129,NICKEL,K.METAL,.501,12)
	for i in 8:
		var arm := Basis(Y,(i+.5)*TAU/8.)
		var out := arm.z
		var s := bed+out*3.96
		k.box(s+Y*.171,Vector3(.43,.157,3.34),JADE,K.ENAMEL,arm)
		k.box(s+Y*.237+out*1.18,Vector3(.627,.248,.756),PAINT,K.ENAMEL,arm)
		k.use(K.CARVING)
		k.box(s+Y*.255-out*.39,Vector3(.134,.037,2.336),NICKEL,K.METAL,arm)
		k.box(s+Y*.378+out*1.214,Vector3(.453,.044,.108),SOFT,K.LIT,arm)
		var stud := bed+out*1.68+Y*.188
		k.drum(stud,.157,.114,STEEL,K.METAL,.173,6)
		k.drum(stud+Y*.06,.105,.113,BRONZE,K.METAL,.108,6)
		k.use(K.FRAME)
	k.seal()

func _spindle() -> void:
	k.drum(-Y*3.64,.632,.426,PAINT,K.ENAMEL,.619,12)
	k.drum(-Y*3.723,.651,.109,SHADOW,K.METAL,.655,12)
	k.drum(-Y*3.991,.465,.415,STEEL,K.METAL,.562,10)
	k.drum(-Y*4.322,.276,.815,BRONZE,K.METAL,.714)
	k.drum(-Y*4.819,.205,.28,STEEL,K.METAL,.258)
	for s: float in K.SIDES:
		k.box(Vector3(s*.536,-4.27,0),Vector3(.345,.605,.712),PAINT,K.ENAMEL)
		k.box(Vector3(s*.536,-4.588,0),Vector3(.276,.056,.458),COOL,K.LIT)

func _shell() -> void:
	# Replacement pressure hull from Yard.reserve, shown without a captain,
	# registration or lights. Crown and keel are lofts of shell.py in metres.
	var skin := []
	for r: float in [.18,1.85,2.4,3.45,4.98,5.8,6.285]:
		var base: float = -2.675+1.96*pow(smoothstep(2.34,6.61,r),.89)
		skin.append([r,r*1.025,-1.,base,JADE if r<3. else TEAL,K.ENAMEL])
	for row: Array in [[6.31,-.53,BRONZE],[6.31,-.382,SHADOW],[6.22,-.299,IVORY]]:
		skin.append([row[0],row[0]*1.025,-1.,row[1],row[2],K.ENAMEL])
	for r: float in [5.88,4.17,2.59,.22]:
		skin.append([r,r*1.025,-1.,.47-.013*r*r-.000146*pow(r,4),IVORY,K.ENAMEL])
	form(Vector3.ZERO,DECK,skin,9)
	var p := Vector3(0,.17,1.5)
	form(p,DECK,[[3.18,2.58,-1.,0.,TEAL,K.ENAMEL],[3.11,2.45,-1.,.38,LENS,K.GLASS],
		[2.73,2.18,-1.,1.41,JADE,K.METAL],[2.66,2.127,-1.,1.55,IVORY,K.ENAMEL],
		[1.82,1.38,-1.,1.89,PEARL,K.ENAMEL],[.27,.18,-1.,2.,PEARL,K.ENAMEL]],7)
	for side: float in K.SIDES:
		var loc := Vector3(side*5.24,-.26,-.47)
		var cyl := Basis(Vector3.UP,side*.057)
		form(loc,cyl,[[.73,.71,-1.,-4.65,JADE,K.ENAMEL],[.93,.928,-1.,-4.19,BRONZE,K.METAL],
			[.95,.966,-1.,-3.87,IVORY,K.ENAMEL],[.95,.97,-1.,-.76,TEAL,K.ENAMEL],
			[.82,.879,-1.,1.91,IVORY,K.ENAMEL],[.61,.68,-1.,2.42,JADE,K.METAL],
			[.46,.47,-1.,2.564,GASKET,K.METAL]],4)
		k.beam(p+X*side*1.63+Z*2.069,p+X*side*1.47+Z*1.806+Y*1.5,.094,.13,TEAL,K.METAL)
		k.beam(p+X*side*2.83+Z*.924,p+X*side*2.41+Z*.795+Y*1.51,.137,.125,TEAL,K.METAL)

func _feed() -> void:
	for j in 3:
		for i in 2:
			var at := Vector3((i-.5)*4.45,.51,(j-1)*3.03)
			k.pad(at,Vector3(4.28,1.,2.85),.274,SAND,K.ENAMEL)
			k.pad(at+Y*.38,Vector3(4.31,.139,2.88),.264,TEAL,K.ENAMEL)
			for s: float in K.SIDES:
				k.box(at+X*s*1.39,Vector3(.234,1.09,2.93),SHADOW,K.METAL)

func _bridge() -> void:
	for s: float in K.SIDES:
		k.box(Vector3(s*12.24,.072,0),Vector3(1.64,.669,4.89),PAINT,K.ENAMEL)
		k.box(Vector3(0,.514,s*1.244),Vector3(26.,1.382,.74),PAINT,K.ENAMEL)
		k.box(Vector3(0,.416,s*1.614),Vector3(24.93,.883,.163),FEED,K.ENAMEL)
		k.box(Vector3(0,-.226,s*1.246),Vector3(23.6,.121,.875),NICKEL,K.METAL)
		for i in 12:
			var a := Vector3((i-6)*2.,-.043,s*1.733)
			var b := a+Vector3(2.,1.04,0)
			k.beam(a,b,.165,.121,SAFETY,K.ENAMEL)
	for i in 7:
		k.box(Vector3((i-3)*3.63,.578,0),Vector3(.315,.527,2.49),STEEL,K.METAL)

func _tool() -> void:
	plate(Vector3(0,-.693,0),Vector3(3.67,.849,3.87),.292,JADE,K.ENAMEL,DECK)
	k.box(Vector3(0,-1.145,0),Vector3(2.6,.49,2.65),SAFETY,K.ENAMEL)
	k.drum(-Y*1.538,1.18,.513,STEEL,K.METAL,.986,12)
	k.drum(-Y*2.68,.659,2.93,NICKEL,K.METAL,.858,12)
	k.drum(-Y*3.649,.91,.75,TEAL,K.ENAMEL,.996,12)
	k.drum(-Y*3.921,.784,.329,BRONZE,K.METAL,.939,12)
	k.drum(-Y*3.999,.815,.107,SOFT,K.LIT,.843,12)
	for s: float in K.SIDES:
		pipe(PackedVector3Array([Vector3(s*1.384,-.823,0),Vector3(s*1.651,-1.85,0),
			Vector3(s*1.719,-2.78,0),Vector3(s*1.423,-3.31,0),Vector3(s*.74,-3.61,0)]),.131,PAINT)
		k.box(Vector3(s*.83,-1.17,1.448),Vector3(.572,.24,.194),AMBER,K.LIT)

func sync(record: Dictionary, tick: int) -> void:
	var batch: Dictionary = record.get("production",{})
	var act: Dictionary = record.get("reserve_act",{})
	output.visible = act.get("kind") == "replacement" and act.get("origin") == HOME and act.get("owner") == "yard"
	_start = int(batch.get("start",0))
	_duration = maxi(1,int(batch.get("due",0))-_start)
	active = batch.get("dest") == HOME and tick >= _start and tick < int(batch.get("due",0))
	casting = active and batch.get("cast",false) == true
	_fraction = clampf((tick-_start)/_duration,.0,1.) if active else 0.
	feeder.visible = active
	var n := clampi(ceili(_fraction*6.),1,6) if active else (6 if output.visible else 0)
	for i in lamps.size():
		lamps[i].visible = i < n
	if _last < 0 or tick < _last or tick > _last+2:
		_time = float(posmod(tick,72))
	_last = tick

func _pose(quiet: bool) -> void:
	var t := _time if not quiet else 0.
	# Travel on the feed side when a reserve hull already occupies the
	# table. Move over the ring only during a live order. The telescoping
	# post stays seated in the bridge for the full stroke.
	var orbit := t*TAU/16.
	var reach := 0.
	if active and not output.visible:
		var radius := 4.02+.328*sin(orbit*4.)
		travelling.position.z = radius*cos(orbit)
		head.position.x = radius*sin(orbit)
		if not quiet:
			reach = 5.32*smoothstep(.075,.235,_fraction)*(1.-smoothstep(.835,.976,_fraction))
	else:
		travelling.position.z = -18. + 6.1*cos(t*TAU/24.) if active else -17.
		head.position.x = 3.71*sin(t*TAU/12.) if active else -8.45
	head.position.y = -.62 if active else .0
	spindle.position.y = -reach
	shaft.position.y = -3.61-reach*.5
	shaft.scale.y = reach+.44
	arc.visible = not quiet and active and casting and not output.visible and reach>5.27

func step(dt: float, p: Vector3, reduced: bool) -> void:
	if not p.is_finite() or p.distance_squared_to(BED)>164.*164.:
		_shown = false
		return
	if _shown and not active and is_zero_approx(head.position.y):
		return
	_time = fmod(_time+dt,72.)
	_pose(reduced)
	_shown = true
