# SPDX-License-Identifier: GPL-3.0-or-later
extends "../city_gardens/botany_mesh.gd"
## (Girth radius, drop from the stalk socket), heel to shoulder, in radii.
## Both dimples turn back towards the flesh before reaching the poles.
const FORMS := [
	[Vector2(.37,1.62),Vector2(.66,1.52),Vector2(.88,1.22),Vector2(1.,.74),
		Vector2(.97,.34),Vector2(.82,.043),Vector2(.54,-.112),Vector2(.25,-.084)],
	[Vector2(.32,2.70),Vector2(.68,2.59),Vector2(.94,2.29),Vector2(1.,1.89),
		Vector2(.84,1.48),Vector2(.49,.93),Vector2(.31,.36),Vector2(.235,.061)],
	[Vector2(.22,2.28),Vector2(.60,2.09),Vector2(.89,1.68),Vector2(1.,1.09),
		Vector2(.92,.55),Vector2(.66,.14),Vector2(.29,-.036)]]
const EYE := Color("632e29")

func _init(bench: K) -> void:
	super(bench)

static func depth(variety: int) -> float:
	var heel: Vector2 = FORMS[variety][0]
	return heel.y

func twig(root: Vector3, knot: Vector3, scale: float, phase: float) -> void:
	stem(PackedVector3Array([root,knot]),PackedFloat32Array([.018*scale,.015*scale]),
		K.BEAM,3,phase)
	# Only the cut end is exposed. The root is buried in the parent spur.
	var end := k.sheet.vertices.size()-3
	tri(end,end+1,end+2)

func hang(joint: Vector3, socket: Vector3, sun: Vector3, phase: float, radius: float,
		skin: Color, variety: int) -> void:
	var axis := Y.lerp((joint-socket).normalized(),.34).normalized()
	stem(PackedVector3Array([socket-axis*radius*.09,joint]),
		PackedFloat32Array([radius*.074,radius*.087]),K.OAK,3,phase)
	peel(socket,axis,sun,phase,radius,skin,variety,false)

## The heel rests on the local plane through foot. Only picked fruit
## exposes the cut end of the stalk.
func picked(foot: Vector3, sun: Vector3, phase: float, radius: float,
		skin: Color, variety: int) -> void:
	var socket := foot+Y*radius*depth(variety)
	var lean := direction(phase)*radius
	var tip := socket+Y*radius*(.32 if variety==2 else .51)+lean*.19
	stem(PackedVector3Array([socket-Y*radius*.09,socket+Y*radius*.22+lean*.036,tip]),
		PackedFloat32Array([radius*.08,radius*.062,radius*.073]),K.BEAM,4,phase)
	var cut := k.sheet.vertices.size()-4
	tri(cut,cut+1,cut+2)
	tri(cut,cut+2,cut+3)
	peel(socket,Y,sun,phase,radius,skin,variety,true)

