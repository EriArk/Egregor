# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Survey fixed walking shapes only, in the same local frame as Joinery.
## The north casting includes each original ring. When walking boxes cut
## the corners back, recover the visible outline of the lowest course.
const Field = preload("penumbra.gd")
const Court = preload("../city_north/court.gd")
# Box size -> visible half-width, half-depth and fillet at pavement height.
const SHOES := {
	Vector3(5.817,.506,5.817): Vector3(3.449,3.449,3.449), # Plaza._basin
	Vector3(14.612,.426,5.873): Vector3(8.746,2.798,2.489), # Terrace._pond
	Vector3(9.33,9.4,15.391): Vector3(5.836,8.92,2.999), # Meridian._pier
	Vector3(3.699,7.796,5.584): Vector3(2.353,3.345,.892), # Theatre._library
	Vector3(1.897,8.474,3.079): Vector3(1.038,1.877,.988), # Gallery._portico
	Vector3(7.458,8.426,4.853): Vector3(4.678,2.718,1.643), # Gallery._workshop
	Vector3(3.661,7.622,10.852): Vector3(2.017,5.686,1.73), # Faculty._studios
	Vector3(8.587,1.002,5.643): Vector3(4.36,2.9185,1.033), # Reserve._bank
	Vector3(3.526,1.528,1.335): Vector3(1.8895,.725,.447), # Reserve._console
	Vector3(2.191,.486,2.191): Vector3(1.294,1.294,1.294), # Renewables._heliostat
	Vector3(4.991,3.702,5.008): Vector3(3.188,3.157,2.316), # Renewables._receiver
	Vector3(5.63,3.62,5.63): Vector3(3.131,3.371,3.131) # Renewables._tower
}
# These contacts refine the same walking shapes. Projecting them separately
# produces square ears around the pool and star-shaped turbine foundations.
const SECONDARY := [Vector3(5.817,.507,5.817),Vector3(4.427,.427,4.516),
		Vector3(5.68,3.62,5.68),Vector3(10.94,2.634,12.79)]
const PROMENADE := [&"NearshoreEnergyWalk",&"NearshoreEnergyGroves",
		&"NearshoreEnergyStorage",&"NearshoreEnergyWind",&"NearshoreEnergyHeliostats"]
const EAVES := [&"NearshoreCollegeFaculty",&"NearshoreCollegeMeridian",
		&"NearshoreCollegeGallery",&"NearshoreCollegeTheatre",&"NearshoreForecourt",
		&"NearshoreFramesGallery"]

static func collect(field: Field, district: Node3D) -> void:
	if district.name==&"NearshoreSlipway":
		_read(field,district,district.transform,"Masonry")
		return
	for child in district.get_children():
		var module := child as Node3D
		if not module or module.name==&"NearshoreFormingJig":
			continue
		if district.name==&"TideAndSun" and module.name not in PROMENADE:
			continue
		var frame := district.transform*module.transform
		if module.name==&"AcademyGardens":
			_trees(field,module,frame)
		else:
			_read(field,module,frame,"Joinery")

static func _read(field: Field, module: Node3D, frame: Transform3D, path: NodePath) -> void:
	var body := module.get_node_or_null(path) as StaticBody3D
	if not body or body.collision_layer==0:
		return
	if module.name==&"NearshoreFormingBay":
		_ribs(field,frame)
	var local := frame*body.transform
	for child in body.get_children():
		var node := child as CollisionShape3D
		if not node or node.disabled:
			continue
		var pose := local*node.transform
		if node.shape is BoxShape3D:
			_box(field,module.name,pose,(node.shape as BoxShape3D).size)
		elif node.shape is ConvexPolygonShape3D and pose.basis.y.y>.999:
			_ring(field,pose,(node.shape as ConvexPolygonShape3D).points)

