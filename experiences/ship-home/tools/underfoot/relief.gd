# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A small, tiling surface study. R cuts the chipped veins, G models
## individual gas pores and B carries fibrous growth or mineral bands.
const SIZE := 192
const GRID := 11

static func make_tile() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 270269
	var centres := PackedVector3Array()
	for i in GRID*GRID:
		centres.append(Vector3(rng.randf_range(.13,.87),rng.randf_range(.13,.87),rng.randf()))
	var image := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var uv := Vector2(x,y)/float(SIZE)
			var warp := sin(TAU*(uv.x*3.+uv.y))+sin(TAU*(uv.x*4.-uv.y*5.))*.47
			var at := uv*GRID+Vector2(warp,sin(TAU*(uv.y*4.-uv.x*2.)))*.102
			var home := Vector2i(at.floor())
			var nearest := INF
			var second := INF
			var phase := .0
			for j in range(home.y-1,home.y+2):
				for i in range(home.x-1,home.x+2):
					var v := centres[posmod(j,GRID)*GRID+posmod(i,GRID)]
					var d := at.distance_to(Vector2(i+v.x,j+v.y))
					if d < nearest:
						second = nearest
						nearest = d
						phase = v.z
					elif d < second:
						second = d
			var seam := second-nearest
			var fracture := smoothstep(-.66,.62,warp+.27)
			var flake := .39+.21*phase-.42*fracture*(1.-smoothstep(.006,.073,seam))
			flake += .29*fracture*(1.-smoothstep(.0,.086,absf(seam-.129)))
			var hole := .5
			if phase > .39:
				var r := nearest/(.098+.155*phase+.024*warp)
				hole -= .49*(1.-smoothstep(.38,1.,r))
				hole += .37*(1.-smoothstep(.0,.32,absf(r-1.16)))
			var axis := (uv.x*2.+uv.y*5.+warp*.068)*TAU
			var band := .5+.17*cos(axis)+.08*sin(3.*axis+.53)+.07*cos(7.*axis)
			band += rng.randf_range(-.092,.092)
			image.set_pixel(x,y,Color(flake,hole,band))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
