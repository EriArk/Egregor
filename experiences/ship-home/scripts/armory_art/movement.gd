# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Absolute pose sampling. No animation player, physics, input, random numbers
## or per-frame mesh regeneration. The caller owns the release and ammunition.
static func apply(root: Node3D, t: float, action: String, level: float, heat: float) -> void:
	var rig: Dictionary = root.get_meta("armory")
	if rig["case"] or rig.sku=="hands":
		return
	if rig.closed:
		action = "idle"
	if action=="idle":
		t = 0.
	if rig.get("pose_action","")==action and rig.get("pose_time",-1.)==t \
			and rig.get("pose_level",-1.)==level and rig.get("pose_heat",-1.)==heat:
		return
	rig["pose_action"] = action
	rig["pose_time"] = t
	rig["pose_level"] = level
	rig["pose_heat"] = heat
	var draw := 0.
	var fired := false
	var shot := 0.
	var reload_t := 0.
	var sweep := 0.
	match action:
		"draw":
			draw = t
			sweep = t*.5
		"fire":
			fired = true
			shot = t
			sweep = .5+.5*t
		"reload":
			reload_t = t
		"use":
			sweep = t
			fired = t>=.38
			if fired:
				shot = (t-.38)/.62
			else:
				draw = smoothstep(0.,.38,t)
	var kick := _pulse(shot,.16,.84) if fired else 0.
	var swap := _pulse(reload_t,.47,.99)
	if rig.rest.has("Pennant"):
		var cloth := root.get_node("Pennant") as Node3D
		var side := -1. if rig.left else 1.
		cloth.rotation = Vector3(.17+.62*sin(sweep*TAU),0.,side*(.11+.28*sin(sweep*TAU*2.)))
	if rig.rest.has("Hook"):
		_line(root,rig,sweep)
	elif rig.rest.has("Arrow"):
		_bow(root,rig,draw,shot,fired,reload_t,level)
	else:
		_mechanics(root,rig,draw,kick,shot,swap,reload_t,fired,level,heat)


static func _pulse(t: float, peak: float, end: float) -> float:
	return smoothstep(0.,peak,t)*(1.-smoothstep(peak,end,t))


static func _bar(root: Node3D, label: String, value: float) -> void:
	var bar := root.get_node(label) as Node3D
	bar.visible = value>.001
	bar.scale = Vector3(maxf(.001,value),1.,1.)


static func _mechanics(root: Node3D, data: Dictionary, draw: float, kick: float, shot: float,
		swap: float, reload_t: float, fired: bool, level: float, heat: float) -> void:
	var rest: Dictionary = data.rest
	if rest.has("Reserve"):
		_bar(root,"Reserve",level)
		_bar(root,"Thermal",heat)
	if rest.has("Slide"):
		var slide := root.get_node("Slide") as Node3D
		var locked := .028 if level<=0. and reload_t<.82 else 0.
		slide.position = rest.Slide + Vector3.BACK*maxf(locked,.034*kick)
	if rest.has("Cylinder"):
		var barrel := root.get_node("Cylinder") as Node3D
		var hammer := root.get_node("Hammer") as Node3D
		barrel.position = rest.Cylinder + Vector3(-.103,-.021,.016)*swap
		barrel.rotation = Vector3(0.,-.26*swap,-PI/3.*smoothstep(0.,.63,shot)-TAU*reload_t)
		hammer.rotation = Vector3(.56*(draw if not fired else 1.-smoothstep(0.,.119,shot)),0.,0.)
	if rest.has("Bolt"):
		var bolt := root.get_node("Bolt") as Node3D
		var cycle := _pulse(shot,.4,.95) if data.sku=="sniper" else kick
		var lift := maxf(cycle,_pulse(reload_t,.82,1.))
		bolt.position = rest.Bolt + Vector3.BACK*.057*lift
		bolt.rotation = Vector3(0.,0.,.72*lift if data.sku=="sniper" else 0.)
	if rest.has("Pump"):
		var pump := root.get_node("Pump") as Node3D
		var shell := root.get_node("Shell") as Node3D
		var run := maxf(_pulse(shot,.54,.98),_pulse(reload_t,.79,.99))
		var offset := Vector3.BACK*.074*run
		pump.position = rest.Pump + offset
		root.get_node("Support").position = rest.Pump + offset + Vector3.DOWN*.002
		shell.visible = reload_t>.08 and reload_t<.83
		shell.position = rest.Shell + Vector3(.027,-.096,.044)*(1.-smoothstep(.1,.78,reload_t))
		shell.rotation = Vector3(.67*swap,0.,0.)
	if rest.has("Rotor"):
		var rotor := root.get_node("Rotor") as Node3D
		rotor.rotation = Vector3(0.,0.,-TAU*(draw+shot))
		root.get_node("Tip").position = data.tip-data.bore+rotor.basis*data.bore
	if rest.has("Magazine"):
		var mag := root.get_node("Magazine") as Node3D
		var direction := Vector3(.041,-.179,.034)
		if data.sku=="lmg":
			direction = Vector3(-.178,-.081,0.)
		mag.position = rest.Magazine + direction*swap
		mag.rotation = Vector3(.24*swap,0.,-.2*swap)
	if rest.has("Cell"):
		var cell := root.get_node("Cell") as Node3D
		cell.position = rest.Cell+Vector3(.025,-data.cell_run,.029)*swap
		cell.rotation = Vector3(0.,.52*swap,0.)
	if rest.has("Shutter"):
		var shutter := root.get_node("Shutter") as Node3D
		shutter.position = rest.Shutter+Vector3.BACK*(.012*draw+.026*kick)
	if rest.has("Spindle"):
		root.get_node("Spindle").rotation = Vector3(0.,0.,-TAU*(draw+shot))
	if rest.has("Field"):
		var field := root.get_node("Field") as Node3D
		var power := maxf(draw,1.-smoothstep(.1,.64,shot) if fired else 0.)
		field.visible = power>.01 and (level>0. or fired)
		field.scale = Vector3.ONE*(.55+power*.52)
		if rest.has("Flame"):
			root.get_node("Sun").rotation = Vector3(.42*power,PI*power,0.)
			root.get_node("Moon").rotation = Vector3(0.,-PI*power,.58*power)
			root.get_node("Flame").rotation = Vector3(0.,power*TAU*.4,0.)


