# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## Only a live production run drives the press. The separately documented
## yard spare is never the player's numbered vessel.
## No independent stock, money or timers persist in this presentation.
const HOME := preload("../nearshore/channel.gd").HOME
const Stock = preload("wayfarer_stock.gd")
const Tools = preload("line_tools.gd")
const Work = preload("pressings.gd")
const BED := Vector3(-110,0,40)
const CEILING := 14.7
const LOAD_Z := -23.
const STOP_Z := -12.55
const TIP := CEILING-.62-4.959
var surround: Node3D
var insert: Node3D
var yoke: Node3D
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
var _subsecond := 0.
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
	# _table has sealed the original collision and flight volumes. Further
	# pieces share its drawing sheets, but must not change those volumes.
	hulls.append_array(k.hulls)
	var tools := Tools.new()
	tools.fixed(k)
	for i in 5:
		k.box(Vector3(-10.1,3.415+.33*i,9.764),Vector3(.677,.125,.113),GASKET,K.METAL)
	var stage := end(parent,false)
	begin("reserve_shell",Vector3(0,5.87,0),0)
	Stock.new().draw(k)
	output = end(stage,false)
	output.visible = false
	var work := Work.new()
	begin("forming_strakes",Vector3.ZERO,0)
	work.surround(k)
	surround = end(stage,false)
	surround.hide()
	begin("keel_insert",Vector3(0,Work.SEAT,LOAD_Z),0)
	work.insert(k)
	insert = end(stage,false)
	insert.hide()
	begin("bearing_seats",Vector3.ZERO,0)
	work.yoke(k)
	yoke = end(stage,false)
	yoke.hide()
	begin("feedstock",Vector3(0,1.82,LOAD_Z),0)
	tools.trolley(k)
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
	for s: float in K.SIDES:
		k.drum(X*s*.584,.083,1.,BRONZE,K.METAL,.083,6)
	shaft = end(head,false)
	begin("collet",Vector3.ZERO,0)
	_spindle()
	spindle = end(head,false)
	begin("torch",Vector3(0,-5.068,0),0)
	k.drum(Vector3.ZERO,.102,.28,COOL,K.LIT,.163)
	k.drum(-Y*.154,.064,.19,AMBER,K.LIT,.103)
	arc = end(spindle,false)
	arc.visible = false
	# Two banks behind five opaque dividers retain six readings.
	for i in 2:
		begin("bill_"+str(i),Vector3(-10.1,3.151+i*1.32,9.72),0)
		k.box(Y*.5,Vector3(.624,1.,.087),MINT if i==0 else GLOW,K.LIT)
		var lamp := end(stage,false)
		lamp.visible = false
		lamps.append(lamp)
	_time = 0.
	_subsecond = 0.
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

# Split backing plates, concentric induction tracks and eight radial slides.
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
		# A captive slide above each beam carries the reduction drum.
		k.box(Vector3(0,.571,s*.601),Vector3(2.854,.697,.63),TEAL,K.ENAMEL)
		k.box(Vector3(0,1.718,s*1.233),Vector3(3.29,.274,.938),SAFETY,K.ENAMEL)
		var side := X*s*1.314
		k.beam(side+Y*.7,side+Y*2.116,.515,.684,TEAL,K.ENAMEL)
		k.rod(side+Y*2.073-X*s*.192,side+Y*2.073+X*s*.315,.697,PAINT,K.ENAMEL,.681,12)
		k.rod(side+Y*2.073+X*s*.292,side+Y*2.073+X*s*.407,.416,NICKEL,K.METAL,.381,10)
		for z: float in K.SIDES:
			k.beam(side+Vector3(0,1.876,z*1.277),side+Y*2.083,.348,.417,PAINT,K.ENAMEL,X)
		k.box(Vector3(s*.83,-1.17,1.448),Vector3(.572,.24,.194),AMBER,K.LIT)

	k.rod(Vector3(-1.237,2.073,0),Vector3(1.237,2.073,0),.475,STEEL,K.METAL,.475,12)
	for j in 4:
		var run := Y*2.073+X*(j-1.5)*.472
		k.rod(run-X*.157,run+X*.157,.519,BRONZE,K.METAL,.519,10)

