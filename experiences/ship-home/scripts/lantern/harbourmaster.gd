# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The left instrument uses the ticket office's clock. The right one plots
## world-space traffic relative to this berth on a logarithmic range scale.
const Line=preload("res://scripts/public_line.gd")
const Journey=preload("res://scripts/ferry_journey.gd")
const CENTRE := Vector3(3.29,1.065,10.273)
const RADIUS := .218
const CONTACTS := 17
var dots: MultiMesh
var timer: Label3D
var spoke: MeshInstance3D
var used_at:=-1.
var last_second:=-1

func build() -> void:
	name="Harbourmaster"
	var console:=Vector3(2.645,.997,10.307)
	var title:=Label3D.new()
	title.text="02   WILLOW"
	title.font_size=32
	title.pixel_size=.00187
	title.position=console+Vector3.UP*.058
	title.modulate=Color("ffdc8d")
	title.outline_size=0
	title.double_sided=false
	add_child(title)
	timer=title.duplicate() as Label3D
	timer.position.y=console.y-.041
	timer.font_size=39
	timer.modulate=Color("7effd8")
	add_child(timer)

	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo=true
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var flare:=SurfaceTool.new()
	flare.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:
		var colour:=Color("62eed3")
		colour.a=.72 if i==12 else .022*i
		for pt:Vector3 in [Vector3.ZERO, Vector3.RIGHT.rotated(Vector3.BACK,(i-12)*.041),
				Vector3.RIGHT.rotated(Vector3.BACK,(i-11)*.041)]:
			flare.set_color(colour)
			flare.add_vertex(pt*RADIUS)
	spoke=MeshInstance3D.new()
	spoke.mesh=flare.commit()
	# The station batches static material overrides. Keep the sweep dynamic.
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	spoke.mesh.surface_set_material(0,ink)
	spoke.position=CENTRE
	spoke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spoke)
	var screen:=MultiMeshInstance3D.new()
	dots=MultiMesh.new()
	dots.transform_format=MultiMesh.TRANSFORM_3D
	dots.use_colors=true
	var spot:=CylinderMesh.new()
	spot.height=.003
	spot.top_radius=.008
	spot.bottom_radius=.008
	spot.radial_segments=10
	dots.mesh=spot
	dots.instance_count=CONTACTS
	dots.visible_instance_count=0
	screen.multimesh=dots
	screen.material_override=ink
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)

func _plot(index:int,p:Vector3,amber:bool) -> int:
	var offset:=Vector2(p.x,-p.z)
	var length:=offset.length()
	if length<.15 or length>6500.:return index
	var spot:=offset.normalized()*RADIUS*(.11+.86*log(1.+length)/log(6501.))
	var basis:=Basis(Vector3.RIGHT,PI*.5).scaled(Vector3.ONE*(1.27 if amber else .87))
	dots.set_instance_transform(index,Transform3D(basis,CENTRE+Vector3(spot.x,spot.y,.004)))
	dots.set_instance_color(index,Color("ffcc65" if amber else "83ffdb"))
	return index+1

func refresh(h) -> void:
	if to_local(h.walker.global_position).distance_squared_to(CENTRE)>144.:return
	var world=h.flight.avionics.world
	var clock:float=world.now+world.fraction
	if last_second!=world.now:
		last_second=world.now
		var wait:=Line.wait_at(0,world.now,0)
		var left:int=Line.service(world.now,0).leave-world.now if wait==0 else wait
		timer.text=("OUT  " if wait==0 else "IN  ")+Journey.clock(left)
	spoke.rotation.z=-fposmod(clock,4.)*PI*.5
	if absf(used_at-clock)<.12:return
	used_at=clock
	var next:=0
	if not h.lines.is_empty():
		next=_plot(next,to_local(h.lines[0].global_position),true)
	for model:Node3D in h.flight.traffic.models.values():
		if next==CONTACTS:break
		if model.is_visible_in_tree():
			next=_plot(next,to_local(model.global_position),false)
	dots.visible_instance_count=next
