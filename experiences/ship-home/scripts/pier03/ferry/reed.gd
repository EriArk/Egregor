# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reed 03. The cabin, fittings, tracks and sill use the metres of the
## Pier 03 study. +Z is forward. The port door opens on either platform.
const Plan:=preload("../plan.gd")
const Model:=preload("res://assets/pier03/ferry/reed.scn")
const Paint:=preload("res://assets/pier03/ferry/paint.gdshader")
const Glass:=preload("res://assets/pier03/ferry/glass.gdshader")
const Field:=preload("res://assets/pier03/ferry/field.res")
const DOOR:=-5.65
const SILL:=Vector3(-2.66,.306,DOOR)
const QUAY:=Vector3(-4.68,.027,DOOR)
# Meet the existing interchange slab. Extra reach clears the laboratory dome.
const LAB_QUAY:=Vector3(-5.92,.027,DOOR)
const LAB_LIP:=Vector3(-1.50,.027,-.23)
const AISLE:=Vector3(-.08,.37,DOOR)
const EXIT:=Vector3(-2.18,.34,DOOR)
const FLOOR:=.31
const GUARD:=1<<9
const Y:=Vector3.UP
const Z:=Vector3.BACK
const ROWS:=[
 [Vector3(-1.36,0.,-3.672),.133,1.926],
 [Vector3(1.36,0.,-3.672),-.133,1.926],
 [Vector3(-1.404,0.,-7.328),PI-.047,1.848],
 [Vector3(1.404,0.,-7.328),PI+.047,1.848],
 [Vector3(2.123,-.035,-5.651),-PI*.5,1.751],
 [Vector3(-1.124,.0,-10.735),-.389,1.914],
 [Vector3(1.124,.0,-10.735),.389,1.914]]
# One place for the traveller, the following places for the real roster.
# Additional cushions remain available for sitting during the crossing.
const ORDER:=[9,7,4,2,1,3,0,5,6,8,10,11,12,13]
var aboard:=false
var hull:Node3D
var fore:Node3D
var aft:Node3D
var cabin:=StaticBody3D.new()
var hatch:=StaticBody3D.new()
var ramp:=StaticBody3D.new()
var guides:=StaticBody3D.new()
var threshold:=StaticBody3D.new()
var public_access:=false
var anchors:Array[Marker3D]=[]
var echo:Vector3
var lab:Vector3
var landing:=QUAY
var extended:=0.
var previous_site:=-1

func build(boat) -> void:
 var frame:=Plan.frame(boat.home.flight)
 boat.basis=frame.basis*Basis(Y,Plan.YAW)
 echo=frame*Plan.BERTH
 lab=boat.gate(15)+LAB_LIP-boat.basis*LAB_QUAY
 hull=Model.instantiate()
 boat.add_child(hull)
 fore=hull.get_node("Fore")
 aft=hull.get_node("Aft")
 boat.gangway=hull.get_node("HingedBridge")
 var paint:=ShaderMaterial.new()
 paint.shader=Paint
 paint.set_shader_parameter("field",Field)
 var glass:=ShaderMaterial.new()
 glass.shader=Glass
 for part:MeshInstance3D in hull.find_children("*","MeshInstance3D",true,false):
  part.material_override=glass if part.name.ends_with("Glass") else paint
  # Cull the upholstery sooner than the silhouette over the water.
  part.visibility_range_end=85. if part.name==&"Saloon" else 850.
  part.lod_bias=.55
 for body:StaticBody3D in [cabin,hatch,ramp,guides,threshold]:
  body.collision_layer=boat.LAYER if body==cabin else 0
  body.collision_mask=0
  boat.add_child(body)
 fit_cabin(boat)
 var art=boat.home.art
 boat.field_case=boat.home.Camp.field_case(art,hull,Vector3(2.252,2.31,-7.56))
 boat.field_case.rotation.y=-PI*.5
 boat.field_case.hide()
 hull.add_child(boat.operator_seat)
 boat.operator_seat.position=Vector3(.65,.84,-1.67)
 # Reuse the translated live indicator above the route dial.
 art.box(hull,Vector3(0,2.23,-2.57),Vector3(1.82,.26,.089),art.BRASS)
 art.box(hull,Vector3(0,2.23,-2.62),Vector3(1.76,.215,.04),art.NIGHT)
 hull.add_child(boat.board)
 boat.board.position=Vector3(0,2.23,-2.648)
 boat.board.rotation.y=PI
 boat.board.font_size=26
 boat.board.pixel_size=.0032
 boat.board.modulate=Color("ffcf84")
 boat.board.outline_size=0
 boat.sign_fonts(hull)

