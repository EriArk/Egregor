# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## An instance of the regular generated Chubrik. The terminal owns only the
## posing of these named residents. The shared rig and portraits stay intact.
const Resident = preload("res://scripts/port_resident.gd")
const Anatomy = preload("res://addons/avatar/chubriki/rig.gd")
const U := Vector3.UP
const FORWARD := Vector3.BACK # canonical local +Z
var rig: Skeleton3D
var citizen
var seated := false
var phase := .0
var cadence := .0

func dress(id: String, model: String, job: String, dye: Color, chair := false) -> void:
	set_meta("traveller", id)
	seated = chair
	Resident.dress(self,model,dye,Resident.PASSENGER_HEIGHT if seated else Resident.STAFF_HEIGHT,id,job,true)
	citizen = get_node("Chubrik")
	rig = citizen.rig
	# Keep one writer for the bones. Drive the SDK face and the skeleton from
	# the same local clock even when the camera returns after a long trip.
	citizen.player.stop()
	citizen.player.active = false
	citizen.set_process(false)
	rig.reset_bone_poses()
	phase = citizen.clock
	if seated:
		var hip := Anatomy.rest(0)
		hip.y = .071
		rig.set_bone_pose_position(0,hip)
		for leg: int in [4,7]:
			rig.set_bone_pose_rotation(leg,Quaternion(Vector3.RIGHT,-1.42))
			rig.set_bone_pose_rotation(leg+1,Quaternion(Vector3.RIGHT,1.36))
		# Keep the jacket draped over the thighs instead of through the cushion.
		for i in range(Anatomy.CLOTH,rig.get_bone_count(),2):
			var bend := .43 if i==Anatomy.CLOTH else .22
			rig.set_bone_pose_rotation(i,Quaternion(Vector3.RIGHT,-bend))

func glance(clock: float, tilt: float, yaw: float, lean: float, voice := .0) -> void:
	var t := phase + clock
	var breathing := .013 * sin(t*2.26)
	rig.set_bone_pose_rotation(1,Quaternion(Vector3.RIGHT,lean+breathing))
	rig.set_bone_pose_rotation(2,Quaternion(U,sin(t*.94)*.025))
	rig.set_bone_pose_rotation(3,Quaternion.from_euler(Vector3(tilt-lean+sin(t*1.62)*.026, yaw, .027*cos(t*1.12))))
	citizen.head.emote(t,voice,maxf(.43,citizen.look.joy)+.058*sin(t*1.76))

func hand(left: bool, grip: Vector3, wrist_angle := .0) -> void:
	# Two-bone IK in rig space, lengths measured on this exact SDK skeleton.
	var arm := 10 if left else 13
	var elbow := arm+1
	var wrist := arm+2
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(arm))
	var shoulder: Vector3 = parent*rig.get_bone_rest(arm).origin
	var target := rig.to_local(get_parent().to_global(grip))
	var axis := (target-shoulder).normalized()
	var upper := rig.get_bone_rest(elbow).origin
	var lower := rig.get_bone_rest(wrist).origin
	var a := upper.length()
	var b := lower.length()
	var span := clampf(shoulder.distance_to(target),absf(a-b)+.001,a+b-.001)
	var along := (a*a - b*b + span*span)/(2.*span)
	var pole := Vector3(.42 if left else -.42,-1.,-.21)
	var offset := (pole - axis*pole.dot(axis)).normalized()*sqrt(maxf(0.,a*a-along*along))
	var mid := axis*along+offset
	var upper_turn := Quaternion(upper.normalized(),mid.normalized())
	var lower_turn := Quaternion(lower.normalized(),(axis*span-mid).normalized())
	rig.set_bone_pose_rotation(arm,parent.basis.get_rotation_quaternion().inverse()*upper_turn)
	rig.set_bone_pose_rotation(elbow,upper_turn.inverse()*lower_turn)
	rig.set_bone_pose_rotation(wrist,Quaternion(Vector3.DOWN,wrist_angle))

func reach_pair(at: Vector3, half_width: float, angle := .0) -> void:
	var across := basis.x*half_width
	hand(true,at+across,angle)
	hand(false,at-across,-angle)