func sync(record: Dictionary, tick: int) -> void:
	var was_stocked := output.visible
	var was_active := active
	var prior_start := _start
	var batch: Dictionary = record.get("production",{})
	var act: Dictionary = record.get("reserve_act",{})
	output.visible = act.get("kind") == "replacement" and act.get("origin") == HOME and act.get("owner") == "yard"
	_start = int(batch.get("start",0))
	_duration = maxi(1,int(batch.get("due",0))-_start)
	active = batch.get("dest") == HOME and tick >= _start and tick < int(batch.get("due",0))
	casting = active and batch.get("cast",false) == true
	_fraction = clampf((tick-_start)/_duration,.0,1.) if active else 0.
	feeder.visible = active
	insert.visible = active
	surround.visible = active and not output.visible
	# As in Yard.production, an empty trace can still be a local parts
	# run. Never infer a replacement, delivery or cast from it.
	var material: Dictionary = record.get("material",{})
	yoke.visible = surround.visible and not casting and _fraction>=.63 and material.get("kind")=="founding" \
			and not batch.get("inputs",[]).is_empty()
	var n := clampi(ceili(_fraction*6.),1,6) if active else (6 if output.visible else 0)
	for i in lamps.size():
		var count := clampi(n-4*i,0,4 if i==0 else 2)
		lamps[i].visible = count>0
		lamps[i].scale.y = .198+.33*maxi(0,count-1)
	if _last < 0 or tick < _last or tick > _last+2:
		_time = float(posmod(tick,72))
	if _last!=tick or not was_active:
		_subsecond = 0.
	_last = tick
	# Clear a previous stroke immediately, even when outside the step radius.
	if not active or not was_active or not _shown or prior_start!=_start or was_stocked!=output.visible:
		_pose(true)
	elif not casting or output.visible:
		arc.hide()

func _pose(quiet: bool) -> void:
	head.position.y = -.62 if active else 0.
	var firing := false
	var reach := 0.
	if active:
		# Only interpolate inside the current second of the order. Time
		# spent viewing the model cannot start or complete a new batch.
		var f := _fraction+_subsecond/_duration
		if quiet:
			f = .75 if _fraction>=.43 and not output.visible else 0.
		var feed := smoothstep(0.,.165,f)-smoothstep(.56,.945,f)
		feeder.position.z = lerpf(LOAD_Z,STOP_Z,feed)
		var across := smoothstep(.247,.36,f) if not output.visible else 0.
		var lift := smoothstep(.17,.247,f)-smoothstep(.36,.43,f) if not output.visible else 0.
		insert.position = Vector3(0,Work.SEAT+3.25*lift,lerpf(feeder.position.z,0.,across))
		# Cut around the central thrust ring. An occupied jig moves the
		# whole stroke to the incoming carriage instead of the stock ship.
		var sweep := smoothstep(.43,.486,f) if not output.visible else smoothstep(.055,.17,f)
		var angle := 0. if quiet else _time*TAU/12.
		travelling.position.z = insert.position.z+Work.TRACK*cos(angle)*sweep
		head.position.x = Work.TRACK*sin(angle)*sweep
		var locked := smoothstep(.466,.50,f) if not output.visible else smoothstep(.181,.244,f)
		var grip := insert.position.y+Work.PICKUP
		var above := Work.SEAT+1.161
		var height := lerpf(grip,above,smoothstep(.43,.454,f)) if not output.visible else above
		var welding := casting and not output.visible
		height = lerpf(height,Work.SEAT+Work.TRACK_TOP+(.33 if welding else .012),locked)
		if not quiet:
			reach = (TIP-height)*smoothstep(.041,.156,f)*(1.-smoothstep(.9,.982,f))
			firing = welding and locked>.998 and f<.9
	else:
		travelling.position.z = -17.
		head.position.x = -8.45
		feeder.position.z = LOAD_Z
		insert.position = Vector3(0,Work.SEAT,LOAD_Z)
	arc.visible = firing
	spindle.position.y = -reach
	shaft.position.y = -3.61-reach*.5
	shaft.scale.y = reach+.44

func step(dt: float, p: Vector3, reduced: bool) -> void:
	if not p.is_finite() or p.distance_squared_to(BED)>164.*164.:
		_shown = false
		return
	if _shown and not active and is_zero_approx(head.position.y):
		return
	_time = fmod(_time+dt,72.)
	_subsecond = minf(.999,_subsecond+dt)
	_pose(reduced)
	_shown = true