func solid(body:StaticBody3D,at:Vector3,size:Vector3,basis:=Basis.IDENTITY) -> void:
 var shape:=BoxShape3D.new()
 shape.size=size
 var collider:=CollisionShape3D.new()
 collider.shape=shape
 collider.transform=Transform3D(basis,at)
 body.add_child(collider)

func fit_cabin(boat) -> void:
 # A continuous floor with no lip at the mat, clear aisle and shaped stern.
 solid(cabin,Vector3(0,FLOOR-.13,-7.12),Vector3(5.34,.26,9.42))
 solid(cabin,Vector3(0,2.92,-7.12),Vector3(5.34,.26,9.42))
 solid(cabin,Vector3(0,1.55,-2.545),Vector3(5.22,2.6,.44))
 solid(cabin,Vector3(2.53,1.55,-6.14),Vector3(.24,2.6,7.60))
 solid(cabin,Vector3(-2.53,1.55,-3.425),Vector3(.24,2.6,2.19))
 solid(cabin,Vector3(-2.53,1.55,-8.35),Vector3(.24,2.6,3.14))
 solid(cabin,Vector3(-2.53,2.65,DOOR),Vector3(.28,.27,2.32))
 var p:=Vector3(-2.53,1.55,-9.88)
 for i in range(1,9):
  var a:=PI*i/8.
  var q:=Vector3(-2.53*cos(a),1.55,-9.88-1.94*sin(a))
  solid(cabin,(p+q)*.5,Vector3(p.distance_to(q)+.08,2.6,.20),Basis(Y,atan2(p.z-q.z,q.x-p.x)))
  p=q
 solid(cabin,Vector3(0,.727,-9.685),Vector3(1.80,.86,.69))
 solid(hatch,Vector3(-2.61,1.48,DOOR),Vector3(.17,2.47,2.32))
 var places:Array[Node3D]=[]
 for spec:Array in ROWS:
  var row:=Transform3D(Basis(Y,spec[1]),spec[0])
  var width:float=spec[2]
  solid(cabin,row*Vector3(0,.645,.32),Vector3(width-.048,.72,.84),row.basis)
  solid(cabin,row*Vector3(0,1.296,.005),Vector3(width-.05,1.02,.30),row.basis)
  for offset:float in [-.235,.235]:
   var chair:=Node3D.new()
   hull.add_child(chair)
   # CabinPassengers expects a standard-height bench underneath the hip.
   chair.transform=row.translated_local(Vector3(width*offset,.972-boat.deck.SEAT_TOP,.415))
   places.append(chair)
 boat.deck.saloon=hull
 for place:int in ORDER:
  var chair:=places[place]
  boat.deck.seats.append(chair)
  var foot:=hull.to_local(chair.global_position)
  var path:=Vector3(0,FLOOR,foot.z)
  if place in [8,9]:path.x=.75
  elif place>=10:path=Vector3(signf(foot.x)*1.375,FLOOR,-9.099)
  elif place<4:path.z=-3.917
  var marker:Marker3D=boat.home.art.rest_anchor(chair,"bench",Y*boat.deck.SEAT_TOP,chair.transform.affine_inverse()*path)
  marker.set_meta("seat_edge",.31)
  anchors.append(marker)
 boat.seat=anchors.front()

