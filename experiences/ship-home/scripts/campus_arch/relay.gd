# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## The old instrument lane carries a shared optical bench. Its west shoe
## rests on the teaching room's transfer bridge between the two turbines.
## The other rests on the lab's annular shoulder, outside the rotary table.
## No posts, opaque roof or changes to the two playable rooms.
const SCHOOL := Vector3(1.238,12.589,10.)
const LAB := Vector3(8.868,11.696,9.939)
const AXIS := Vector3(5.083,14.782,10.)

func build() -> void:
	k.place()
	for side: float in K.SIDES:
		var start := SCHOOL if side<0. else LAB
		var end := AXIS+X*side*2.761
		var rise := end.y-start.y
		var shift := Vector2(end.x-start.x,start.z-end.z)
		var dye := LAGOON if side<0. else PORT
		form(start,DECK,[
			[.526,.673,.36,0.,JADE,K.ENAMEL],
			[.498,.634,.372,.379,BRONZE,K.METAL],
			[.371,.511,.333,.582,dye,K.ENAMEL],
			[.314,.416,.309,rise*.488,IVORY,K.ENAMEL,shift*.201],
			[.297,.374,.28,rise*.831,IVORY,K.ENAMEL,shift*.807],
			[.284,.346,.223,rise,dye,K.ENAMEL,shift]],2)
		# Follow the rising shoe before canting in. The lab end in particular
		# has to clear the camera lane up to seven metres over the paving.
		var knee := start.lerp(end,.201)+Y*(rise*(.488-.201))
		k.solid((start+knee)*.5,Vector3(start.distance_to(knee),.712,.851),K.span(start,knee))
		k.solid((knee+end)*.5,Vector3(knee.distance_to(end),.564,.727),K.span(knee,end))
		k.rod(end-X*.386,end+X*.386,.473,dye,K.ENAMEL,-1.,12)
		k.rod(end+X*side*.36,end+X*side*.476,.314,BRONZE,K.METAL)
		k.use(K.CARVING)
		pipe(PackedVector3Array([start+Z*.477,start+Vector3(0,.784,.449),
				start.lerp(end,.61)+Vector3(.117*side,0,.412),end+Z*.365]),.068,BRONZE)
		k.use(K.FRAME)
		k.seal()
	# The calibration line is a physical filament. Leave the two outer
	# lenses open and put the colour wheel only in the central bearing.
	k.rod(AXIS-X*2.575,AXIS+X*2.575,.036,MINT,K.LIT,-1.,6)
	for side: float in K.SIDES:
		pipe(PackedVector3Array([AXIS+Vector3(-2.734,0,side*.299),
				AXIS+Vector3(-2.254,-.32,side*.457),AXIS+Vector3(-1.72,-.484,side*.589),
				AXIS+Vector3(0,-.581,side*.718),AXIS+Vector3(1.72,-.484,side*.589),
				AXIS+Vector3(2.254,-.32,side*.457),AXIS+Vector3(2.734,0,side*.299)]),
				.081,NICKEL)
	for j in range(-1,2):
		var p := AXIS+X*j*1.736
		var radius := .971 if j==0 else .814
		k.hoop(p,X,radius,.142,.168,TEAL if j else BRONZE,K.ENAMEL,16)
		k.solid(p,Vector3(.173,radius*1.824,radius*1.824))
		k.use(K.CARVING)
		k.hoop(p,X,radius-.124,.033,.09,AMBER if j==0 else MINT,K.LIT,16)
		k.use(K.FRAME)
	k.solid(AXIS-Y*.439,Vector3(5.368,.204,1.298))
	k.use(K.CARVING)
	k.hoop(AXIS,Vector3(.769,.296,.568).normalized(),.745,.095,.091,SUN,K.METAL,16)
	k.rod(AXIS-Y*.884,AXIS+Y*.884,.047,BRONZE)
	k.rod(AXIS-X*.144,AXIS+X*.144,.365,SKY,K.GLASS,.298,12)
	k.use(K.FRAME)
