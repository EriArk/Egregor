# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Cut leaves and cupped corollas. A bloom has a local facing, but petals
## and the two-tone centre are solid silhouettes from either side of the bed.
const K = preload("terrace.gd")
const X := Vector3.RIGHT
const UP := Vector3.UP
const Z := Vector3.BACK
const PINE := Color("20644e")
const FERN := Color("4d9b52")
const SAGE := Color("9aca65")
const STRAW := Color("f3cc60")
const STEM := Color("538448")
const SEED := Color("7e3f31")
# Main and companion bloom, throat, leaf, number of lobes, tilt of the rim.
const SPECIES := {
	"reception":[Color("ff614c"),Color("ffbd47"),SEED,FERN,7,.15],
	"clinic":[Color("fffbe3"),Color("82ede5"),Color("ffae3c"),Color("388e78"),6,.35],
	"dorm":[Color("ff7492"),Color("ffce89"),Color("ffb633"),FERN,5,.38],
	"archive":[Color("f6b342"),Color("fff0aa"),SEED,Color("608344"),9,.07],
	"cafe":[Color("ff543e"),Color("ffc543"),Color("6b3725"),FERN,8,.09],
	"academy":[Color("49cfe3"),Color("fff6cb"),Color("ffc347"),Color("298673"),6,.24],
	"lab":[Color("688afa"),Color("a4e9ff"),Color("ffdc5c"),PINE,5,.58],
	"magic":[Color("bc79ff"),Color("fb9fd0"),Color("fff097"),Color("277e71"),6,.73],
	"smith":[Color("ff461f"),Color("ff9b21"),Color("823522"),Color("49775a"),5,.60],
	"council":[Color("ffcd4b"),Color("fff4be"),SEED,Color("27715a"),8,.18]
}

var k: K

func _init(bench: K) -> void:
	k = bench

static func ray(turn: float) -> Vector3:
	return Vector3(cos(turn),0.,sin(turn))

func leaf(start: Vector3, reach: Vector3, width: float, pigment: Color) -> void:
	var side := UP.cross(reach).normalized()*width
	var mid := start+reach*.49+UP*width*.58
	var fold := mid+UP*width*.33
	var tip := start+reach
	k.face(start,fold,mid+side,mid+side,pigment.darkened(.14),K.LEAF)
	k.face(fold,tip,mid+side,mid+side,pigment,K.LEAF)
	k.face(start,mid-side,fold,fold,pigment,K.LEAF)
	k.face(fold,mid-side,tip,tip,pigment.lightened(.13),K.LEAF)

func fan(p: Vector3, length: float, colour: Color, turn: float, n := 7) -> void:
	for j in n:
		var a := turn + j*2.4
		var h := length*(.50+.41*sin(2.36*j+turn))
		var spread := length - .51*h
		leaf(p,ray(a)*spread + UP*h,length*(.13+.048*(j%3)),
			colour.lerp(SAGE,.13*(j%4)))

func grass(p: Vector3, size: float, turn: float, straw := false) -> void:
	for i in 8:
		var a := turn+2.4*i
		var away := ray(a)
		var side := UP.cross(away)*size*.092
		var root := p + away*(size*.10)
		var high := size*(.73+.26*cos(i*3.6+turn))
		var knee := root + (away*.23+UP*.61)*high
		var tip := root + (away*(.43+.18*sin(a))+UP)*high
		var dye := FERN.lerp(SAGE,.27*(i%4))
		if straw:
			dye = dye.lerp(STRAW,.43)
		k.face(root-side,root+side,knee+side*.48,knee-side*.48,dye.darkened(.21),K.LEAF)
		k.face(knee-side*.48,knee+side*.48,tip,tip,dye,K.LEAF)

# Lower, broad bracts and a smaller cluster of buds along a bending spike.
func spike(start: Vector3, size: float, turn: float, colour: Color) -> void:
	var stem := (UP + ray(turn)*.17)*size
	k.rod(start,start+stem,.016*size,STEM,K.LEAF,.009*size,4)
	for i in 8:
		var p := start+stem*(.32+.086*i)
		var side := ray(turn+i*2.4)
		var scale := size*(1.-i*.051)
		var dye := FERN if i<2 else colour.lightened((i-2)*.055)
		leaf(p,(side*(.23 if i<2 else .115)+UP*.15)*scale,.069*scale,dye)

