# SPDX-License-Identifier: GPL-3.0-or-later
extends "population.gd"
## The workstation owns the resident. Motion is local scenery only. Production
## continues independently on the server and never depends on scene visibility.
const MECHANICS:=["Casual_Male","Frog","Bunny","Dino","Yeti"]
const RESEARCHERS:=["Casual_Female","OldClassy_Male","Witch","Wizard","Birb"]

func assign(model:Node3D,row:Array,index:int) -> void:
	var choices:=MECHANICS if row[0]=="shop" else RESEARCHERS
	var actor:=figure(choices[row[4]],Vector3.ZERO,.48,-1,"clan/%s/%s/%s/%s"%[row[0],row[1],row[2],row[4]])
	actor.node.reparent(model,false)
	actor.node.position=Vector3(-.9,0,.23)
	actor.node.rotation.y=PI
	actor.player.seek(fmod(index*.44,actor.player.current_animation_length),true)
	actor.merge({"route":[],"wait":1.+index%4,"target":.9,"wave":0.,"rest":0.})
	residents.append(actor)

func update_resident(actor:Dictionary,delta:float) -> void:
	var node:Node3D=actor.node
	if not node.is_visible_in_tree():return
	actor.rest=maxf(0,actor.rest-delta)
	actor.wave=maxf(0,actor.wave-delta)
	var dir:=node.to_local(observer.global_position)
	var yaw:=PI
	if dir.length()<2.7:
		yaw=node.rotation.y+atan2(dir.x,dir.z)
		if actor.rest<=0 and actor.player.has_animation("Wave"):
			actor.wave=actor.player.get_animation("Wave").length/GREETING_SPEED
			actor.rest=15.;play(actor,"Wave")
		elif actor.wave<=0:play(actor,"Idle")
	elif actor.wait>0:
		actor.wait-=delta
		play(actor,"Idle")
	else:
		yaw=signf(actor.target)*PI*.5
		node.position.x=move_toward(node.position.x,actor.target,delta*.85)
		play(actor,"Walk",.78)
		if is_equal_approx(node.position.x,actor.target):
			actor.target=-actor.target;actor.wait=4.5 if actor.target>0 else 6.
	node.rotation.y=lerp_angle(node.rotation.y,yaw,minf(1.,delta*5.))