static func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func _box(field: Field, source: StringName, pose: Transform3D, size: Vector3) -> void:
	var at := _xz(pose.origin)
	var axis := _xz(pose.basis.x).normalized()
	var mid := pose.origin.y-field.level
	if source==&"NearshoreEnergyGroves" and is_equal_approx(size.x,.579) and is_equal_approx(size.z,.633):
		# Terrace._palm's inclined trunk ends below the crown. Its centre
		# carries .061 of the lean and the fronds start at .126.
		var height := size.y/.61
		at += _xz(pose.basis.z).normalized()*(.065*height)
		field.crown(at,height,atan2(-axis.y,axis.x))
		return
	if size in SECONDARY:
		return
	if source in [&"NearshoreOrchard",&"NearshoreNursery"] and is_equal_approx(size.y,.22) and mid>4.:
		# The pitched panes have a real ridge vent. Follow each strip,
		# including the two shorter ones on either side of that opening.
		var strip := _xz(pose.basis.x).length()*size.x
		field.shelter(at,axis,Vector2(strip,size.z)*.5,mid,.72)
		return
	if pose.basis.y.y<.999:
		# The terminal canopy is pitched. Keep its horizontal projection.
		if source==&"NearshoreSlipway" and pose.basis.y.y>.93 and size.y<.4 and mid>3. and mid<6.:
			var plan := Vector2(size.x*_xz(pose.basis.x).length(),size.z*_xz(pose.basis.z).length())
			if plan.y>4.:
				field.shelter(at,axis,plan*.5,mid-size.y*.5)
		return
	var bottom := mid-size.y*.5
	var top := mid+size.y*.5
	if top<.14 or bottom<-.35 or bottom>9.:
		return
	var half := _xz(size)*.5
	if bottom>.10:
		if source in EAVES and bottom>=3. and minf(size.x,size.z)>2.:
			# Includes the nine chords of the reading room over the garden.
			field.shelter(at,axis,half,bottom)
		elif source==&"NearshoreSlipway" and bottom>3. and size.y<.4 and size.z>4.:
			field.shelter(at,axis,half,bottom)
		elif absf(bottom-.48)<.015 and is_equal_approx(size.x/size.y,.13/.58) and is_equal_approx(size.x,size.z):
			# North.Fabric.tree, including two under each winter garden.
			var yaw := atan2(-axis.y,axis.x)
			for row: Array in Court.ARBOURS:
				if at.is_equal_approx(Vector2(row[0],row[1])):
					yaw = row[5]
					break
			field.crown(at,size.y/.58,yaw)
		return
	var corner := minf(.36,minf(half.x,half.y)*.5)
	if SHOES.has(size):
		var shoe: Vector3 = SHOES[size]
		half = Vector2(shoe.x,shoe.y)
		corner = shoe.z
	elif source==&"NearshoreCollegePlaza" and is_equal_approx(size.y,.26):
		# Plaza._planting soil fits *inside* the copper sill.
		half += Vector2(.422,.422)
		corner = .692
	elif source==&"NearshoreEnergyGroves" and is_equal_approx(size.y,.378):
		half += Vector2(.0635,.0635)
		corner = .971
	elif source==&"NearshoreSlipway" and is_equal_approx(size.x,.332):
		half = Vector2(.255,.2785)
		corner = .103
	field.foot(at,axis,half,corner,top)

# Ground ring only, never the shoulders, decks and roof above it. Opposing
# cheeks of a through hall stay separate. The small ceiling shadow can cross.
static func _ring(field: Field, pose: Transform3D, points: PackedVector3Array) -> void:
	var low := INF
	var high := -INF
	for p in points:
		low = minf(low,p.y)
		high = maxf(high,p.y)
	var bottom := pose.origin.y+low-field.level
	var top := pose.origin.y+high-field.level
	var soffit := absf(bottom-7.26)<.01 and high-low<.65
	if top<.14 or bottom<-.35 or (bottom>.1 and not soffit):
		return
	var first := Vector2(INF,INF)
	var last := -first
	for p in points:
		if p.y<=low+.005:
			first = first.min(_xz(p))
			last = last.max(_xz(p))
	var half := (last-first)*.5
	if minf(half.x,half.y)<.04:
		return
	var centre := (first+last)*.5
	var at := _xz(pose*Vector3(centre.x,low,centre.y))
	var axis := _xz(pose.basis.x).normalized()
	if soffit:
		field.shelter(at,axis,half,bottom)
		return
	# Recover the corner radius from the diagonal cut of the rounded ring.
	var bevel := INF
	for p in points:
		if p.y<=low+.005:
			var gap := half-(_xz(p)-centre).abs()
			bevel = minf(bevel,gap.x+gap.y)
	field.foot(at,axis,half,maxf(0.,bevel)/(2.-sqrt(2.)),top)

static func _trees(field: Field, garden: Node3D, frame: Transform3D) -> void:
	var body := garden.get_node_or_null("TreeAndBedContacts") as StaticBody3D
	if not body:
		return
	var index := 0
	var centre_x := 0.
	for child in body.get_children():
		var node := child as CollisionShape3D
		if not node or node.disabled or not (node.shape is CylinderShape3D):
			continue
		# Plantings.tree keeps a wider collision radius on the short fork.
		var trunk := node.shape as CylinderShape3D
		var spire := (trunk.height-.16)>trunk.radius*12.
		var height := (trunk.height-.16)/(.64 if spire else .395)
		var p := frame*body.transform*node.position
		if not spire:
			centre_x = p.x
		field.crown(_xz(p),height,signf(p.x-centre_x) if spire else index*2.38,spire)
		index += 1

# Fabrication._factory has a high collision shell. The six pairs of external
# ribs and the panels at the avenue actually touch the paving below it.
static func _ribs(field: Field, frame: Transform3D) -> void:
	var axis := _xz(frame.basis.x)
	for i in 6:
		var p := Vector3(0,0,-6.-9.26*i)
		for side: float in [-1.,1.]:
			var at := frame*(p+Vector3(side*6.946,0,0))
			field.foot(_xz(at),axis,Vector2(.4685,.59),.045,15.333)
		var face := frame*(p+Vector3(7.286,0,-4.55))
		field.foot(_xz(face),axis,Vector2(.382,3.9665),.045,8.84)