func flower(p: Vector3, scale: float, role: String, turn: float, secondary := false) -> void:
	var dye: Array = SPECIES[role]
	var green: Color = dye[3]
	var stem := (UP*(.42+.07*cos(turn))+X*.058*sin(turn)+Z*.045)*scale
	k.rod(p,p+stem,.019*scale,green,K.LEAF,.012*scale,4)
	for i in 3:
		leaf(p+stem*(.12+.17*i),(ray(turn+2.4*i)*.176+UP*.091)*scale,
			.062*scale,green.lerp(SAGE,.16*i))
	var normal := Vector3(.56*sin(turn),.72+.26*cos(turn),.74).normalized()
	head(p+stem,normal,scale*.219,role,turn,secondary)

func head(p: Vector3, normal: Vector3, radius: float, role: String, turn: float, secondary: bool) -> void:
	var dye: Array = SPECIES[role]
	var colour: Color = dye[int(secondary)]
	var n: int = dye[4]
	var cup: float = dye[5]
	var u := UP.cross(normal).normalized()
	var v := normal.cross(u)
	for j in n:
		var a := turn + TAU*j/n
		var lobe := u*cos(a) + v*sin(a)
		var along := radius*(1.+.072*sin(7.31*j+turn))
		var wide := normal.cross(lobe)*along*(2.25/n)
		var knee := p+(lobe*.63+normal*(cup*.48-.055))*along
		var tip := p+(lobe+normal*(cup+.08*(j%2)))*along
		var heart := colour.lerp(STRAW,.24)
		var rim := colour.lightened(.065+.048*(j%3))
		# Narrow bases overlap the seed head. Alternate folded stars, blunt
		# spoon petals and a pointed, upright calyx by the house's trade.
		k.face(p,knee-wide,knee+wide,knee+wide,heart,K.LEAF)
		if cup > .45:
			k.face(knee-wide,tip,knee+wide,knee+wide,rim,K.LEAF)
		else:
			var shoulder := tip-lobe*radius*.12
			k.face(knee-wide,shoulder-wide*.81,shoulder+wide*.81,knee+wide,colour,K.LEAF)
			k.face(shoulder-wide*.81,tip,shoulder+wide*.81,shoulder+wide*.81,rim,K.LEAF)
	var center := p+normal*radius*.23
	k.rod(p-normal*radius*.063,center,radius*.35,dye[2],K.LEAF,radius*.25,6)
	var pollen := center+normal*radius*.072
	for i in 5:
		var a := TAU*i/5.
		var b := a + TAU/5.
		var left := center+(u*cos(a)+v*sin(a))*radius*.17
		var right := center+(u*cos(b)+v*sin(b))*radius*.17
		k.face(left,right,pollen,pollen,STRAW if i%2 else K.BONE,K.LEAF)

# Asymmetric, faceted foliage masses and fruit. Turn both rings independently
# to break up regular silhouettes. Give the underside a cooler, denser colour.
func lobe(p: Vector3, r: Vector3, colour: Color, turn: float, sides := 7) -> void:
	var peak := p+(UP+ray(turn)*.19)*r
	var foot := p+(-UP+ray(turn+1.1)*.11)*r
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for j in sides:
		var a := turn + TAU*j/sides
		var swell := .91+.12*cos(3.*a+turn)
		low.append(p + (ray(a)*swell-UP*(.29+.12*sin(a*2.)))*r)
		high.append(p + (ray(a+.39)*swell*.88+UP*(.39+.13*cos(a*3.)))*r)
	for j in sides:
		var b := (j+1)%sides
		var tint := colour.darkened(.045*(j%3))
		k.face(foot,low[j],low[b],low[b],tint.darkened(.35),K.LEAF)
		k.face(low[j],high[j],low[b],low[b],tint.darkened(.14),K.LEAF)
		k.face(high[j],high[b],low[b],low[b],tint,K.LEAF)
		k.face(peak,high[b],high[j],high[j],tint.lightened(.14),K.LEAF)
