# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## A radial section swept about +Y. Angles start at +Z towards +X.
## The inside of a crescent is a real return, open to the court.
const SKY := Color("4089a2")
const POOL := Color("23babb")
const WING := Color("f9eee1")
const SUN := Color("ffbc56")
const LAGOON := Color("137781")
const PORT := Color("253f59")

# [radius, elevation, colour, finish] around the section from the sole
# outwards. Keep a shared tangent along the full length of the promenade.
func arc(p: Vector3, start: float, sweep: float, steps: int, rows: Array) -> void:
	var rings: Array[Course] = []
	for row: Array in rows:
		var ring := Course.new()
		for j in range(steps+1):
			var bearing := Basis(Y,start+sweep*j/steps)
			ring.points.append(p+bearing.z*float(row[0])+Y*float(row[1]))
			ring.tangent.append(bearing.x)
		rings.append(ring)
	_skin(rings,rows,false,false,2)
	# The sections are convex. Close both ends against the springers.
	for end: int in [0,steps]:
		var o := rings[0].points[end]
		for i in range(2,rings.size()):
			var a := rings[i-1].points[end]
			var b := rings[i].points[end]
			if end==0:
				k.face(o,a,b,b,rows[0][2],rows[0][3])
			else:
				k.face(o,b,a,a,rows[0][2],rows[0][3])

# A contact follows each chord. One large square here would fill the well.
func arc_floor(p: Vector3, start: float, sweep: float, steps: int,
		inner: float, outer: float, height: float) -> void:
	var half := .5*sweep/steps
	for j in steps:
		var bearing := Basis(Y,start+(2*j+1)*half)
		var centre := p+bearing.z*((inner+outer)*.5*cos(half))
		k.solid(centre,Vector3(2.*outer*sin(half),height,(outer-inner)*cos(half)),bearing)

# Thin insets have only a face. Keep the solid return on the surrounding
# shell. A folded jamb still catches light on both sides of its nose.
func inset(p: Vector3, x: Vector3, y: Vector3, dye: Color, finish: int) -> void:
	k.face(p-x-y,p+x-y,p+x+y,p-x+y,dye,finish)

# A long window is fitted to its own reveal. Use complete runs of glass
# in Outline, subdivide their visible face only on the middle sheet.
func panes(centre: Vector3, width: float, height: float, count: int, yaw := 0.,
		hue := SOFT, phase := 0) -> void:
	var axes := Basis(Y,yaw)
	var span := width/count
	k.use(K.CARVING)
	for edge: float in K.SIDES:
		var rail := centre+Y*edge*height*.5
		inset(rail+axes.z*.069,axes.x*(width*.5+.06),Y*.061,BRONZE,K.METAL)
	for i in range(count+1):
		var p := centre+axes.x*(span*i-width*.5)
		var nose := p+axes.z*.106
		var top := Y*(height*.5+.09)
		var right := axes.x*.082-axes.z*.04
		var left := -axes.x*.082-axes.z*.04
		var dye := NICKEL if (i+phase)%4 else WING
		k.face(p+left-top,nose-top,nose+top,p+left+top,dye,K.ENAMEL)
		k.face(nose-top,p+right-top,p+right+top,nose+top,dye,K.ENAMEL)
		if i<count:
			var warm := (i*7+phase)%5 < 3
			var glow := hue if warm else MINT
			inset(p+axes.x*span*.5+Y*height*.248+axes.z*.045,
					axes.x*(span*.5-.048),Y*(.082 if warm else .039),glow,K.LIT)
			k.use(K.INSIDE)
			if warm:
				# A blind is left partly drawn inside the jamb.
				var drop := height*(.31+.073*((i+phase)%4))
				inset(p+axes.x*span*.28+Y*(height-drop)*.5+axes.z*.059,
						axes.x*span*.22,Y*drop*.5,LINEN if i%2 else k.accent,K.CLOTH)
			k.use(K.CARVING)
	k.use(K.FRAME)

# A seat or a map stand pressed into the feet of the hall. Facing +Z.
func settle(p: Vector3, width: float, yaw: float, dye: Color) -> void:
	var axes := Basis(Y,yaw)
	k.use(K.CARVING)
	k.box(p+Y*.222,Vector3(width-.28,.444,.58),JADE,K.ENAMEL,axes)
	k.box(p+Y*.444,Vector3(width,.092,.723),K.HONEY,K.WOOD,axes)
	k.box(p+Y*.696-axes.z*.291,Vector3(width-.076,.561,.14),dye,K.CLOTH,axes*Basis(X,-.076))
	k.solid(p+Y*.393,Vector3(width,.786,.736),axes)
	k.use(K.INSIDE)
	for side: float in K.SIDES:
		var end := p+axes.x*side*(width*.5-.136)
		k.box(end+Y*.509,Vector3(.091,.365,.694),BRONZE,K.METAL,axes)
		k.box(end+Y*.69,Vector3(.131,.051,.726),WALNUT,K.WOOD,axes)
	k.use(K.FRAME)

