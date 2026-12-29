# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Bake the relief of one soft right boot at 1.5 mm per texel. R/G are
## signed slopes, B the compressed floor, A the displaced outer bead.
const SIZE := Vector2i(152,228)
const STEP := .0015
const TARGET := "res://assets/frontier/prints/pressed.res"


func oval(p: Vector2, centre: Vector2, radius: Vector2) -> float:
	return (((p-centre)/radius).length()-1.)*minf(radius.x,radius.y)


func union(a: float, b: float, width: float) -> float:
	var u := maxf(width-absf(a-b),0.)/width
	return minf(a,b)-u*u*width*.25


func emboss(p: Vector2, fine: float, coarse: float) -> Vector3:
	# The inside toe reaches farther. The sole narrows at the instep and
	# the outside edge stays in contact all the way back to the heel.
	var toe := oval(Vector2(p.x,p.y-.153*p.x),Vector2(-.004,-.061),Vector2(.073,.073))
	var heel := oval(p,Vector2(.006,.076),Vector2(.056,.055))
	var waist := oval(p,Vector2(.016,.009),Vector2(.049,.097))
	var d := union(union(toe,waist,.021),heel,.019)
	d += .0023*coarse+.0013*fine
	var sole := 1.-smoothstep(-.007,.002,d)
	var roll := smoothstep(.002,.048,-d)
	var weight := (.71+.29*roll)*(.94+.06*coarse+.044*fine)
	# Rounded flex channels. Split a few of the lugs to let water escape.
	var y := p.y+.011*cos(31.*(p.x+.018))-.043*p.x
	var groove := minf(absf(y+.095),absf(y+.064))
	groove = minf(groove,absf(y+.031))
	var arch := smoothstep(-.016,.022,p.y)*(1.-smoothstep(.021,.058,p.y))
	var fold := absf(p.y-.083+.18*absf(p.x-.006))
	var seam := absf(p.x+.008-.09*y+.007*sin(68.*y))
	if p.y < -.048 and p.y > -.112:
		groove = minf(groove,seam*.98)
	if p.y > .048:
		groove = minf(fold,absf(p.y-.055+.14*p.x))
	var split := (1.-smoothstep(.0013,.0058,groove)) * smoothstep(.002,.013,-d)
	var inner := 1.-smoothstep(.005,.049,p.x)
	var depth := sole*weight*(1.-.63*split)*(1.-.8*arch*inner)
	# A slight rounding and missing crumbs keep the rim irregular.
	var ridge := exp(-pow((d-.0037)/.0058,2.))*(.81+.16*coarse+.14*fine)
	var fleck := (1.-smoothstep(.009,.024,d))*smoothstep(.004,.008,d)
	ridge += .59*fleck*smoothstep(.34,.71,fine+.33*coarse)
	return Vector3(.0038*ridge-.0084*depth,depth,ridge)


func _initialize() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7612
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.
	var profile := PackedVector3Array()
	for y in SIZE.y:
		for x in SIZE.x:
			var uv := Vector2(x,y)+Vector2.ONE*.5-Vector2(SIZE)*.5
			profile.append(emboss(uv*STEP,noise.get_noise_2dv(uv*.38),noise.get_noise_2dv(uv*.067)))
	var image := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	for y in SIZE.y:
		for x in SIZE.x:
			var n := y*SIZE.x+x
			var g := Vector2.ZERO
			if x>0 and x<SIZE.x-1 and y>0 and y<SIZE.y-1:
				g.x = profile[n-1].x-profile[n+1].x
				g.y = profile[n-SIZE.x].x-profile[n+SIZE.x].x
			g /= sqrt(g.length_squared()+4.*STEP*STEP)
			image.set_pixel(x,y,Color(.5+.5*g.x,.5+.5*g.y,
					clampf(profile[n].y,0.,1.),clampf(profile[n].z,0.,1.)))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = "Pressed sole"
	var error := ResourceSaver.save(texture,TARGET,ResourceSaver.FLAG_COMPRESS)
	print("PRESSED ",SIZE," texels, ",image.get_mipmap_count()," mip levels, result ",error)
	quit(error)
