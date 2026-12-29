# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Add a working hand after locomotion. Targets are in the pilot's rest
## metres, relative to the actual moving shoulder. Use the SDK shoulder
## glide, two-link reach and half-rotation cap, including the receiving arm.
const IK = preload("res://addons/avatar/limb_ik.gd")
const Walk = preload("../walk.gd")
var _ik: IK
var _role := ""
var _offer := 0.
var _answer := 0.

func bind(ik: IK, role: String) -> void:
	_ik = ik
	_role = role

func release() -> void:
	_offer = 0.
	_answer = 0.

func apply(path: Walk, activity: String, beat: float, dt: float, listening: bool,
		fresh: bool, reduced: bool) -> void:
	var helping := float(activity == "help")
	_offer = helping if fresh else move_toward(_offer,helping,dt*3.1)
	_answer = move_toward(_answer,float(listening),dt*3.6)
	if _offer > .001:
		_palm("L",Vector3(-.037,-.054,.213),_offer,Vector3(.04,.48,1.),.13)
		_palm("R",Vector3(.021,-.153,.088),_offer,Vector3(0.,-.7,.26),.44)
		return
	if listening or activity == "walk" or activity == "fall":
		return
	var ready := smoothstep(0.,.43,minf(path.age,path.left))
	var soft := .45 if reduced else 1.
	match activity:
		"duty":
			_post(beat,soft*(1.-_answer))
		"meal":
			var bite := smoothstep(.1,.92,sin(beat*1.24))
			var cup := Vector3(-.017,-.132,.153).lerp(Vector3(-.06,.047,.146),bite)
			var seated := smoothstep(Walk.RISE,Walk.RISE+.54,minf(path.age,path.left))
			_palm("L",cup,seated,Vector3(-.25,.43,.32),.62)
			_palm("R",Vector3(.021,-.158,.117),seated,Vector3(.24,-.18,.7),.13)
		"practice":
			var jab := smoothstep(.48,.978,sin(beat*3.45))*soft
			_palm("R",Vector3(.036,.024-.042*jab,.124+.093*jab),ready,Vector3(0.,.4,1.),.92)
			_palm("L",Vector3(-.031,.016,.124-.028*jab),ready,Vector3(0.,.65,.2),.88)
		"stir","taste","bake":
			var point := Vector3(.059+.053*cos(beat*2.8)*soft,.004,.193+.029*sin(beat*2.8)*soft)
			if activity == "taste":
				point = point.lerp(Vector3(.074,.052,.141),smoothstep(.14,.91,sin(beat*1.8)))
			_palm("R",point,ready,Vector3(.1,.17,.9),.54)
		"measure","sketch","study","fit","read","inspect","file","report","pack","unpack":
			var lift := smoothstep(.14,.95,sin(beat*1.47))
			_palm("L",Vector3(-.093,-.073,.126),ready*.93,Vector3(-.8,.3,.33),.34)
			_palm("R",Vector3(.075+.033*cos(beat*3.1),-.042,.11+.041*lift),
					ready*lift*soft,Vector3(.86,-.38,.52),.18)
		"steady":
			_palm("R",Vector3(.034,-.041,.116),ready,Vector3(.73,.25,.18),.12)

func _post(beat: float, weight: float) -> void:
	var lift := smoothstep(.04,.94,sin(beat*.83))*weight
	match _role:
		"guide","historian","instruments","council":
			_palm("L",Vector3(-.04+.069*cos(beat*2.1),.014,.166),lift,Vector3(-.32,.41,.71),.16)
		"coach","blades","marksman":
			var cue := smoothstep(-.27,.91,sin(beat*2.13))*weight
			_palm("R",Vector3(.025,.037,.176),cue,Vector3(.02,.59,.51),.67)
		"dispatcher","clerk","instructor":
			_palm("L",Vector3(.128,-.018,.138),lift,Vector3(.78,.38,.2),.22)
		"smith","foreman","medic":
			_palm("L",Vector3(-.10,-.082,.134),lift,Vector3(-.94,.08,.29),.41)
			_palm("R",Vector3(.067,-.026,.139),lift,Vector3(.59,-.79,.22),.33)
		"watch","neighbour","classmate":
			_palm("R",Vector3(.016,-.133,.122),lift*.76,Vector3(.5,.05,.49),.18)

func _palm(side: String, reach: Vector3, weight: float, point: Vector3, curl: float) -> void:
	if weight < .001:
		return
	var rig := _ik.rig
	var arm: int = _ik.bones["upper_arm."+side]
	var wrist: int = _ik.bones["hand."+side]
	var sign_x := 1. if side == "L" else -1.
	var goal := rig.to_global(_ik.point(arm)+reach)
	var pole := rig.global_basis * Vector3(.58*sign_x,-.94,-.35)
	_ik.reach_arm(side,goal,pole,weight)
	var forearm := rig.get_bone_global_pose(rig.get_bone_parent(wrist)).basis
	var start := rig.get_bone_pose_rotation(wrist)
	var current := (forearm*(start*Vector3.UP)).normalized()
	var swing := Quaternion(current,point.normalized())
	var turn := Quaternion.IDENTITY.slerp(swing,minf(1.,.93/maxf(.001,swing.get_angle()))*weight)
	var local := forearm.get_rotation_quaternion()
	rig.set_bone_pose_rotation(wrist,(local.inverse()*turn*local*start).normalized())
	if curl > .01:
		_ik.close_fingers(side,curl*weight,curl*weight*1.16)
