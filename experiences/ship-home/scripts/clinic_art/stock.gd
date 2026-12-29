# SPDX-License-Identifier: GPL-3.0-or-later
extends "../arrival_art/craft.gd"
## Old copper and the tern stamp from the court, new enamel from Asha's room.
const Seq = preload("sequence.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const FOAM := Color("b6f3da")
const SNOW := Color("eef6dc")
const PINE := Color("12646b")
const PLATE := Color("246f7f")
const GLAZE := Color("279c9d")
const CALICO := Color("ffcb8e")
const ROSE := Color("cb5143")
const NIGHT := Color("23324d")

# Cut an entire moving assembly on one sheet, in its joint's rest axes.
func cut() -> void:
	k.place()
	k.sheet = K.Sheet.new()

func part(label: String, at: Transform3D, limit := 46., material: ShaderMaterial = null) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.mesh = k.sheet.mesh()
	mesh.material_override = material if material else K.Finish.shared()
	mesh.transform = at
	mesh.visibility_range_end = limit
	mesh.visibility_range_end_margin = 2.
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.root.add_child(mesh)
	k.place()
	k.use(K.FRAME)
	return mesh

func medallion(at: Vector3, radius: float) -> void:
	k.rod(at,at+Z*.046,radius,BRASS,K.METAL,radius*.94,12)
	k.rod(at+Z*.046,at+Z*.064,radius*.84,PINE,K.ENAMEL,-1.,12)
	tern(at+Z*.066,radius*.74,SHELL,K.TILE)

# Ring of soft green light pinched between two copper ferrules.
func collar(p: Vector3, dir: Vector3, r: float) -> void:
	k.rod(p-dir*r*.29,p+dir*r*.29,r*1.19,COPPER,K.METAL,-1.,10)
	k.rod(p-dir*r*.12,p+dir*r*.12,r*1.206,FOAM,K.LIT,-1.,10)
