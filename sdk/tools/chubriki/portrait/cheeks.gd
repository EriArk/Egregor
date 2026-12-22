# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Loom := preload("loom.gd")

## Common eye line and hat block. Vary the temples, cheek pads and jaw instead
## of stretching the whole head, so frames and headwear keep their fit.
static func mesh(shape: String) -> ArrayMesh:
	var form := Loom.new()
	var wide := 1. if shape=="round" else 0.
	var taper := 1. if shape=="heart" else 0.
	const COLS := 68
	const ROWS := 44
	for j in ROWS+1:
		var phi := lerpf(.001, PI-.001, float(j)/ROWS)
		var v := cos(phi)
		var y := 1.5+146.5*v
		var jaw := smoothstep(0.,-120.,y)
		var width := (158. + 5.*wide - 7.*taper*jaw) * pow(sin(phi),.83-.09*wide+.1*taper)
		width *= 1.-.095*v-.04*v*v
		var depth := 142.*pow(sin(phi), .8-.045*wide)
		for i in COLS:
			var a := wrapf(TAU*i/COLS,-PI,PI)
			# Allocate enough samples to shade the bridge in a side view.
			var t := a*(1.-.66*exp(-a*a*4.))
			var x := width*sin(t)
			var z := depth*cos(t)-2.5*v
			if z>0.:
				# Smooth bridge and a tiny upturned nose. Paint and shade match
				# the surface in local space, including at a profile view.
				var nose := Vector2(x/10.,(y+30.)/10.)
				var apple := Vector2((absf(x)-91.)/42.,(y+51.)/35.)
				z += 8.2*exp(-nose.length_squared()) + 5.*exp(-apple.length_squared())
			form.vertex(Vector3(x,y,z), Color.WHITE, Vector2.ZERO, Vector2.ZERO)
	form.close(COLS, ROWS+1)
	for side: float in [-1.,1.]:
		form.ellipsoid(Vector3(148.*side,-39.,0.), Vector3(12.,22.,16.), Color.WHITE, Vector2.ONE)
	return form.done()
