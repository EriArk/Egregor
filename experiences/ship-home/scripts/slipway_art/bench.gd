# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/joinery.gd"
## The same indexed sheets and opaque grain as the houses. Only a change of
## district, viewing distance or actual mechanical joint splits a draw.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const TAR := Color("173648")
const JADE := Color("11676d")
const OXIDE := Color("b4472c")
const LEMON := Color("ffb43c")
const CYAN := Color("74fbeb")
const STEEL := Color("899498")
const PATINA := Color("398779")
const SAIL := Color("f6d898")

func _init(layer: int) -> void:
	super("Slipway", Transform3D.IDENTITY, layer, ["11676d","ffb43c","ffedc5","74fbeb",.52])
	body.name = "Masonry"

func _mesh(parent: Node3D, label: String, limit: float) -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	surface.name = label
	surface.mesh = sheet.mesh()
	surface.material_override = Finish.shared()
	if limit > 0.:
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface.visibility_range_end = limit
		surface.visibility_range_end_margin = 2.
	parent.add_child(surface)
	return surface

# Everything between begin_part and part is in joint coordinates. The moving
# envelope over the pad is never included in the permanent flight registry.
func begin_part() -> void:
	place()
	sheet = Sheet.new()

func part(parent: Node3D, label: String, at := Vector3.ZERO, yaw := 0., limit := 54.) -> MeshInstance3D:
	var piece := _mesh(parent, label, limit)
	piece.transform = Transform3D(Basis(Y, yaw), at)
	use(FRAME)
	place()
	return piece

func district(label: String) -> void:
	seal()
	for i in sheets.size():
		use(i)
		if sheet.vertices.is_empty():
			continue
		var limit := 0. if i == FRAME else (70. if i == CARVING else 35.)
		_mesh(root, label + ["Outline","Trim","Tools"][i], limit)
		sheets[i] = Sheet.new()
	use(FRAME)
	place()

func lantern(p: Vector3, r: float, colour := GLINT) -> void:
	drum(p, r*.84, r*1.84, colour, LIT, r, 8)
	drum(p+Y*r, r*1.28, r*.41, TAR, METAL, r*.66)
	drum(p-Y*r, r*.75, r*.26, CU, METAL, r*.96)
	for s: float in SIDES:
		box(p+X*s*r*.91, Vector3(.032,r*2.,.035), BEAM, METAL)

func column(p: Vector3, h: float, w: float, dye: Color) -> void:
	pad(p+Y*.16, Vector3(w*1.84,.32,w*1.84), .09, ROCK, STONE)
	box(p+Y*(.5*h+.145), Vector3(w,h-.29,w), dye, ENAMEL)
	for y: float in [.4, h-.27]:
		pad(p+Y*y, Vector3(w*1.32,.16,w*1.32), .05, CU, METAL)
	solid(p+Y*h*.5, Vector3(w*1.35,h,w*1.35))

# A tensioned awning. The stitched edge and the supporting slats follow the
# same sagged section. The roof collider is above a standing shoulder camera.
func awning(p: Vector3, width: float, depth: float, slope: float, dye: Color, bands: int) -> void:
	var step := width / bands
	var start := p-X*width*.5
	for j in range(4):
		var t := j*.25
		var a := start+Z*depth*t+Y*(slope*t-.29*sin(t*PI))
		var b := start+Z*depth*(t+.25)+Y*(slope*(t+.25)-.29*sin((t+.25)*PI))
		for i in bands:
			var l := X*step*i
			var r := X*step*(i+1)
			var shade := SAIL if i%4 == 1 else (dye if i%2 else dye.lightened(.11))
			face(a+l, b+l, b+r, a+r, shade, CLOTH)
			if j == 0:
				var mid := a+(l+r)*.5-Y*.29
				face(a+l, a+r, a+r-Y*.156, a+l-Y*.156, shade, CLOTH)
				face(a+l-Y*.156, a+r-Y*.156, mid, mid, shade, CLOTH)
				rod(a+l-Y*.16, mid, .014, GOLD, METAL, -1., 5)
				rod(mid, a+r-Y*.16, .014, GOLD, METAL, -1., 5)
		for fraction: float in [0., .5, 1.]:
			var rail := X*width*fraction-Y*.028
			rod(a+rail, b+rail, .049, BEAM)
		if j == 0 or j == 3:
			var edge := (a if j == 0 else b)-Y*.033
			rod(edge-X*.087, edge+X*(width+.087), .077, CU)
		var across := X*width*.5
		solid((a+b)*.5+across, Vector3(a.distance_to(b),.09,width), span(a,b,X))

func stud(p: Vector3, normal: Vector3, radius := .033, tint := GOLD) -> void:
	rod(p-normal*.007, p+normal*.023, radius, tint, METAL, radius*.8, 6)

func wheel(p: Vector3, normal: Vector3, radius: float, tint: Color) -> void:
	hoop(p, normal, radius, .14*radius, radius*.21, tint, ENAMEL, 14)
	rod(p-normal*radius*.22, p+normal*radius*.22, radius*.22, CU)
	var rim := span(Vector3.ZERO,normal)
	for i in 3:
		var d := Basis(normal, i*PI/3.)*rim.y*(radius*.91)
		rod(p-d, p+d, radius*.048, GOLD, METAL, -1., 5)
