# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## Flexible overhead link across the change in grade between the power
## gardens and the casting shed. Keep the roadside undercroft accessible.
const END := Vector3(-129,9.63,9.67)
const TINT := [BRONZE,SAFETY,TURQUOISE]
var standby: Node3D
var production: Node3D

func mount(parent: Node3D, layer: int, socket: Vector3, offsets: Array) -> Dictionary:
	hulls.clear()
	begin("mains",Vector3.ZERO,layer)
	for i in offsets.size():
		var dir := X*float(offsets[i])
		var points := PackedVector3Array([socket,socket+Z*.356,
			socket+Z*.728+Y*.06,socket+Z*1.11+Y*.261,
			socket+Z*3.453+Y*2.393,socket+Z*3.807+Y*2.58,
			socket+Z*4.249+Y*2.73,END-Z*.684,END])
		for j in points.size():
			points[j] += dir
		pipe(points,.191,TINT[i],K.ENAMEL,8)
		for p in [socket+dir,END+dir-Z*.75]:
			k.rod(p,p+Z*.249,.221,STEEL,K.METAL,.23,10)
		for z: float in [3.41,6.02]:
			var p := Vector3(END.x,END.y,z)+dir
			k.rod(p,p+Z*.122,.233,NICKEL,K.METAL,.235)
	k.seal()
	for sign_x: float in K.SIDES:
		var p := Vector3(END.x+sign_x*1.396,END.y,8.72)
		k.box(p,Vector3(.517,2.189,1.45),IVORY,K.ENAMEL)
		k.beam(p-Y*.947+Z*.59,p-Z*3.16-Y*.486,.341,.19,TEAL,K.ENAMEL,X)
		var seat := Vector3(p.x,END.y-.87,2.417)
		k.box(seat-Y*3.2,Vector3(.455,6.4,.71),STEEL,K.METAL)
		k.solid(seat-Y*3.2,Vector3(.492,6.4,.74))
		k.box(seat+Z*2.865,Vector3(.437,.386,6.341),TEAL,K.ENAMEL)
		k.seal()
	for j in 4:
		k.box(Vector3(END.x,END.y-.45,2.417+j*1.925),Vector3(3.08,.428,.418),TEAL,K.ENAMEL)
	k.box(END-Z*.264,Vector3(3.36,1.33,.79),GASKET,K.METAL)
	k.solid(END-Z*3.211,Vector3(3.35,1.333,6.42))
	k.seal()
	var structure := end(parent)
	for i in 2:
		begin("charge" if i==0 else "discharge",END,0)
		for sign_x: float in K.SIDES:
			k.box(Vector3(sign_x*1.638,-.18,-4.18),Vector3(.069,.109,5.42),
				MINT if i==0 else AMBER,K.LIT)
		var light := end(structure,false)
		if i==0: production = light
		else: standby = light
		light.visible = false
	return {"root":structure,"hulls":hulls}

func update(dispatch: Dictionary) -> void:
	if is_instance_valid(standby):
		standby.visible = dispatch.reserve
		production.visible = not dispatch.reserve
