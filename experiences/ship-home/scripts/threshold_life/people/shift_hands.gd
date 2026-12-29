# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the four close performances (three in reduced mode) receive the
## working-hand pass. A sleeper has no prop clock, attachment or new rig.
const Fingers = preload("hand_fit.gd")
const Stock = preload("prop_stock.gd")
const Walk = preload("../walk.gd")
const IK = Fingers.IK
const TAKE := .78
const TASK := {
	"read":"book", "study":"book",
	"measure":"scanner", "inspect":"scanner", "check":"scanner", "fit":"scanner",
	"file":"slate", "sketch":"slate", "report":"slate",
	"pack":"case", "unpack":"case",
	"meal":"cup", "taste":"ladle", "bake":"ladle", "stir":"ladle",
}
var kind := ""
var holder: BoneAttachment3D
var prop: MeshInstance3D
var left: Fingers
var right: Fingers
var reading := Vector3.INF
var contact := Vector3.INF
var _rig: Skeleton3D
var _ik: IK
var _stock: Stock
var _head: int
var _attention := 0.


func _init(ik: IK, stock: Stock) -> void:
	_ik = ik
	_rig = ik.rig
	_stock = stock
	_head = ik.bones.get("head",-1)


func _fit() -> bool:
	if not left:
		left = Fingers.new(_ik,"L")
		right = Fingers.new(_ik,"R")
	return left.ready and right.ready


func stow() -> void:
	_attention = 0.
	reading = Vector3.INF
	contact = Vector3.INF
	if is_instance_valid(holder) and holder.visible:
		holder.hide()
		prop.hide()
		prop.mesh = null
		prop.transform = Transform3D.IDENTITY
	kind = ""


func _carry(id: String, hand: Fingers, frame: Transform3D) -> void:
	if not is_instance_valid(holder):
		holder = BoneAttachment3D.new()
		holder.name = "WorkHand"
		holder.hide()
		_rig.add_child(holder)
		prop = MeshInstance3D.new()
		prop.name = "Workpiece"
		prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		prop.skeleton = NodePath("")
		holder.add_child(prop)
	var change := kind != id or holder.bone_idx != hand.wrist
	if change:
		holder.bone_name = _rig.get_bone_name(hand.wrist)
		prop.mesh = _stock.piece(id)
		kind = id
	# The socket follows every later skeleton update. Use this tick's pose
	# also for a manual seek before the first skeleton_updated notification.
	var wrist := _rig.get_bone_global_pose(hand.wrist)
	holder.transform = wrist
	prop.transform = wrist.affine_inverse()*frame
	if change:
		prop.show()
		holder.show()
		holder.reset_physics_interpolation()


# In object-centre coordinates each arm permits a ball of translations.
# Project once onto their common volume, including the circle where both
# constraints are active. Neither handle moves relative to the object.
static func shared_origin(want: Vector3, a: Vector3, ra: float, b: Vector3, rb: float) -> Vector3:
	var first := a+(want-a).limit_length(ra)
	if first.distance_squared_to(b) <= rb*rb:
		return first
	var second := b+(want-b).limit_length(rb)
	if second.distance_squared_to(a) <= ra*ra:
		return second
	var gap := b-a
	var span := gap.length()
	if span <= .00001:
		return a+(want-a).limit_length(minf(ra,rb))
	var axis := gap/span
	var along := (ra*ra-rb*rb+span*span)/(2.*span)
	var mid := a+axis*along
	return mid+(want-mid).slide(axis).normalized()*sqrt(maxf(0.,ra*ra-along*along))


