# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Fixed front anvils and a ratchet on the outside of each. No animated
## transform moves the face away from its collider or from an impact mark.
const K = preload("bay.gd")
const Plan = preload("layout.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


# A bound canvas pad, marked with two slashes instead of a bull. The pad
# turns on its own normal, so the cylinder and painted face stay coincident.
static func pivot(k: K) -> MeshInstance3D:
	var p: Vector3 = Plan.POINTS.pivot
	var r: float = Plan.TARGETS.pivot.radius
	k.plate_body("pivot")
	var lip := Vector3(.02,r+.002,r+.002)
	k.hulls.append(AABB(p-lip,Vector3(Plan.THICKNESS,lip.y,lip.z)+lip))
	k.begin_part()
	k.rod(Vector3.ZERO,X*Plan.THICKNESS,r,K.CARMINE,K.CLOTH,-1.,24)
	k.hoop(X*.137,X,r+.002,.014,.052,K.DARK,K.CLOTH,24)
	k.hoop(-X*.003,X,r*.92,.025,.01,K.LINEN,K.CLOTH,24)
	for side: float in K.SIDES:
		var stripe := Z*.058*side-X*.009
		k.beam(stripe+Y*.189-Z*.109,stripe-Y*.189+Z*.109,.059,.012,K.LINEN,K.CLOTH,X)
		var tab := Y*side*(r-.049)-X*.009
		k.box(tab,Vector3(.016,.063,.108),K.INDIGO,K.CLOTH)
		k.box(tab-X*.006,Vector3(.01,.033,.044),K.GOLD,K.ENAMEL)
	return k.finish_part("PivotPad",p,39.)


static func build(k: K, id: String) -> MeshInstance3D:
	var p: Vector3 = Plan.POINTS[id]
	var r: float = Plan.TARGETS[id].radius
	var finish: int
	var rim: Color
	var light: Color
	var lobes: int
	match id:
		"dummy":
			finish = K.CLOTH
			rim = K.CARMINE
			light = K.GLINT
			lobes = 3
		"plate_near":
			finish = K.WOOD
			rim = K.CARMINE
			light = K.FLARE
			lobes = 4
		"plate_mid":
			finish = K.METAL
			rim = K.TEAL
			light = K.FOAM
			lobes = 6
		_:
			finish = K.GLASS
			rim = K.INDIGO
			light = Color("ace7ff")
			lobes = 8
	k.plate_body(id)
	k.rod(p,p+X*Plan.THICKNESS,r,K.LINEN,finish,-1.,32)
	k.hoop(p+X*.097,X,r+.037,.074,.191,K.DARK,K.METAL,32)
	k.hoop(p-X*.006,X,r*.935,r*.144,.014,rim,K.ENAMEL,32)
	k.hoop(p-X*.009,X,r*.673,r*.12,.02,K.DARK,K.ENAMEL,28)
	k.hoop(p-X*.008,X,r*.421,r*.033,.017,rim,K.ENAMEL,24)
	k.rod(p-X*.014,p+X*.012,r*.31,rim,K.ENAMEL,-1.,20)
	k.hoop(p-X*.015,X,r*.26,r*.041,.01,light,K.LIT,20)
	k.rod(p-X*.02,p-X*.009,r*.12,K.GOLD,K.METAL,-1.,12)
	k.use(K.CARVING)
	for i in lobes*2:
		var rot := Basis(X,TAU*i/(lobes*2))
		k.box(p+rot.y*(r*.858)-X*.018,Vector3(.018,r*.088,.044),K.GOLD,K.METAL,rot)
	# Old, asymmetric repairs deliberately leave the middle clean.
	for i in 7:
		var dir := Y.rotated(X,1.24+i*.691)
		var notch := p+dir*(r*(.43+.042*(i%5)))-X*.021
		var tint := K.BEAM if finish != K.METAL else K.CU
		k.beam(notch,notch+dir*.094+Z*.023,.023,.006,tint,K.CLOTH,X)
	k.use(K.FRAME)
	# Include the rotating teeth without enlarging the scoring radius.
	var half := Vector3(.151,r+.148,r+.148)
	k.hulls.append(AABB(p+X*.051-half,half*2.))
	k.flush()
	k.begin_part()
	k.hoop(X*.078,X,r+.113,.078,.105,K.GOLD,K.METAL,24)
	for i in lobes:
		var rot := Basis(X,TAU*i/lobes)
		var key := rot.y*(r+.064)
		k.box(key+X*.016,Vector3(.158,.117,.222),rim,K.ENAMEL,rot)
		k.box(key-X*.073,Vector3(.03,.073,.155),light,K.LIT,rot)
	return k.finish_part("Ratchet"+id.to_pascal_case(),p,64.)