func set_landing(point:Vector3) -> void:
 if landing==point and ramp.get_child_count()>0:return
 landing=point
 # Keep the camera behind the ramp while the paid rider approaches.
 # A fixed collider per berth avoids scaling active physics bodies.
 for body:Node in [ramp,guides,threshold]:
  for part in body.get_children():part.free()
 var run:=SILL-point
 var slope:=Basis(Z,atan2(run.y,run.x))
 solid(ramp,(point+SILL)*.5-slope.y*.090,Vector3(run.length()+.19,.215,2.175),slope)
 solid(guides,point+Y*1.45,Vector3(.105,3.25,2.41))
 # Before boarding, passengers can walk up to the door to buy a ticket.
 # Only the shore layer sees this stop. The other side remains walkable.
 solid(threshold,SILL+Y*1.17,Vector3(.14,2.58,2.43))
 for side:float in [-1.,1.]:
  solid(guides,(point+SILL)*.5+Vector3(.06,1.43,1.092*side),Vector3(run.length()+.38,3.25,.108))
  solid(threshold,(point+SILL)*.5+Vector3(0,.39,1.092*side),Vector3(run.length(),1.12,.108))
 solid(guides,(point+SILL)*.5+Y*2.48,Vector3(run.length()+.38,.21,2.28))

func over_plate(foot:Vector3) -> bool:
 return foot.x>=landing.x-.13 and foot.x<SILL.x+.13 and absf(foot.z-DOOR)<1.19

func on_ramp(boat,site:int,player:Vector3) -> bool:
 if not public_access or site!=previous_site:return false
 var foot:Vector3=boat.to_local(player)
 return over_plate(foot) and absf(foot.y-.2)<.47

func station(boat) -> String:
 var w=boat.home.flight.avionics.world
 var player:Vector3=boat.home.walker.global_position
 var foot:Vector3=boat.to_local(player)
 if w.now>=boat.Line.arrival(w.passage) and foot.x< -1.10 and absf(foot.z-DOOR)<1.15:return "ferry_gangway"
 if boat.nearby_person():return "ferry_guest"
 var nearest:=1.14
 var place:Marker3D
 for i in anchors.size():
  if i>0 and i<=boat.guests.size():continue
  var anchor:=anchors[i]
  var distance:=player.distance_to(anchor.to_global(anchor.get_meta("approach")))
  if distance<nearest:
   nearest=distance
   place=anchor
 if place:
  boat.seat=place
  return "ferry_seat"
 return "ferry_ticket"

# Before accelerating, lift clear of the station deck or the cove. The same
# published 95 second leg includes door, gangway and docking movements.
func origin(run:Dictionary,clock:float) -> Vector3:
 var elapsed:float=clock-run.leave
 var remaining:float=run.arrive-clock
 var lift:=smoothstep(2.45,8.0,minf(elapsed,remaining))
 var t:=smoothstep(run.leave+8.,run.arrive-8.,clock)
 var start:=echo if run.origin==1 else lab
 var end:=echo if run.dest==1 else lab
 var arc:=sin(t*PI)
 return start.lerp(end,t)+Vector3(-22.*arc,18.*lift+35.*arc,0.)