func peel(socket: Vector3, axis: Vector3, sun: Vector3, phase: float,
		radius: float, skin: Color, variety: int, close: bool) -> void:
	var front := sun.slide(axis).normalized()
	if front.is_zero_approx():
		front = K.span(Vector3.ZERO,axis).y
	var side := axis.cross(front)
	var bend := side*cos(phase*.7)+front*sin(phase*.7)
	var profile: Array = FORMS[variety]
	# Five apple lobes, or an extra pair of columns around the plum seam.
	var count := 15 if close else 10
	if variety==2:
		count = 18 if close else 12
	var length := depth(variety)
	var eye := socket-axis*radius*(length-(.022 if variety==2 else .134))
	var top := vertex(socket,axis,skin.lerp(K.BEAM,.83))
	var bottom := vertex(eye,-axis,EYE if variety!=2 else Color("351d44"))
	var first := k.sheet.vertices.size()
	for row in profile.size():
		var section: Vector2 = profile[row]
		var t := section.y/length
		var centre := socket-axis*radius*section.y
		if variety==1:
			# The neck bows away from the centre of the heavy cheek.
			centre += bend*radius*.28*sin(PI*clampf(t*1.65,.0,1.))
		for j in count:
			var a := TAU*j/count
			var angle := a+phase
			var width := section.x
			var lift := .0
			var furrow := .0
			if variety==0:
				var flute := cos(5.*a)
				width *= 1.+flute*(.012+.068*pow(absf(2.*t-1.),3.))
				if row<2:
					lift = (1.-flute)*(.055 if row==0 else .027)
				elif row>=5:
					lift = .038*flute
			elif variety==2:
				# Keep two close neighbours on the lips of a wandering suture.
				var step := mini(j,count-j)
				var arc := .22+(TAU-.44)*(step-1)/(count-2) if step>0 else .0
				angle = (arc if j*2<=count else -arc)+.56*sin(phase)+.19*sin(PI*t)
				furrow = 1. if j==0 else .0
				width *= 1.-.104*furrow-.065*sin(arc)*sin(arc)
			var ray := front*cos(angle)+side*sin(angle)
			width *= 1.+.026*sin(2.*angle+phase+1.4*t)+.015*cos(angle-2.*phase)
			var at := centre+(ray*width+axis*lift)*radius
			var light := ray.dot(front)+.24*cos(phase+2.*t)
			var dye := _colour(variety,skin,light,t,angle,phase,furrow)
			vertex(at,ray,dye)
		if row>0:
			stitch(first+(row-1)*count,first+row*count,count)
	var last := first+(profile.size()-1)*count
	for j in count:
		var after := (j+1)%count
		tri(bottom,first+after,first+j)
		tri(top,last+j,last+after)
	_smooth(top,bottom,first,last,count,variety)
	if variety==2:
		return
	for j in 5:
		var angle := phase+(j+.5)*TAU/5.
		var ray := front*cos(angle)+side*sin(angle)
		var wing := axis.cross(ray)*radius*.072
		var tip := eye+(ray*.214-axis*.112)*radius
		k.face(eye-wing,eye+wing,tip,tip,K.BEAM,K.LEAF)

# Bisect unit chords, so the short returns into the eyes have as much
# influence as the long cheeks. Work in sheet space after the local turn.
func _smooth(top: int, bottom: int, first: int, last: int, count: int, variety: int) -> void:
	var points := k.sheet.vertices
	var code := Vector2(K.RIND,.85 if variety==2 else .0)
	for i in range(top,last+count):
		k.sheet.codes[i] = code
		if i<first:
			continue
		var ring := i-(i-first)%count
		var left := ring+(i-ring+count-1)%count
		var right := ring+(i-ring+1)%count
		var below := bottom if ring==first else i-count
		var above := top if ring==last else i+count
		var p := points[i]
		var around := points[left].direction_to(p)+p.direction_to(points[right])
		var up := points[below].direction_to(p)+p.direction_to(points[above])
		k.sheet.normals[i] = around.cross(up).normalized()

static func _colour(variety: int, skin: Color, light: float, t: float,
		angle: float, phase: float, furrow: float) -> Color:
	var wash := smoothstep(-.93,.92,light)
	var streak := sin(4.*angle+phase+1.9*t)*.5+.5
	var dye: Color
	if variety==0:
		var blush := smoothstep(-.56,.71,light+.34*streak-.24*t)
		dye = Color("efa337").lerp(Color("ce1637"),blush)
		dye = dye.lerp(skin,.12+.31*streak).lerp(Color("841934"),.29*t*t)
	elif variety==1:
		var gold := smoothstep(-.65,1.12,light+.46*t-.23*streak)
		dye = Color("92b537").lerp(Color("ffda55"),gold).lerp(skin,.15)
		dye = dye.lerp(Color("dd742a"),.46*wash*smoothstep(.47,.87,t))
	else:
		var wax := smoothstep(.04,1.,.76*wash+.28*streak+.26-.59*t)
		dye = Color("401b58").lerp(Color("bd9fe4"),wax).lerp(skin,.12)
		dye = dye.lerp(Color("32163f"),.56*furrow)
	return dye.darkened(.105*t+.049*(1.-wash))