# The path owns the approach and release. An off-screen time skip can enter
# on any phase of a job. Never wait for a pickup callback from an old clip.
func perform(path: Walk, action: String, beat: float, reduced: bool, available: float) -> void:
	var id: String = TASK.get(action,"")
	var edge := minf(path.age,path.left)
	var start := Walk.RISE if action == "meal" else .0
	var amount := smoothstep(start,start+.45,edge)*available
	if id.is_empty() or amount <= .001 or not _fit():
		stow()
		return
	var soft := .24 if reduced else 1.
	var wave := sin(beat*1.33)*soft
	var shift := cos(beat*.92)*soft
	# Measure from the chest centre before either clavicle starts to glide.
	var centre := (_ik.point(left.shoulder)+_ik.point(right.shoulder))*.5
	var tilt: float = Stock.TILT[id]
	var pose := Vector3(tilt+.055*wave,.074*shift,.037*wave)
	var reach := Vector3(.009*shift,-.062+.008*wave,.229+.009*shift)
	var hand := left
	match id:
		"book":
			pose.y += sin(beat*.67)*.115*soft
			reach.y -= .011
		"scanner":
			var scan := smoothstep(.08,.9,sin(beat*1.46))*soft
			pose.x -= .22*scan
			pose.y += .20*shift
			reach += Vector3(.016*shift,.042*scan,.013*scan)
		"slate":
			reach += Vector3(.012,.002,.012)
		"case":
			reach += Vector3(0.,-.036,.008)
			pose.y *= 2.
		"cup":
			var sip := smoothstep(.1,.92,sin(beat*1.24))
			pose = Vector3(-.47*sip,0.,-.08*shift)
			reach = Vector3(.047,-.072,.197).lerp(Vector3(.014,.052,.165),sip)
		"ladle":
			hand = right
			reach = Vector3(-.055+.046*soft*cos(beat*2.8),-.044,.203+.024*soft*sin(beat*2.8))
			pose = Vector3(-.55+.10*wave,0.,.21*shift)
			if action == "taste":
				var taste := smoothstep(.14,.91,sin(beat*1.8))
				# Bring the bowl across from the right. Tipping only about X
				# would send it away from the face towards the stove.
				pose = pose.lerp(Vector3(.48,0.,1.14),taste)
				reach = reach.lerp(Vector3(-.118,.112,.170),taste)
	# Seat both pads before showing the rigid piece, including when the
	# approach is interrupted by conversation or a jump in the route clock.
	var weight := smoothstep(0.,TAKE,amount)
	var axes := Basis.from_euler(pose)
	var rail := axes*Stock.rail_axis(id)
	var anchor: Vector3 = Stock.RAIL[id]
	var primary := axes*anchor
	var press := smoothstep(.52,.97,sin(beat*3.2))*soft
	var want := centre+reach
	var first := hand.prepare(want+primary,rail,false,weight)-primary
	var origin := first+(want-first).limit_length(hand.radius)
	var second := id not in ["cup","ladle"]
	var mark := axes*(anchor*Vector3(-1,1,1))
	if second:
		var tap := id == "slate"
		if tap:
			mark = axes*Vector3(-.016+.026*shift,.007+.01*wave,-.030+.011*press)
		var other := right.prepare(want+mark,axes if tap else rail,tap,weight)-mark
		if first.distance_to(other) >= hand.radius+right.radius:
			stow()
			return
		origin = shared_origin(want,first,hand.radius,other,right.radius)
	hand.hold(origin+primary,rail,weight,press,id == "scanner" or id == "case")
	var frame := Transform3D(axes,hand.palm()-primary)
	contact = Vector3.INF
	if second:
		contact = frame.origin+mark
		if id == "slate":
			right.touch(contact,axes,weight)
		else:
			right.hold(contact,rail,weight,1.-press)
	if amount < TAKE:
		stow()
		return
	_carry(id,hand,frame)
	_attention = .79*smoothstep(TAKE,1.,amount)
	reading = frame.origin if id not in ["ladle","cup"] else Vector3.INF


# Applied after the resident's normal eye and head pass. It also covers
# check, file and report, whose native clips glance straight ahead.
func attend() -> void:
	if not reading.is_finite() or _head < 0:
		return
	var neck := _rig.get_bone_parent(_head)
	var ray := reading - _ik.point(_head) - Vector3.UP*.082
	var pitch := clampf(-atan2(ray.y,maxf(.08,Vector2(ray.x,ray.z).length())),.12,.51)
	var yaw := clampf(atan2(ray.x,ray.z),-.28,.28)
	var face := Basis.from_euler(Vector3(pitch,yaw,0))*_rig.get_bone_global_rest(_head).basis
	var local := _rig.get_bone_global_pose(neck).basis.inverse()*face
	var before := _rig.get_bone_pose_rotation(_head)
	_rig.set_bone_pose_rotation(_head,before.slerp(local.get_rotation_quaternion(),_attention).normalized())