func pose(boat,run:Dictionary,clock:float,carry:bool) -> void:
 var before:Vector3=boat.global_position
 var site:int=run.origin if clock*2.<run.leave+run.arrive else run.dest
 var away:=minf(clock-run.leave,run.arrive-clock)
 var shore:bool=run.docked and not aboard
 # A missed service takes no fare. Bring anyone still on the public
 # plate back to this landing before withdrawing its walk surface.
 if public_access and not aboard and (not shore or site!=previous_site) and boat.home.outside:
  var pilot=boat.home.walker
  var waiting:Vector3=boat.to_local(pilot.global_position)
  if over_plate(waiting) and waiting.y>-.15 and waiting.y<2.38 and boat.home.passage_site()==previous_site:
   pilot.global_position=boat.gate_world(previous_site)+Y*.08
   pilot.velocity=Vector3.ZERO
   pilot.require_neutral=true
   pilot.reset_physics_interpolation()
 public_access=shore
 var water:float=1.-smoothstep(2.45,4.3,away) if site==1 else 0.
 var phase:=clock*1.24
 var heave:=water*(.0155*sin(phase)+.009*sin(phase*1.75+.96))
 var roll:=water*(.0035*sin(phase-.8)+.0015*sin(phase*1.75+.48))
 var motion:=Basis(Z,roll)
 var pivot:=Vector3(-.6,0.,DOOR)
 boat.position=origin(run,clock)+Y*heave
 hull.transform=Transform3D(motion,pivot-motion*pivot)
 var shut:=smoothstep(1.4,2.4,away)
 fore.position.z=-1.259*shut
 aft.position.z=1.259*shut
 extended=1.-smoothstep(0.,1.4,away)
 var deployed:=extended>.001
 boat.gangway.visible=deployed
 threshold.collision_layer=boat.home.flight.WALK_LAYER if public_access else 0
 ramp.collision_layer=(boat.LAYER|threshold.collision_layer) if deployed else 0
 guides.collision_layer=GUARD if deployed else 0
 hatch.collision_layer=0 if deployed else boat.LAYER
 if deployed:
  set_landing(QUAY if site==1 else LAB_QUAY)
  # The bronze foot stays on the pier while the sill bobs with the hull.
  var start:=hull.transform.affine_inverse()*(landing-Y*heave)
  var rise:=SILL-start
  var turn:=Basis(Z,atan2(rise.y,rise.x))
  var scale_x:=rise.length()*extended/2.02
  boat.gangway.transform=Transform3D(turn.scaled_local(Vector3(scale_x,1,1)),SILL-rise*extended)
 if carry:
  # Physics normally propagates at the end of this step. Publish the
  # moved deck before the character motor samples it, including fast travel.
  for body:StaticBody3D in [cabin,hatch,ramp,guides]:body.force_update_transform()
  var walker=boat.home.walker
  walker.global_position+=boat.global_position-before
  var foot:Vector3=boat.to_local(walker.global_position)
  # A last-second boarder cannot be left in space. Retract the plate
  # underfoot and carry them over the mat, even after a saved time skip.
  if foot.x< -2.10 and absf(foot.z-DOOR)<1.16:
   var edge:=lerpf(-2.10,landing.x+.33,extended)
   if previous_site!=site:edge=-2.10
   if foot.x<edge:
    foot.x=edge
    foot.y=maxf(foot.y,lerpf(landing.y,FLOOR,inverse_lerp(landing.x,SILL.x,minf(edge,SILL.x)))+.025)
    walker.global_position=boat.to_global(foot)
 previous_site=site

func board(boat) -> void:
 var h=boat.home
 var walker=h.walker
 var w=h.flight.avionics.world
 var voyage:Dictionary=boat.Line.voyage(w.passage)
 var position_on_plate:Vector3=boat.to_local(walker.global_position)
 var at_gate:bool=walker.global_position.distance_to(boat.gate_world(voyage.origin))<1.85
 var already_on:=over_plate(position_on_plate) and absf(position_on_plate.y-.2)<.47
 var walk_on:bool=extended>.999 and w.now<voyage.leave and (already_on or at_gate)
 var foot:=AISLE
 if walk_on:
  foot=position_on_plate if already_on else landing+Vector3(.45,.14,0)
  foot.x=clampf(foot.x,landing.x+.36,SILL.x)
  foot.z=clampf(foot.z,DOOR-.72,DOOR+.72)
 walker.global_position=boat.to_global(foot)
 walker.collision_mask=boat.LAYER|GUARD
 var back:Vector3=boat.global_basis*(Vector3.LEFT if walk_on else Vector3.BACK)
 walker.yaw=atan2(back.x,back.z)
 walker.pitch=-.13
 walker.pivot.rotation=Vector3(walker.pitch,walker.yaw,0)
