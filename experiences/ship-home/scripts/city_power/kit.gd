# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore/concourse.gd"
## All fixed iron is pressed into district sheets, in island coordinates.
## Only assemblies that can actually turn are instanced separately.
const COPPER := Color("d37843")
const SEA := Color("189494")
const BALTIC := Color("224760")
const SUN := Color("ffba43")
const COLD := Color("61dcec")
const TILE := Color("418489")
const SKY := Color("659dbd")
const CORAL := Color("e06143")
const LEAF := Color("3a9966")
const PALM := Color("185f53")
const LIME := Color("a9d854")
const HONEY := Color("df9950")
const LEVEL := 6.
const MID := 104.
const NEAR := 58.
const PALETTE := ["167f87","ffbf56","efdec7","ffcf88",.25]
var root: Node3D
var hulls: Array[AABB] = []

func begin(parent: Node3D, layer: int, label: String) -> void:
	# Each module owns several install batches. Retain the flight
	# volumes for previous batches, including their moving parts.
	if parent != root:
		hulls = []
	root = parent
	k = K.new("energy_"+label,Transform3D.IDENTITY,layer,PALETTE)

func finish() -> void:
	var assembly := k.install(root)
	hulls.append_array(assembly.hulls)
	for part: MeshInstance3D in assembly.root.find_children("*","MeshInstance3D",false,false):
		if part.name==&"Outline":
			continue
		part.add_to_group(&"scenery_lod")
		part.visibility_range_end = MID if part.name==&"Fretwork" else NEAR
	k = null

func moving(label: String, surface: ArrayMesh, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = surface
	instance.material_override = K.Finish.shared()
	instance.position = at
	root.add_child(instance)
	return instance

# Single-sided drawing on opaque substrates. The parent shell supplies
# the depth, occlusion and shadow, even on a short scenery setting.
func mark(p: Vector3, right: Vector3, up: Vector3, tone: Color, finish_id := K.LIT) -> void:
	k.face(p-right-up,p+right-up,p+right+up,p-right+up,tone,finish_id)

func beacon(p: Vector3, tone: Color) -> void:
	k.drum(p+Y*.121,.245,.245,JADE,K.ENAMEL,.214)
	k.drum(p+Y*.374,.174,.271,tone,K.LIT,.123)

func collar(p: Vector3, axis: Vector3, radius: float, dye := BRONZE) -> void:
	k.rod(p-axis*radius*.46,p+axis*radius*.46,radius,dye,K.METAL,-1.,8)

# Insulated trunk, visible through armoured inspection covers on the walks.
# Ends land inside the actual stubs of the adjacent machinery.
func conduit(a: Vector3, b: Vector3, dye: Color, width := .41) -> void:
	var axes := K.span(a,b,(b-a).normalized().cross(Y))
	var mid := (a+b)*.5
	var r := axes.x*a.distance_to(b)*.5
	k.use(K.FRAME)
	mark(mid,-r,axes.z*width*.5,GASKET,K.METAL)
	mark(mid+Y*.002,-r,axes.z*width*.286,dye,K.ENAMEL)
	k.use(K.CARVING)
	var count := maxi(1,ceili(a.distance_to(b)/2.871))
	for i in count:
		var at := a.lerp(b,(i+.5)/count)+Y*.004
		mark(at,-axes.x*.093,axes.z*width*.57,NICKEL,K.METAL)
		mark(at+axes.x*.189,-axes.x*.049,axes.z*width*.262,SOFT,K.LIT)
	k.use(K.FRAME)

func shutoff(p: Vector3, normal: Vector3, radius: float, dye: Color) -> void:
	var side := Y.cross(normal).normalized()
	var top := normal.cross(side)
	k.rod(p-normal*.286,p+normal*.057,radius*.216,BRONZE,K.METAL,-1.,6)
	k.hoop(p,normal,radius,radius*.147,radius*.178,dye,K.ENAMEL,12)
	for j in 3:
		var edge := side.rotated(normal,TAU*j/3.)*radius*.938
		k.beam(p,p+edge,radius*.138,radius*.163,IVORY,K.ENAMEL,normal)
	k.rod(p+top*radius*.796,p+top*radius*1.14,.058,NICKEL)

# A branching pedestal carries cable shoes and a locally visible breaker.
func breaker_box(p: Vector3, width: float, tone: Color, yaw := 0.) -> void:
	var axes := Basis(Y,yaw)
	k.use(K.FRAME)
	k.box(p+Y*.262,Vector3(width+.092,.524,1.349),JADE,K.ENAMEL,axes)
	plate(p+Y*1.071,Vector3(width,1.541,1.175),.306,IVORY,K.ENAMEL,axes)
	k.solid(p+Y*.91,Vector3(width,1.82,1.208),axes)
	var face := p+Y*1.098+axes.z*.593
	k.box(face,Vector3(width-.328,1.011,.116),TEAL,K.ENAMEL,axes)
	k.use(K.CARVING)
	for i in 3:
		var s := face+axes.x*width*(i-1)*.204
		k.box(s+axes.z*.116,Vector3(.245,.589,.18),GASKET,K.METAL,axes)
		k.box(s+axes.z*.27+Y*.034,Vector3(.18,.346,.26),tone if i==1 else LINEN,K.ENAMEL,
				axes*Basis(X,-.31))
		mark(s+axes.z*.081+Y*.382,axes.x*.099,Y*.034,MINT)
	k.use(K.FRAME)
	k.seal()
