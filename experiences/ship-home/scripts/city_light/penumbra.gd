# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One small linear extinction field in island XZ. The raster only exists
## during a district's assembly step. X and Z increase with pixel column/row.
var area: Rect2
var level: float
var size: Vector2i
var _pitch: Vector2
var _pixels := PackedByteArray()
var marks := 0

func _init(rect: Rect2, datum: float, density := 3.) -> void:
	area = rect
	level = datum
	size = Vector2i((area.size*density).ceil())
	_pitch = area.size/Vector2(size)
	_pixels.resize(size.x*size.y)
	_pixels.fill(0)

func texture() -> ImageTexture:
	var field := Image.create_from_data(size.x,size.y,false,Image.FORMAT_R8,_pixels)
	field.generate_mipmaps()
	return ImageTexture.create_from_image(field)

# A narrow contact and a weaker, wider loss of skylight. A bench, a plinth
# and the foot of a tower should read differently even with the same paint.
func foot(at: Vector2, axis: Vector2, half: Vector2, corner: float, height: float) -> void:
	var mass := minf(1.,height*.17+minf(half.x,half.y)*.14)
	var lip := .54+.47*mass
	var spread := 1.23+2.93*mass
	_stamp(at,axis,half,corner,lip,.34+.047*mass,-.22,spread,.102+.143*mass)

func shelter(at: Vector2, axis: Vector2, half: Vector2, clearance: float, coverage := 1.) -> void:
	var feather := clampf(clearance*.53,1.55,4.8)
	var opacity := clampf(.363-clearance*.023,.127,.278)
	_stamp(at,axis,half,minf(half.x,half.y)*.61,0.,0.,-feather*.57,feather,opacity*coverage)

# A diffuse crown plus three off-centre sprays. No sun direction is baked.
func crown(at: Vector2, height: float, yaw: float, narrow := false) -> void:
	var radius := height*(.27 if narrow else .46)
	var axis := Vector2(cos(yaw),-sin(yaw))
	var reach := radius*.94
	_stamp(at,axis,Vector2.ONE*radius,radius,0.,0.,-radius*.64,reach,.218)
	for i in 3:
		var ray := axis.rotated(i*2.4)
		var half := Vector2(.77-.085*i,.42+.062*i)*radius
		_stamp(at+ray*radius*.81,ray,half,half.y,0.,0.,-radius*.37,reach*.88,.19-.012*i)

# Signed distance to a filleted footprint. Iterate just the affected texels.
# Max avoids dark seams where a single pressing has several walk contacts.
func _stamp(at: Vector2, axis: Vector2, half: Vector2, corner: float, lip: float,
		tight: float, inner: float, reach: float, haze: float) -> void:
	var side := Vector2(-axis.y,axis.x)
	var extent := axis.abs()*half.x+side.abs()*half.y+Vector2.ONE*reach
	var start := ((at-extent-area.position)/_pitch).floor().max(Vector2.ZERO)
	var end := ((at+extent-area.position)/_pitch).ceil().min(Vector2(size))
	if end.x<=start.x or end.y<=start.y:
		return
	marks += 1
	var r := minf(corner,minf(half.x,half.y))
	var core := half-Vector2.ONE*r
	var offset := area.position+(start+Vector2.ONE*.5)*_pitch-at
	var delta := _pitch.x*Vector2(axis.x,side.x)
	for j in range(int(start.y),int(end.y)):
		var p := Vector2(offset.dot(axis),offset.dot(side))
		var index := j*size.x+int(start.x)
		for i in range(int(start.x),int(end.x)):
			var q := p.abs()-core
			var distance := q.max(Vector2.ZERO).length()+minf(maxf(q.x,q.y),0.)-r
			if distance<reach:
				var loss := haze*(1.-smoothstep(inner,reach,distance))
				if tight>0. and distance<lip:
					loss += tight*(1.-smoothstep(-.17,lip,distance))
				_pixels[index] = maxi(_pixels[index],roundi(loss*255.))
			index += 1
			p += delta
		offset.y += _pitch.y
