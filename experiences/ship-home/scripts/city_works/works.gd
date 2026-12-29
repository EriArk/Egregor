# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## Two production halls sharing a public apron with an overhead travelling
## gantry, test pit and drone handoff. Coordinates are in the island frame.
const Hall = preload("hall.gd")
const Mill = preload("fabrication.gd")
const Line = preload("line.gd")
const District = preload("../nearshore/district.gd")
const ENTRY := Vector3(-62,0,40)
const REPORT := Vector3(-79.4,0,39.84)
const JOINT := Vector3(-108.75,Hall.LEVEL,51.85)
const REPORT_FACE := Vector3(-80.08,1.12,39.13)
const JOINT_FACE := Vector3(-108.75,Hall.LEVEL+1.,50.53)
var hall := Hall.new()
var mill := Mill.new()
var line := Line.new()
var _root: Node3D

func mount(parent: Node3D, layer: int) -> Dictionary:
	hulls.clear()
	_root = Node3D.new()
	_root.name = "WesternShipbuilding"
	parent.add_child(_root)
	_apron(layer)
	_inspection(layer)
	hall.mount(_root,layer)
	hulls.append_array(hall.hulls)
	mill.mount(_root,layer)
	hulls.append_array(mill.hulls)
	line.mount(_root,layer)
	hulls.append_array(line.hulls)
	return {"root":_root,"hulls":hulls,"report":REPORT,"joint":JOINT}

func sync(order: Dictionary, now: int) -> void:
	if is_instance_valid(_root):
		line.sync(order,now)

func step(dt: float, p: Vector3, reduced: bool) -> void:
	if is_instance_valid(_root):
		line.step(dt,p,reduced)

func unmount() -> void:
	_root = null
	hulls.clear()
	line = Line.new()

func _apron(layer: int) -> void:
	var plot: Rect2 = District.LOTS.forge[0]
	begin("runout",Vector3.ZERO,layer)
	var center := plot.get_center()
	lot(Vector3(center.x,0,center.y),plot.size)
	# Foot traffic crosses the test line behind the hard stop.
	k.place(Vector3(-71.9,0,40),PI*.5)
	footway(Y*.019,4.4,19.8)
	k.place(Vector3(-72.42,0,26.81))
	footway(Y*.016,4.26,21.94)
	k.place(Vector3(-72.42,0,48.45))
	footway(Y*.017,4.26,12.25)
	k.place(Vector3(-77.28,0,30.11))
	footway(Y*.019,3.34,15.33)
	k.place(Vector3(-77.28,0,52.46))
	footway(Y*.019,3.34,20.49)
	k.place(Vector3(-80.635,0,16.53),PI*.5)
	for i in range(-4,5):
		ink(Vector3(.73*i,.025,.52),.326,3.28,FLAG)
	k.place()
	for z: float in [12.94,20.12,59.63,73.56]:
		ink(Vector3(-78.865,.01,z),17.36,.142,SAFETY)
	# Stopping line for autonomous trolleys, short chevrons on the bend.
	for z: float in [23.25,55.81]:
		for i in 5:
			k.place(Vector3(-85.54+i*2.02,.011,z),.51)
			ink(Vector3.ZERO,.64,2.56,SAND)
	k.place()
	for side: float in K.SIDES:
		k.box(Vector3(center.x,-.32,center.y+side*(plot.size.y*.5-.135)),
			Vector3(plot.size.x,.46,.28),TEAL,K.ENAMEL)
	end(_root,false)

func _inspection(layer: int) -> void:
	begin("forecourt",Vector3(-80.07,0,39.138),layer)
	# The live order is visible at the desk even before the inspection walk.
	k.pad(Vector3(.0,.121,0),Vector3(.981,.242,2.99),.176,TEAL,K.ENAMEL)
	k.box(Vector3(.0,.511,0),Vector3(.515,.613,2.683),JADE,K.ENAMEL)
	k.solid(Vector3(.0,.605,0),Vector3(.791,1.21,2.89))
	var tilt := Basis(Z,.404)*ACROSS
	plate(Vector3(.025,1.065,0),Vector3(2.892,.87,.385),.162,IVORY,K.ENAMEL,tilt)
	k.box(Vector3(.025,1.065,0)+tilt.z*.218,Vector3(2.632,.668,.071),GASKET,K.GLASS,tilt)
	for i in 7:
		k.box(Vector3(.025,1.065,0)+tilt*Vector3((i-3)*.322,0,.273),
			Vector3(.219,.113+.05*i,.05),MINT if i<4 else BRONZE,K.LIT,tilt)
	k.seal()
	for side: float in K.SIDES:
		# Forged arms carrying the illuminated eave over the information desk.
		var pivot := Vector3(-.174,0,side*4.39)
		pier(pivot,.426,4.237,.448)
		k.beam(pivot+Y*3.04,pivot+Y*4.286+X*3.24,.289,.282,TEAL,K.ENAMEL)
	var canopy := Vector3(1.48,4.414,0)
	plate(canopy,Vector3(5.782,11.274,.648),1.24,IVORY,K.ENAMEL,DECK)
	k.solid(canopy,Vector3(5.71,.63,11.21))
	k.box(canopy-Y*.36,Vector3(2.76,.09,6.628),JADE,K.ENAMEL)
	k.box(canopy-Y*.438,Vector3(1.12,.069,5.39),GLOW,K.LIT)
	k.seal()
	end(_root)
	# An exposed early fastener sits directly on the observation rail
	# between the tool and the operator's sight line. No dummy quest marker.
	begin("section_model",JOINT_FACE,layer)
	k.box(-Y*.18,Vector3(2.436,.197,.607),JADE,K.ENAMEL)
	k.box(-Y*.044,Vector3(2.108,.143,.554),SAND,K.ENAMEL)
	k.solid(-Y*.134,Vector3(2.406,.362,.564))
	for i in range(-2,3):
		var p := X*i*.405
		k.drum(p+Y*.05,.134,.158,BRONZE,K.METAL,.137,8)
		k.drum(p+Y*.145,.113,.112,STEEL,K.METAL,.102,6)
	k.box(Y*.04+Z*.268,Vector3(1.97,.062,.052),MINT,K.LIT)
	end(_root)
