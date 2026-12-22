# SPDX-License-Identifier: GPL-3.0-or-later
extends "stride.gd"
## Measure both toes on the live SDK avatar, after the terrain pass.
func cycle(sprint:bool) -> void:
 var label:="Sprint" if sprint else "Jog_Fwd"
 w.field_sprinting=sprint
 Input.action_press("walk_forward")
 await frames(35)
 var rig:=w.skeleton
 var baseline:float=w.motion.sole_height*rig.global_basis.y.length()
 var spacing:=0.
 var lift:=0.
 var flight_frames:=0
 var contacts:=[0,0]
 var planted:=[false,false]
 var anchor:=[Vector3.ZERO,Vector3.ZERO]
 var slip:=0.
 var knee_min:=180.
 var knee_max:=0.
 var heel:=0.
 var arm_width:=0.
 var wrist_min:=INF
 var wrist_max:=-INF
 var pelvis:=rig.find_bone("pelvis")
 var neck:=rig.find_bone("neck")
 var head:=rig.find_bone("head")
 var lean_min:=90.
 var lean_max:=-90.
 var low_hip:=INF
 var rest_height:=rig.get_bone_global_rest(pelvis).origin.y
 for frame in 120:
  await physics_frame
  check(w.is_on_floor() and w.motion.current==label,label+" must keep capsule grounded")
  var hip_centre:=rig.get_bone_global_pose(pelvis).origin
  var trunk:=rig.get_bone_global_pose(neck).origin-hip_centre
  var pitch:=rad_to_deg(atan2(trunk.z,trunk.y))
  var face:=rig.get_bone_global_pose(head).basis*rig.get_bone_global_rest(head).basis.inverse()*Vector3.BACK
  check(face.y>-.36 and face.y<.03,label+" gaze stays on the path")
  lean_min=minf(lean_min,pitch);lean_max=maxf(lean_max,pitch)
  low_hip=minf(low_hip,hip_centre.y/rest_height)
  var gap:=INF
  spacing+=absf((foot("L")-foot("R")).dot(w.visual.global_basis.x.normalized()))
  for i in 2:
   var side:String=["L","R"][i]
   var scale:=rig.global_basis.y.length()
   var elbow:=rig.get_bone_global_pose(rig.find_bone("forearm."+side)).origin*scale
   var hand:=rig.get_bone_global_pose(rig.find_bone("hand."+side)).origin*scale
   arm_width=maxf(arm_width,maxf(absf(hand.x),absf(elbow.x)))
   check(hand.x*elbow.x>0,label+" arms stay on their own side")
   wrist_min=minf(wrist_min,hand.z);wrist_max=maxf(wrist_max,hand.z)
   var ankle:=foot(side)
   var toe:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("toes."+side)).origin)
   var level:=minf(ankle.y,toe.y-w.global_position.y)-baseline
   var thigh:=rig.get_bone_global_pose(rig.find_bone("thigh."+side)).origin
   var knee:=rig.get_bone_global_pose(rig.find_bone("shin."+side)).origin
   var flex:=rad_to_deg((knee-thigh).angle_to(rig.get_bone_global_pose(rig.find_bone("foot."+side)).origin-knee))
   knee_min=minf(knee_min,flex);knee_max=maxf(knee_max,flex)
   heel=maxf(heel,ankle.y)
   check(level>-.002,label+" floor penetration")
   gap=minf(gap,level)
   if level<.001:
    if not planted[i]:anchor[i]=toe
    contacts[i]+=1
    slip=maxf(slip,toe.distance_to(anchor[i]))
   planted[i]=level<.001
  if gap>.025:flight_frames+=1
  lift=maxf(lift,gap)
 spacing/=120.
 print("%s   peak=%.3f m   heel=%.3f m   ankle spacing=%.3f m   flight=%d/120   contacts=%s   knee=%.1f..%.1f   plant drift=%.3f m"%[label,lift,heel,spacing,flight_frames,contacts,knee_min,knee_max,slip])
 print("%s   lean=%.1f..%.1f degrees   minimum hip height=%.3f of rest"%[label,lean_min,lean_max,low_hip])
 check(lean_min>(10. if sprint else 3.) and lean_max<(24. if sprint else 18.),label+" upright trunk")
 check(low_hip>.91,label+" avoid a crouched support pose")
 check(lift>(.089 if sprint else .061) and lift<.13,label+" visible, bounded flight")
 check(contacts.min()>=15 and flight_frames>24,label+" both sides plant and recover")
 check(spacing>.09 and spacing<.16,label+" narrow lanes without crossing")
 check(knee_max>110 and knee_min>8 and knee_max<147,label+" knee folds without snapping straight")
 check(slip<.048,label+" plant drift")
 check(arm_width<.19 and wrist_max-wrist_min>.34,label+" compact forward and back arm drive")
 check(absf(w.motor.actual_speed-(7.4 if sprint else 3.45))<.04,label+" full speed")

func ramp() -> void:
 # Calibrated partial travel through the walk/run boundary in both directions.
 var previous:=foot("L")
 var previous_right:=foot("R")
 var peak_step:=0.
 for frame in 120:
  var strength:=lerpf(.40,1.,1.-absf(frame-60.)/60.)
  Input.action_press("walk_forward",strength)
  await physics_frame
  var left:=foot("L")
  var right:=foot("R")
  peak_step=maxf(peak_step,maxf(left.distance_to(previous),right.distance_to(previous_right)))
  check(w.is_on_floor() and left.is_finite() and right.is_finite(),"Grounded through acceleration and deceleration")
  check((left-right).dot(w.visual.global_basis.x.normalized())>0,"Ramp must not cross ankles")
  if frame==60:check(w.motion.current=="Jog_Fwd","Full stick reaches run")
  previous=left
  previous_right=right
 print("Peak ankle travel per frame on ramp: %.3f m"%peak_step)
 check(peak_step<.135 and w.motion.current=="Walk","Continuous return to walking")
 Input.action_release("walk_forward")

func run() -> void:
 if not prepare():return
 floor_body.get_child(0).shape.size=Vector3(80,.2,200)
 await frames(8)
 await ramp()
 for offset in [0,9,20,29]:
  Input.action_press("walk_forward",.4)
  await frames(30+offset)
  await ramp()
 await frames(25)
 await cycle(false)
 await cycle(true)
 w.field_sprinting=false
 await cycle(false)
 Input.action_release("walk_forward")
 await frames(35)
 check(w.motion.current=="Idle" and w.is_on_floor(),"Clean stop after sprint")
 w.queue_free();await process_frame
 if errors.is_empty():print("PASS: running cadence, support, flight, knee range and stop")
 quit(0 if errors.is_empty() else 1)
