# SPDX-License-Identifier: GPL-3.0-or-later
extends "cutter.gd"
## Longitudinal coordinates are physical travel, including the curved
## throws. No seams at the transition from a pool to free fall. The return
## current and the forward spill retrace exactly the same profile.
var last := Vector3.INF
var distance := 0.
var slices := 0
var channel := 0

func build(dest: String) -> int:
	begin(0,30)
	row(P.HEAD,2.77,0.,0.)
	for crest: Vector2 in P.LIPS:
		var o := Vector3(0,crest.y,crest.x)
		row(o-Z*1.19,2.92,0.,0.)
		row(o-Z*.72,2.90,.09,0.)
		row(o-Z*.38,2.82,.66,0.)
		row(o-Z*.17,2.79,1.,0.)
		row(o,2.76,.91,.22)
		for j in range(1,10):
			var t := float(j)/10.
			var h := Vector3(0,-P.DROP*t*t,P.THROW*t)
			var comb := .6*(1.-smoothstep(.0,.46,t))-smoothstep(.66,1.,t)
			row(o+h,2.76-.136*sin(PI*t),comb,1.)
		var toe := o+Vector3(0,-P.DROP,P.THROW)
		row(toe,2.76,-1.,.56)
		row(toe+Z*.17,2.85,-.94,.11)
		row(toe+Z*.38,2.92,-.69,0.)
		row(toe+Z*.62,2.95,-.27,0.)
	row(Vector3(0,-.62,-10.68),3.12,-.03,0.)
	row(Vector3(0,-.62,-9.69),4.28,0.,0.)
	row(Vector3(0,-.62,P.TAIL),5.11,0.,0.)
	flush(dest,"cascade")
	for s: float in [-1.,1.]:
		begin(1,12)
		var p := Vector3(P.SPILL*s,3.49,-18.89)
		row(p,.53,.28,0.)
		row(p+Z*.49,.51,.78,0.)
		row(p+Z*.86,.52,.95,.04)
		for j in range(1,9):
			var t := float(j)/8.
			row(p+Vector3(0,-.93*t*t,.86+.72*t),.52-.06*sin(PI*t),.79-1.79*t,1.)
		for j in range(1,17):
			var t := float(j)/16.
			row(last.lerp(Vector3(P.SPILL*s,-.56,-11.33),1./(17.-j)),.68+.07*t,
				-.6*(1.-smoothstep(.0,.22,t))-.92*smoothstep(.89,1.,t),.48)
		row(Vector3(P.SPILL*s,-.61,-11.08),.81,-1.,0.)
		row(Vector3(P.SPILL*s,-.62,-10.69),.94,-.38,0.)
		row(Vector3(P.SPILL*s,-.63,-10.12),1.18,0.,0.)
	flush(dest,"races")
	# Down the witness tube is positive, just like down the great steps.
	begin(2,4)
	for k in 13:
		row(P.STAFF+Vector3(0,.72-k*.12,.019),.144,0.,1.)
	flush(dest,"glass")
	return total

func begin(kind: int, count: int) -> void:
	channel = kind
	last = Vector3.INF
	distance = 0.
	slices = count

func row(o: Vector3, radius: float, comb: float, fall: float) -> void:
	if last.is_finite(): distance += last.distance_to(o)
	var count := slices+3
	for i in count:
		var x := clampf((i-1)*2./slices-1.,-1.,1.)
		# Return the free edges down to the bed so oblique inspection
		# does not reveal an infinitely thin surface.
		var edge := float(i==0 or i==count-1)
		var lip := Vector3(0,-.18,-.12*fall) if channel!=2 else -Z*.035
		var j := pt(o+X*(radius*x)+lip*edge,Color(fall,edge,absf(x),1.))
		uv.append(Vector2(radius*x,distance))
		uv2.append(Vector2(channel,comb))
		if i and distance>0.: face(j-count-1,j-count,j,j-1)
	last = o
