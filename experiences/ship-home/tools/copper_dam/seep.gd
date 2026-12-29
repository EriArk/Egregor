# SPDX-License-Identifier: GPL-3.0-or-later
extends "cutter.gd"
## Small gardens wherever the old joints seep. Dry regions crystallise
## at the same sockets, with shorter, faceted growth in place of runners.
const ROOT := Color("274c5500")
const LEAF := Color("41947740")
const TIP := Color("bddd8500")
const PEARL := Color("a3eadc40")
var r := RandomNumberGenerator.new()
var mineral := false

func build(dest: String) -> int:
	for dry in [false,true]:
		mineral = dry
		r.seed = 4791
		# Potted offshoots sit against the two instruments, clear of the
		# pressure tube, rotating wheel, hand and retaining bolts.
		nest(P.GAUGE_BASE+Vector3(-.936,.643,.355),.224)
		nest(P.ENGINE_BASE+Vector3(.937,.643,.344),.205)
		for s: float in [-1.,1.]:
			# Rooted on coping, rather than in the jet.
			for j in 3:
				var lip: Vector2 = P.LIPS[j]
				if s<0. and j==1: continue
				var crest := Vector3(s*3.52,lip.y+.577,lip.x-.115)
				rosette(crest,.49+.21*r.randf())
				if not dry: trail(crest+Z*.19,Y*(-.64-j*.079),.151)
			var shoulder := Vector3(s*8.46,5.37+(.49 if s>0. else 0.),-13.86)
			rosette(shoulder,.93)
			if not dry: trail(shoulder+Z*.125,Y*(-1.62),.246)
			# Small nursery saddled over the exposed return pipes.
			for i in 2:
				var p := Vector3(s*9.04,.98,-.21+3.12*i)
				nest(p,.77-.17*i)
		flush(dest,"calcite" if mineral else "garden")
	return total

func nest(o: Vector3, h: float) -> void:
	rod(o,o+Y*.37*h,h*.388,h*.622,MALACHITE,8)
	coin(o+Y*h*.38,h*.65,h*.104,COPPER,8,Y)
	coin(o+Y*h*.436,h*.57,h*.04,ROOT,8,Y)
	rosette(o+Y*h*.45,h)

func rosette(o: Vector3, h: float) -> void:
	var angle := r.randf_range(0.,TAU)
	for k in 11:
		var d := X.rotated(Y,angle+k*2.4)
		var spread := r.randf_range(.53,.89)
		var reach := d*spread+Y*r.randf_range(.41,1.06)
		if k%2==0: reach.y *= .46
		var base := o+d*(h*.114)-Y*h*.02
		if mineral:
			var tip := base+reach*h*(.62 if k%3 else .87)
			var collar := base.lerp(tip,.79)
			rod(base,collar,h*.10,h*.129,PEARL if k%3==0 else JADE,5,false)
			rod(collar,tip,h*.129,h*.012,BLOOM if k%3==0 else PEARL,5)
		else:
			var v := base+reach*h
			var tip := v-Y*h*r.randf_range(.14,.39)
			blade(base,v,tip,d.cross(Y)*h*.143,TIP if k%4==0 else LEAF)
	if mineral: return
	for k in 3:
		var bend := X.rotated(Y,angle+2.*k)
		var top := o+(bend*.34+Y*(.82+k*.198))*h
		rod(o,top,h*.03,h*.016,LEAF,4,false)
		for j in 5:
			var d := bend.rotated(Y,j*TAU/5.)
			var rim := top+h*(d*.28+Y*.081)
			blade(top,rim,rim+Y*.124*h,d.cross(Y)*h*.097,BLOOM)
		rod(top,top+Y*h*.147,h*.083,h*.053,LAMP,5)

func blade(a: Vector3, bend: Vector3, tip: Vector3, width: Vector3, c: Color) -> void:
	var b := a.lerp(bend,.68)
	var i := pt(a,c.darkened(.54))
	pt(b-width,c)
	pt(b+Y*width.length()*.47,c.lightened(.10))
	pt(b+width,c.darkened(.16))
	pt(tip,c.lightened(.24))
	tri(i,i+1,i+2)
	tri(i,i+2,i+3)
	tri(i+1,i+2,i+4)
	tri(i+2,i+3,i+4)

func trail(o: Vector3, down: Vector3, h: float) -> void:
	var a := o
	for i in 9:
		var t := (i+1)/9.
		var p := o+down*t+(X*sin(5.*t)+Z*1.44)*h*.61
		var d := X*(-1. if i%2 else 1.)
		rod(a,p,h*.13,h*.132,ROOT,4,false)
		blade(p,p+(d+Z*.9)*h,p+(d*1.14+Z*.7-Y*.92)*h,(Y+d*.25)*h*.37,LEAF)
		a = p
