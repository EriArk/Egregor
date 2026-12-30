# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/gathering/diner.gd"
## The same cook and face rig at the entrance and at the table. The
## contact stays on the shore layer just like the benches on either side.
const Contact := preload("../locomotion/resident_body.gd")
const Cut := preload("../nearshore_arch/joinery.gd")
const Ware := preload("tableware.gd")
const Seat := preload("setting.gd")
var _clock := .0
var _talking := false
var _body: Contact


func welcome(spec: Dictionary, layer: int) -> void:
	name = "GardenCook"
	position = Seat.HEAD
	prepare(0, spec.people[0], "orchard", 1)
	_body = Contact.new(layer)
	add_child(_body)
	_body.show()
	pose(.0, .0, Vector3(0.,1.25,3.), -1, .0, false)


func holding_chat(active: bool) -> void:
	_talking = active
	# Speech has already parked the visitor. Keep the cook's own
	# capsule out of the portrait sweep until control returns.
	_body.visible = not active


func face_captain(point: Vector3) -> void:
	var delta := get_parent_node_3d().to_local(point) - position
	rotation.y = atan2(delta.x,delta.z)


func greet(dt: float, visitor: Vector3, look: bool, voiced: bool) -> void:
	_clock += dt
	var toward := visitor if look else get_parent_node_3d().to_global(Vector3(.3,1.2,1.55))
	var ray := get_parent_node_3d().to_local(toward) - position
	rotation.y = rotate_toward(rotation.y,atan2(ray.x,ray.z),3.95*dt)
	portrait_yaw = .0
	portrait_pitch = clampf(atan2(ray.y-portrait_eye.y,maxf(.4,Vector2(ray.x,ray.z).length())),-.20,.24)
	pose(dt,_clock,to_local(toward),0 if _talking else -1,.0,voiced)


# Repeat the supper cloth on the left post, with a stitched sprig and
# four brass drops. A recognisable landmark from the path, no UI arrow.
static func napkin() -> MeshInstance3D:
	var cloth := Ware.JADE_CLOTH
	var thread := Ware.BORDER
	var k := Cut.new("napkin",Transform3D.IDENTITY,0,[cloth,thread,Ware.GLAZE,Cut.GLINT,.14])
	var pin := Vector3(-.82,2.09,1.985)
	k.place(pin)
	k.rod(Vector3(-.55,0,0),Vector3(.11,0,0),.025,Cut.BEAM,Cut.WOOD,.025,7)
	for panel in 8:
		var x := -.516+.06*panel
		var z := .052+.034*cos(PI*.75*panel)
		var next := .052+.034*cos(PI*.75*(panel+1))
		var hem := -.70-.16*sin(PI*panel/8.)
		var end := -.70-.16*sin(PI*(panel+1)/8.)
		var a := Vector3(x,-.01,z)
		var b := Vector3(x+.06,-.01,next)
		var c := Vector3(x+.06,end,next-.02)
		var d := Vector3(x,hem,z-.02)
		var p := d.lerp(a,.106)
		var q := c.lerp(b,.106)
		k.face(a,p,q,b,cloth.lightened(.032*(panel%3)),Cut.CLOTH)
		k.face(p,d,c,q,thread if panel%3 else Ware.GLAZE,Cut.CLOTH)
		if panel%2==0:
			k.rod(d,d-Vector3.UP*.076,.012,thread,Cut.CLOTH,.007,4)
			k.drum(d-Vector3.UP*.089,.022,.038,Cut.GOLD,Cut.METAL,-1.,6)
	var start := Vector3(-.298,-.618,.101)
	k.rod(start,start+Vector3(.05,.417,.0),.009,thread,Cut.CLOTH,.006,4)
	for i in 5:
		var base := start + Vector3(.008,.063,0)*i
		var side := Vector3.RIGHT * (.123 if i%2==0 else -.123)
		var mid := base+side*.57+Vector3.UP*.053
		k.face(base,mid-Vector3.UP*.037,base+side+Vector3.UP*.111,mid+Vector3.UP*.037,
			thread if i%2==0 else Ware.GLAZE,Cut.CLOTH)
	var banner := MeshInstance3D.new()
	banner.name = "OrchardLinen"
	banner.mesh = k.sheet.mesh()
	banner.material_override = Cut.Finish.shared()
	banner.visibility_range_end = 54.
	banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.root.free()
	return banner
