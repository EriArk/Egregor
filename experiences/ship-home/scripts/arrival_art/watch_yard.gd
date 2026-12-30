# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two stations along the same sight line. The overhead tackle lifts stock
## at the trestle. A port-side dressing tool fits the next plate to the belt.
const Loft = preload("../slipway_art/loft.gd")
const Cradle = preload("../slipway_art/cradle.gd")
const K = Loft.K
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LIFT := Loft.LIFT
const BELT := Cradle.BELT
const SEAM := BELT+Vector3(-6.41,0,.87)
const TRAVEL := 1.24
var _gear: Array[Node3D] = []
var _before: Array[Transform3D] = []
var _posed: Array[Transform3D] = []
var _tool: Node3D
var _head: MeshInstance3D
var _lamp: OmniLight3D
var _shell: Node3D
var _shore: Node3D

func build(stage: Node3D, yard: Node3D, hull: Node3D) -> void:
	_shore = stage
	_shell = hull
	for path: NodePath in [^"LooseStrake",^"HoistFalls",^"Winch"]:
		_gear.append(yard.get_node(path) as Node3D)
	if not is_instance_valid(_shell):
		return
	_tool = Node3D.new()
	_tool.name = "PortPress"
	stage.add_child(_tool)
	var k := K.new(1)
	_slide(k)
	_plate(k)
	k.root.free()
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffbe71")
	_lamp.omni_range = 3.65
	_lamp.light_cull_mask = 1 | Cradle.OWNER_LAYER
	_lamp.shadow_enabled = false
	_tool.add_child(_lamp)

# The yoke is attached to the back cheek of the existing western tower.
# Keep its two rams offset from the real jaws, sight gauge and signal vane.
func _slide(k: K) -> void:
	k.begin_part()
	var post: Vector3 = Cradle.POSTS[0]+Y*BELT.y
	var pivot := Vector3(post.x,post.y,SEAM.z)
	k.rod(post,pivot,.194,K.TAR)
	k.beam(post-Y*1.82,pivot,.162,.181,K.JADE,K.ENAMEL,X)
	k.hoop(pivot,Z,.28,.117,.289,K.LEMON,K.ENAMEL)
	k.rod(pivot,pivot+X*2.176,.204,K.OXIDE,K.ENAMEL,.157,12)
	k.rod(pivot+X*1.76,pivot+X*2.29,.174,K.TAR)
	for i in 4:
		k.hoop(pivot+X*(1.745+i*.151),X,.203,.046,.063,K.GOLD)
	k.box(pivot+X*1.934,Vector3(.37,.3,1.17),K.JADE,K.ENAMEL)
	for s: float in K.SIDES:
		var arm := pivot+Z*s*.45
		k.rod(arm+X*1.802,arm+X*2.34,.119,K.CU)
		k.rod(arm+X*2.311,arm+X*2.44,.13,K.TAR)
	k.part(_tool,"Steady")

# Eight tangent facets follow the same 1.025:1 railway as Cradle._tip().
# The inner face stops on the painted seam. The dogs hold the dry side.
func _edge(z: float) -> Vector3:
	var r := 6.391
	var across := (SEAM.z+z-BELT.z)/1.025
	return Vector3(BELT.x-SEAM.x-sqrt(r*r-across*across)-.063,0.,z)

func _plate(k: K) -> void:
	k.begin_part()
	for i in range(-4,4):
		var a := _edge(i*.252)
		var b := _edge((i+1)*.252)
		k.beam(a,b,.825,.112,K.BONE if i != 2 else K.JADE,K.ENAMEL,-X)
		for s: float in K.SIDES:
			var rail := Y*s*.394-X*.039
			k.beam(a+rail,b+rail,.057,.091,K.CU,K.METAL,-X)
			k.stud((a+b)*.5+Y*s*.304-X*.058,-X,.025,K.TAR)
		k.beam(a-X*.06,b-X*.06,.089,.017,K.OXIDE,K.ENAMEL,-X)
	for s: float in K.SIDES:
		var arm := Z*s*.45
		var shoe := _edge(arm.z)-X*.091
		k.rod(arm-X*2.81,arm-X*.397,.079,K.STEEL)
		k.rod(arm-X*.526,shoe,.126,K.TAR)
		k.rod(shoe-X*.117,shoe,.229,K.LEMON,K.ENAMEL)
		k.hoop(shoe-X*.118,X,.146,.032,.021,K.GLINT,K.LIT)
	k.box(-X*.478,Vector3(.222,.307,1.219),K.JADE,K.ENAMEL)
	k.rod(-X*3.02,-X*.484,.125,K.STEEL)
	_head = k.part(_tool,"HullPlate",SEAM)

# No clock, batch, reserve or production state is advanced. Remember the
# last external pose even if Works.tick continues between camera samples.
func _lift(raised: float) -> void:
	var height := lerpf(.694,2.864,raised)
	for piece in _gear:
		if not is_instance_valid(piece):
			release()
			return
	for i in _gear.size():
		var part := _gear[i]
		if i == _before.size():
			_before.append(part.transform)
			_posed.append(part.transform)
		elif not part.transform.is_equal_approx(_posed[i]):
			_before[i] = part.transform
		match i:
			0:
				part.position.y = height
			1:
				part.position.y = height+1.417
				part.scale.y = Loft.HOOK+.073-part.position.y
			2:
				part.rotation.z = raised*5.46
		_posed[i] = part.transform

func release() -> void:
	for i in _before.size():
		var part := _gear[i]
		if is_instance_valid(part) and part.transform.is_equal_approx(_posed[i]):
			part.transform = _before[i]
	_before.clear()
	_posed.clear()

func pose(t: float, quiet: bool) -> bool:
	var working := t >= 5.5 and t < 18.5
	if working:
		var up := smoothstep(10.85,14.38,t)*(1.-smoothstep(14.84,17.61,t))
		_lift(.67*up if quiet else up)
	elif not _before.is_empty():
		release()
	# A replay can find an empty berth or a different hull. Cut to the
	# actual strake being seated against its two chocks in that case.
	if not is_instance_valid(_tool):
		return false
	_tool.visible = working and is_instance_valid(_shell) and _shell.is_visible_in_tree() and \
			_shore.to_local(_shell.global_position).distance_to(BELT+Vector3(0,.49,-.26)) < .22
	if not _tool.visible:
		return false
	var seat := smoothstep(14.66,17.08,t)
	_head.position = SEAM-X*TRAVEL*(1.-seat)
	var arc := smoothstep(16.9,17.43,t)*(1.-smoothstep(17.89,18.62,t))
	_lamp.position = _head.position+Vector3(-.34,.51,.92-.87*smoothstep(17.,18.43,t))
	_lamp.light_energy = .75+arc*(.48 if quiet else 1.36)
	return true
