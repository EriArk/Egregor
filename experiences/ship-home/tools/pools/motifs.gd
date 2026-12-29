# SPDX-License-Identifier: GPL-3.0-or-later
extends "forms.gd"
## A strandline in miniature. The marked bases of living fans remain
## clamped to their stones as individual lobes fold, open and sway.

# Fluted bivalve with a cupped face, worn zigzag lip and two hinge wings.
func valve(o: Vector3, r: float, spin: float, c: Color) -> void:
	var root := o-turn(spin)*r*.35
	var pin := mark(root,c.darkened(.35),SHELL)
	for j in 17:
		var t := (j-8)/8.
		var ray := turn(spin+1.286*t)
		var end := r*(1.-.26*t*t)*(.95+.05*float(j%2))
		var raised := float(j%2)*.094
		var shade := c.lerp(pearl,.18+.64*float(j%2))
		var i := mark(root+(ray*.35+Y*(.10+raised))*end,shade,SHELL)
		mark(root+(ray*.79+Y*(.16+raised))*end,shade,SHELL)
		mark(root+(ray+Y*(.27+raised))*end,pearl,SHELL)
		mark(root+(ray*.91+Y*.038)*end,c.darkened(.18),SHELL)
		if j:
			tri(pin,i-4,i)
			quad(i-4,i-3,i+1,i)
			quad(i-3,i-2,i+2,i+1)
			quad(i-2,i-1,i+3,i+2)
	for signum: float in [-1.,1.]:
		chip(root,r*.19,lip,spin+signum*1.19)

# The taper of the coil merges into the rock like a shell impression.
func coil(o: Vector3, r: float, start: float) -> void:
	for j in 33:
		var t := float(j)/32.
		var d := turn(start+TAU*1.76*t)
		var p := o+d*r*(.052+.72*t)
		var w := (.052+.17*t)*r
		var h := w*(1.+.25*float(j%2))
		var i := mark(p-d*w,bed,SHELL)
		mark(p+Y*h,pearl,SHELL)
		mark(p+d*w*.43+Y*h*.82,lip,SHELL)
		mark(p+d*w,dark,SHELL)
		if j:
			for k in 3: quad(i+k-4,i+k-3,i+k+1,i+k)

func cup(o: Vector3, r: float, h: float, c: Color) -> void:
	var heart := mark(o+Y*h*.63,dark)
	for j in 7:
		var u := turn(TAU*j/6.)*r
		var i := mark(o+u,c.darkened(.51))
		mark(o+u*.89+Y*h*.67,c)
		mark(o+u*.98+Y*h,pearl,SHELL)
		mark(o+u*.62+Y*h*.93,c,SHELL)
		mark(o+u*.47+Y*h*.69,dark)
		if j:
			for k in 4: quad(i+k-5,i+k-4,i+k+1,i+k)
			tri(i+4,i-1,heart)

func colony(o: Vector3, size: float, count: int, dye: Color) -> void:
	for j in count:
		var p := o+turn(j*2.40)*size*(.0 if j==0 else 1.47+.23*j)
		var h := size*between(1.23,2.48)
		var r := size*between(.58,.95)
		cup(p,r,h,dye.lerp(lip,between(.0,.58)))
		if j%2==0: shard(p+Y*h*.70,Y*h*.58,r*.49,5,pearl)

func fin(o: Vector3, d: Vector3, h: float, spread: float, curl: float, w: float, c: Color, glow: bool) -> void:
	var width := d.cross(Y)*w
	var a := (d*spread+Y*h)
	var root := o+d*spread*.14
	var middle := o+a*.56+Y*curl
	var i := mark(root,c.darkened(.58),BLADE,.0,o)
	mark(middle-width,c,BLADE,h*.40,o)
	mark(middle+Y*w*.56,c.lightened(.16),BLADE,h*.57,o)
	mark(middle+width,c.darkened(.14),BLADE,h*.40,o)
	mark(o+a,c.lerp(pearl,.31),FLARE if glow else BLADE,h,o)
	tri(i,i+1,i+2)
	tri(i,i+2,i+3)
	tri(i+1,i+2,i+4)
	tri(i+2,i+3,i+4)

