# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All fixed clearances and bearing centres, shared by the yard, the
## rigging and the fixtures. Pump parts face +Z before the quarter turn.
const POINTS := {
	"door":Vector3(0.,0.,7.), "clue":Vector3(-.65,0.,-3.5),
	"station":Vector3(-5.30,0.,.65), "vista":Vector3(6.25,0.,-4.60)}
const SHOTS := {
	"clue":[Vector3(1.593,5.36,1.262),Vector3(-1.266,-.745,-8.3)],
	"station":[Vector3(-2.276,2.45,3.746),Vector3(-7.874,1.216,-.52)],
	"vista":[Vector3(2.46,9.55,-2.354),Vector3(9.58,-2.803,-10.42)]}
const FACE := Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
const RIM := -5.68
const SKEW := .175
const BEAM := 9.84
const BACK := 11.62
const GATE := 8.958
const FOOT := -6.5
const LOW := -4.757
const FLOOD := -.385
const PIT := Vector3(-.65,0.,-9.286)
const STOP := -2.36
const TOP := 2.984
const PITCH := 1.162
const PULLEY := Vector3(PITCH,7.96,0.)
const RAIL := .523
const GALLERY := 9.155
const STAFF := Vector3(-2.936,0.,-6.202)
const ROSE := Vector3(-1.119,2.128,.083)
const PLANT := Vector3(-8.464,0.,.648)
const FLY := Vector3(-.935,1.466,.712)
const THROW := .293
const BAR := 1.233
const DIAL := Vector3(.958,2.838,.804)
const TUBE := Vector3(.951,.528,.634)
const HEAD := 1.541
const OUTLET := Vector3(-6.482,1.16,-5.278)
const LANDING := Vector3(9.787,.146,-8.68)
const RACK := Vector3(9.021,0.,2.48)

static func lip(x: float) -> float:
	return RIM-SKEW*x

static func inside(p: Vector3) -> bool:
	if not p.is_finite() or p.y<-.52 or p.y>4.46: return false
	if absf(p.x)>BEAM or p.z<lip(p.x) or p.z>BACK: return false
	if p.x< -7.13 and absf(p.z-PLANT.z)<2.291: return false
	if p.x< -8.56 and p.z< -1.61: return false
	if p.x>8.206 and absf(p.z-RACK.z)<2.234: return false
	if absf(p.x)>3.124 and absf(p.z-GATE)<.456: return false
	return true

static func box(body: StaticBody3D, p: Vector3, size: Vector3, yaw := .0) -> void:
	var block := BoxShape3D.new()
	block.size = size
	var piece := CollisionShape3D.new()
	piece.shape = block
	piece.rotation.y = yaw
	piece.position = p
	body.add_child(piece)

static func fit(parent: Node3D, layer: int) -> void:
	var wall := StaticBody3D.new()
	wall.name = "PitBank"
	wall.collision_layer = layer
	wall.collision_mask = 0
	parent.add_child(wall)
	# A single motor surface without seams. The inclined front guard is
	# continuous across the low viewing rails, including for a running jump.
	box(wall,Vector3(0.,-.285,2.),Vector3(20.,.57,19.6))
	box(wall,Vector3(0.,2.79,RIM-.096),Vector3(21.,5.7,.248),atan(SKEW))
	box(wall,Vector3(0.,2.79,BACK+.08),Vector3(20.,5.7,.188))
	for hand: float in [-1.,1.]:
		box(wall,Vector3(hand*(BEAM+.044),2.79,2.06),Vector3(.236,5.7,19.44))
		box(wall,Vector3(hand*6.554,2.836,GATE),Vector3(6.91,5.765,.98))
	box(wall,Vector3(0.,5.4,GATE),Vector3(6.4,.676,1.06))
	box(wall,PLANT+Vector3(0.,2.235,0.),Vector3(2.736,4.57,4.713))
	box(wall,Vector3(-9.18,2.615,-2.888),Vector3(1.343,5.33,2.761))
	box(wall,RACK+Vector3(0.,2.364,0.),Vector3(1.735,4.83,4.55))