# Align local +Y to a chord. Recompute the perpendiculars instead of shearing
# the cross section as the strand changes direction.
static func _along(delta: Vector3) -> Basis:
	var y := delta.normalized()
	var ref := Vector3.RIGHT if absf(y.x)<.96 else Vector3.UP
	var z := ref.cross(y).normalized()
	return Basis(y.cross(z),y,z)


static func _bow(root: Node3D, data: Dictionary, draw: float, shot: float, fired: bool,
		reload_t: float, level: float) -> void:
	var crossbow: bool = data.sku=="crossbow"
	var tension := draw
	if fired:
		tension = 1.-smoothstep(0.,.235,shot)
	elif reload_t>0.:
		tension = smoothstep(.14,.7,reload_t) if crossbow else 0.
	elif crossbow and level>0.:
		tension = 1.
	var nock := Vector3(0.,data.height,-lerpf(data.brace,data.draw,tension))
	var arrow := root.get_node("Arrow") as Node3D
	arrow.visible = (level>0. and not fired and reload_t==0.) or (fired and shot<.235) \
		or (reload_t>=.48 and (reload_t<1. or level>0.))
	arrow.position = nock
	if reload_t>0.:
		arrow.position += Vector3(.052,.134,.042)*(1.-smoothstep(.48,.94,reload_t))
	if not crossbow:
		root.get_node("Support").position = nock
	for i in 2:
		var label := "LimbA" if i==0 else "LimbB"
		var limb := root.get_node(label) as Node3D
		var string := root.get_node("StringA" if i==0 else "StringB") as Node3D
		var s := 1. if i==0 else -1.
		limb.basis = Basis(Vector3.UP,-s*tension*.31) if crossbow else Basis(Vector3.RIGHT,s*tension*.218)
		var end: Vector3 = limb.transform * data[label]
		var segment := end-nock
		var basis := _along(segment)
		string.transform = Transform3D(Basis(basis.x,segment,basis.z),nock)
	# Tip is the release point even after the world takes ownership of flight.
	root.get_node("Tip").position = data.exit if fired or not arrow.visible else arrow.position+Vector3.FORWARD*data.span
	root.get_node("Edge").position = nock


static func _line(root: Node3D, data: Dictionary, t: float) -> void:
	var chain: bool = data.sku=="chain"
	var rack := root.get_node("Links") as MultiMeshInstance3D
	var hook := root.get_node("Hook") as Node3D
	var at: Vector3 = data.anchor
	var count: int = data.count
	var pitch: float = data.pitch
	var release := _pulse(t,.52,1.) if not data.stored else 0.
	var basis := Basis.IDENTITY
	# Rigid lengths. The travelling bend leaves the handle before the end weight.
	for i in count:
		var u := (i+.5)/count
		var bend := .64+TAU*(2.13*u+.13*u*u)
		var wave := sin(9.*u-TAU*t)*(.25 if chain else .53)
		var theta := lerpf(bend,wave,release)
		var chord := Vector3(.038*(1.-release)+.12*release*sin(u*PI),cos(theta),-sin(theta)).normalized()
		basis = _along(chord)
		var radius := 1. if chain else lerpf(1.,.37,u)
		var scale_by := Basis(basis.x*radius,basis.y,basis.z*radius)
		rack.multimesh.set_instance_transform(i,Transform3D(scale_by,at))
		at += chord*pitch
	hook.transform = Transform3D(basis,at)
	root.get_node("Tip").position = hook.transform * data.point
	root.get_node("Edge").position = hook.transform * data.cut
