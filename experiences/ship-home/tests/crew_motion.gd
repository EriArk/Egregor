# SPDX-License-Identifier: GPL-3.0-or-later
extends "stride.gd"

func run() -> void:
 if not prepare():return
 await frames(15)
 var origin:=w.position
 var initial:float=w.visual.rotation.y
 var partner:=origin+Vector3(1.1,1.2,.38)
 w.attend(partner);w.yaw=1.8
 await frames(30)
 check(is_equal_approx(initial,w.visual.rotation.y),"Nearby people and free look do not turn the body")
 w.acknowledge(partner)
 await frames(34)
 check(w.behavior.greeting() and w.visual.basis.z.normalized().dot(Vector3(1.1,0,.38).normalized())>.996,"Face conversation partner")
 check(w.position.distance_to(origin)<.005 and is_equal_approx(w.yaw,1.8),"Keep the camera and body origin")
 Input.action_press("walk_left")
 await frames(3)
 check(not w.behavior.greeting() and w.is_moving,"Walk away immediately")
 Input.action_release("walk_left")
 await frames(25)
 w.gesture_at(w.position+Vector3(0,.8,1))
 await frames(8)
 check(w.motion.current=="Interact","Begin equipment gesture")
 w.equipment.equip(Kit.IDS[1],Kit.Scanner,w.skeleton)
 await frames(1)
 check(not w.motion.gesturing() and w.equipment.definition==Kit.Scanner,"Switch cancels reach")
 await frames(40)
 var hand:=w.skeleton.get_bone_global_pose(w.skeleton.find_bone("hand.R"))
 var socket:Basis=w.skeleton.global_basis*hand.basis
 var model:Node3D=w.equipment._attachment.get_child(0)
 check((socket*model.basis).z.normalized().dot(w.camera.global_basis.z)>.996,"Scanner follows the camera")
 w.equipment.unequip();await frames(2)
 check(not w.equipment.use_item(),"No action during stow")
 w.stop_maneuvers()
 check(w.equipment._outgoing==null and not w.behavior.greeting(),"Deck transition clears pending visuals")
 w.equipment.equip(Kit.IDS[1],Kit.Scanner,w.skeleton)
 w.anonymous();await frames(2)
 check(w.equipment.definition==null and w.skeleton==null and not w.equipment.animate_switches,"Identity release detaches gear")
 w.queue_free();await process_frame
 print("CREW MOTION: ", "PASS" if errors.is_empty() else "FAIL")
 quit(0 if errors.is_empty() else 1)