# Folded fleshy leaves in the built-in balcony beds. The ground-level
# gardens use the city's own trees and grasses, separately.
func leaves(p: Vector3, scale: float, phase: float) -> void:
	k.use(K.INSIDE)
	for i in 9:
		var bearing := Basis(Y,phase+i*2.4)
		var r := scale*(.44+.117*(i%4))
		var end := p+bearing.z*r+Y*scale*(.16+.127*(i%5))
		var ridge := p.lerp(end,.547)+Y*scale*.312
		var w := bearing.x*scale*(.11+.03*(i%4))
		var a := ridge-w-Y*scale*.113
		var b := ridge+w-Y*scale*.113
		var dye := Color("72b94f") if i%2 else Color("37885a")
		k.face(p,a,ridge,ridge,dye,K.LEAF)
		k.face(a,end,ridge,ridge,dye,K.LEAF)
		k.face(p,ridge,b,b,K.APPLE,K.LEAF)
		k.face(ridge,end,b,b,K.MOSS,K.LEAF)
	k.use(K.FRAME)

# Walkable ramp. Rise is measured to the deck top, not the bottom of
# the skin. Both the visible top and the rotated contact land on that top.
func approach(x: float, low: float, high: float, width: float, rise: float,
		standalone := false) -> void:
	var run := low-high
	var slope := Basis(X,atan2(rise,run))
	var mid := Vector3(x,rise*.5,(high+low)*.5)
	var length := Vector2(run,rise).length()
	# The horizontal ends meet a common turning landing and the pavement
	# exactly. Drop the centre of a rotated box along its own normal.
	var h := rise+.16
	k.solid(mid-slope.y*h*.5,Vector3(width,h,length),slope)
	k.box(mid-slope.y*.09,Vector3(width,.18,length),LINEN,K.TILE,slope)
	for side: float in K.SIDES:
		var rim := x+side*width*.5
		var foot := Vector3(rim,-.033,low)
		var ankle := Vector3(rim,-.033,high)
		var upper := Vector3(rim,rise,high)
		k.face(foot,ankle,upper,upper,LAGOON,K.ENAMEL)
		k.box(mid+X*side*(width*.5-.144),Vector3(.101,.023,length),SUN,K.METAL,slope)
	for edge: float in K.SIDES:
		if not standalone and edge<0.:
			continue
		var edge_x := x+edge*width*.5
		k.solid(mid+Vector3(edge*width*.5,.557,0),Vector3(.142,1.197,length),slope)
		k.beam(Vector3(edge_x,1.02,low),Vector3(edge_x,rise+1.02,high),
			.146,.154,WALNUT,K.WOOD,X)
		k.beam(Vector3(edge_x,.209,low),Vector3(edge_x,rise+.209,high),
			.461,.171,TEAL,K.ENAMEL,X)

		k.use(K.CARVING)
		for j in range(9):
			var t := j/8.
			var a := Vector3(edge_x,rise*t,lerpf(low,high,t))
			k.box(a+Y*.531,Vector3(.115,1.063,.115),NICKEL,K.METAL)
			inset(a+Y*.237-X*edge*.093,Z*.072*edge,Y*.037,SOFT,K.LIT)
			if edge>0. and j>0 and j<8:
				inset(a-X*(width*.5)+slope.y*.012,X*(width*.5-.211),-slope.z*.042,PORT,K.TILE)
		k.use(K.FRAME)

func _landing(left: float, right: float, back: float, front: float, height: float) -> void:
	var at := Vector3((left+right)*.5,0.,(back+front)*.5)
	var size := Vector3(right-left,height,front-back)
	k.solid(at+Y*(height*.5),size)
	k.box(at+Y*((height-.121)*.5),size-Y*.121,TEAL,K.ENAMEL)
	k.box(at+Y*(height-.091),Vector3(size.x+.054,.182,size.z),K.HONEY,K.WOOD)
	k.use(K.INSIDE)
	var n := ceili(size.z/.631)
	for j in range(1,n):
		k.box(at+Z*size.z*(float(j)/n-.5)+Y*height,Vector3(size.x,.011,.018),WALNUT)
	k.use(K.FRAME)

func _fence(a: Vector3, b: Vector3) -> void:
	var at := (a+b)*.5
	var width := a.distance_to(b)
	var axes := K.span(a,b,(b-a).normalized().cross(Y))
	k.box(at+Y*.14,Vector3(width,.282,.193),LAGOON,K.ENAMEL,axes)
	k.box(at+Y*.964,Vector3(width,.127,.147),K.HONEY,K.WOOD,axes)
	k.solid(at+Y*.511,Vector3(width,1.023,.169),axes)
	k.use(K.CARVING)
	var steps := ceili(width/1.914)
	k.box(at+Y*.516,Vector3(width,.063,.074),BRONZE,K.METAL,axes)
	for j in range(steps+1):
		var p := a.lerp(b,float(j)/steps)
		k.box(p+Y*.608,Vector3(.126,.808,.145),NICKEL,K.METAL,axes)
	k.use(K.FRAME)

func beacon(p: Vector3, colour: Color) -> void:
	k.drum(p+Y*.14,.336,.28,JADE,K.ENAMEL,.263,8)
	k.drum(p+Y*.414,.237,.347,colour,K.LIT,.174,8)
