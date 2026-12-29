# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One opaque wax material. RGB tints the plant's own dyes, A modulates
## roughness. Left half: cheek. Right quarters: branched and parallel veins.
const SIZE := Vector2(128.,64.)
const SOCKET := Vector2(32.,4.)/SIZE
const EYE := Vector2(32.,60.)/SIZE
const RINGS := [10.,17.,26.,35.,44.,51.,56.,58.]
const MARGIN := Vector2(12.,0.)/SIZE
const PLAIN := Color(1.,1.,1.,.8)


# Fold each half-turn back over the same panel. Both folds land on retained
# meridians, even in the six-sided LOD. Bow the two halves opposite ways so
# marks don't pair up. Follow the rolled lip in ring order, not world height.
static func cheek(row: int, radius: float, turn: float) -> Vector2:
	var x := 1.-4.*absf(turn-.5)
	var y: float = RINGS[row]
	y += (2. if turn < .5 else -2.)*radius*(1.-x*x)
	return Vector2(32.+28.*radius*x,y)/SIZE


static func midrib(t: float, parallel: bool) -> Vector2:
	return Vector2(112. if parallel else 80.,4.+56.*t)/SIZE


# Soft elliptical washes. Coordinates are in texels and include the halo.
static func _dab(sheet: Image, x: float, y: float, w: float, h: float, dye: Color) -> void:
	for j in range(floori(y-h),ceili(y+h)):
		var dy := (j+.5-y)/h
		for i in range(floori(x-w),ceili(x+w)):
			var dx := (i+.5-x)/w
			var weight := 1.-dx*dx-dy*dy
			if weight > 0.:
				sheet.set_pixel(i,j,sheet.get_pixel(i,j).lerp(dye,weight*weight*(3.-2.*weight)))


static func _rind(sheet: Image) -> void:
	# Broad russet islands under the bloom, then small groups of lenticels
	# with a paler lip and a dry centre. Leave the folds quiet.
	var amber := Color(.98,.85,.73,.65)
	var bloom := Color(.88,.93,.99,.93)
	_dab(sheet,20.,23.,12.,14.,amber)
	_dab(sheet,27.,30.,8.,13.,Color(.99,.91,.84,.70))
	_dab(sheet,43.,37.,11.,15.,bloom)
	_dab(sheet,49.,27.,8.,8.,Color(.91,.86,.8,.74))
	_dab(sheet,26.,46.,11.,8.,bloom)
	for spot: Vector3 in [
			Vector3(20.,19.,1.6),Vector3(24.,22.,2.4),Vector3(16.,28.,1.9),
			Vector3(27.,30.,1.4),Vector3(12.,36.,1.7),Vector3(19.,40.,2.1),
			Vector3(22.,44.,1.5),Vector3(29.,47.,1.7),Vector3(34.,39.,2.6),
			Vector3(38.,36.,1.5),Vector3(43.,44.,1.8),Vector3(50.,34.,1.6),
			Vector3(46.,28.,2.3),Vector3(41.,24.,1.5),Vector3(36.,17.,2.)]:
		_dab(sheet,spot.x,spot.y,spot.z*.86,spot.z*.95,Color(.87,.743,.621,.96))
		_dab(sheet,spot.x-.24,spot.y+.415,spot.z*.51,spot.z*.61,Color(1.,.99,.91,.84))


static func _vein(distance: float, rib: float, edge: float) -> Color:
	# A smooth narrow ridge beside a cooler, matte furrow.
	var hollow := 1.-smoothstep(.25,1.95,absf(distance-1.65))
	var ridge := 1.-smoothstep(.15,1.38,absf(distance))
	var blade := Color(.96,.985,.955,.94).lerp(Color(.77,.84,.81,.99),hollow)
	return blade.lerp(Color(1.,1.,.84,.72),maxf(rib,maxf(edge,ridge*.86)))


static func _blades(sheet: Image) -> void:
	for j in 64:
		var t := (j+.5)/64.
		var wave := .52*sin(8.*t+.3)
		for i in 32:
			var x := absf(i-15.5)
			var rib := 1.-smoothstep(.5,2.1-.7*t,x)
			var edge := smoothstep(9.7,12.,x)
			var run := j+.5-x*(.48+.32*t+.02*x)+(1.45 if i < 16 else -1.45)
			var branch := fposmod(run,11.)-5.5
			var flute := x-5.5-wave*(1. if i < 16 else -.7)
			sheet.set_pixel(64+i,j,_vein(branch,rib,edge))
			sheet.set_pixel(96+i,j,_vein(flute,rib,edge))


static func coat(wax: StandardMaterial3D) -> void:
	var sheet := Image.create_empty(int(SIZE.x),int(SIZE.y),false,Image.FORMAT_RGBA8)
	sheet.fill(PLAIN)
	_rind(sheet)
	_blades(sheet)
	if sheet.generate_mipmaps() != OK:
		return
	# Four texels of padding protect the first levels. Fade to the original
	# vertex colours and .51 roughness before tiny mips mix the three crops.
	var pixels := sheet.get_data()
	var plain := pixels.decode_u32(0) # untouched corner, same byte order
	for i in range(sheet.get_mipmap_offset(3),pixels.size(),4):
		pixels.encode_u32(i,plain)
	sheet.set_data(sheet.get_width(),sheet.get_height(),true,Image.FORMAT_RGBA8,pixels)
	var atlas := ImageTexture.create_from_image(sheet)
	if not atlas:
		return
	wax.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wax.texture_repeat = false
	wax.albedo_texture = atlas
	wax.roughness_texture = atlas
	wax.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	wax.roughness = .51/PLAIN.a