func rosette(o: Vector3, r: float, height: float, n: int) -> void:
	var start := between(-1.,1.)
	for i in n:
		var d := turn(start+i*2.4)
		var h := height*between(.57,1.)
		var w := r*between(.127,.207)
		fin(o,d,h,r*between(.66,1.),h*.22,w,leaf,i%2==0)
	for i in 7:
		var d := turn(start+TAU*i/7.)
		fin(o,d,height*.84,r*.59,-height*.11,r*.159,bud,true)

func plume(o: Vector3, h: float, n: int, rush: bool) -> void:
	for j in n:
		var t := j/float(n)
		var d := turn(PI*(t+.80))
		var width := .012 if rush else .025
		var rising := h*between(.59,1.)
		var spread := between(.068,.116) if rush else between(.092,.158)
		fin(o,d,rising,spread,rising*.37,width,leaf.lerp(lip,t*.54),j%4==0)
		if not rush: fin(o,d,rising*.68,spread*.72,-rising*.17,width*.63,bud,true)

func lily(o: Vector3, r: float, bases: int) -> void:
	for k in bases:
		var angle := k*2.36
		var p := o+turn(angle)*.69*r
		var h := r*(.21+.07*k)
		var i := mark(p+Y*h,leaf.darkened(.16),BLADE,h,p)
		for j in 8:
			var d := turn(angle+.37+5.53*j/7.)
			var f := mark(p+d*r*.81+Y*(h+.15*r*float(j%2)),leaf.lerp(pearl,.28),BLADE,h,p)
			if j: tri(i,f-1,f)
		# Each shield stands on a short stem.
		var v := p+Y*h
		var a := mark(p-X*.009,dark)
		mark(p+X*.009,dark)
		mark(v+X*.005,leaf,BLADE,h,p)
		mark(v-X*.005,leaf,BLADE,h,p)
		quad(a,a+1,a+2,a+3)

func glass(o: Vector3, radius: float, h: float, n: int) -> void:
	for j in n:
		var d := turn(TAU*j/n+.42)
		var v := d*h*between(.29,.63)+Y*h*between(.38,.91)
		shard(o+d*.024,v,radius*between(.43,.79),4,leaf if j%3 else bud)
	shard(o,Y*h,radius,5,pearl.lerp(leaf,.45))

# Two tongues of shingle climb into the actual dry bank. Their stones
# and little combs use the same sampled profile as the receding water.
func strandline() -> void:
	for side: float in [-1.,1.]:
		for j in 5:
			var t := j*.25
			var x := side*(1.094-.60*t+between(-.045,.055))
			var z := .598+.294*sin(t*2.65)+between(-.077,.067)
			var p := Vector3(x,0,z)
			var span := between(.072,.115)*(1.28-.74*t)
			var angle := side*between(.26,.91)
			var tone := bed.lerp(lip,between(.03,.78))
			var h := span*between(.29,.54)
			footholds.append(Vector2(p.x,p.z))
			var core := mark(p+h*Y,tone,SHINGLE)
			for k in 6:
				var a := TAU*k*.2
				var d := (turn(angle)*cos(a)+turn(angle+PI*.5)*.67*sin(a))*span
				var i := mark(p+d*.82+Y*h*(.58-.24*cos(a)),tone,SHINGLE)
				mark(p+d-.043*Y,dark,SHINGLE)
				if k:
					tri(core,i-2,i)
					quad(i-2,i-1,i+1,i)
		for j in 4:
			var x := side*between(.496,1.1)
			var p := Vector3(x,-.004,between(.723,1.03))
			var angle := between(-PI,PI)
			var r := between(.034,.084)
			footholds.append(Vector2(p.x,p.z))
			var hinge := mark(p,bed,WRACK)
			for k in 7:
				var d := turn(angle+.37*(k-3))
				var raised := float(k%2)
				var i := mark(p+(d*(1.-raised*.11)+Y*(.27+.19*raised))*r,lip.lerp(pearl,raised),WRACK)
				mark(p+d*.93*r-Y*.017,bed,WRACK)
				if k:
					tri(hinge,i-2,i)
					quad(i-2,i-1,i+1,i)
