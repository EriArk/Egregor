# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Finish the existing gallery sheet. The gallery owns all stops and hulls.
const K = preload("bay.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const PITCH := 3.99
const DECK := Color("c2b69e")
const FELT := Color("367e80")
const SLATE := Color("39576a")


# A shallow trolley channel from the end of the mat to under the axle.
# Cut the flanks from one row of broad stone slabs. Their outer edges
# finish under the original cloth guides. Gallery._floor flushes them all.
static func track(k: K, line: Vector3, target: Vector3) -> void:
	var start := line+X*1.7
	var length := target.x+.61-start.x
	var pieces := ceili(length/4.4)
	var stride := length/pieces
	var mouth := start+Y*.004
	_strip(k,mouth-Z*.073,mouth+Z*.073,length,Color("676664"),K.CLOTH)
	# Flush end plates cap the slot by the mat and under the target shoe.
	for distance: float in [0.,length-.72]:
		var stop := start+X*distance+Y*.016
		_strip(k,stop-Z*.226,stop+Z*.226,.244,K.PLATE,K.TILE)
	for side: float in K.SIDES:
		var lip := start+Y*.012+Z*.153*side
		var outer := start+Y*.012+Z*1.27*side
		var trim := Color("ad956e") if side < 0. else Color("938674")
		_strip(k,mouth+Z*.073*side,lip,length,trim,K.TILE)
		for j in pieces:
			var offset := X*stride*j
			var tint := DECK.darkened(.036 if j%2 else 0.)
			# The narrow gasket falls below one pixel at the second joint.
			# Keep its wider bronze clip, then just the change of stone.
			var joint := .065 if j == 1 else 0.
			if j == 1:
				_strip(k,lip+offset,outer+offset,joint,Color("958d80"),K.STONE)
			if j == 1 or j == 2:
				var key := lip+offset+Y*.004+X*(joint*.5-.1045)
				_strip(k,key-Z*.048*side,key+Z*.134*side,.209,K.CU,K.TILE)
			offset += X*joint
			_strip(k,lip+offset,outer+offset,stride-joint,tint,K.STONE)


static func _strip(k: K, a: Vector3, b: Vector3, length: float, tint: Color, finish: int) -> void:
	var run := X*length
	if a.z < b.z:
		k.face(a,b,b+run,a+run,tint,finish)
	else:
		k.face(b,a,a+run,b+run,tint,finish)


# Keep the original spine, handrail and upright envelopes. The compressed
# corners seat between the ribs, within the 131 mm inner half of the stop.
static func panels(k: K, wall: Vector3, side: float) -> void:
	k.box(wall+Y*.899,Vector3(32.25,1.798,.179),Color("294452"),K.CLOTH)
	k.box(wall+Y*1.825,Vector3(32.31,.132,.257),K.HONEY,K.METAL)
	for j in 9:
		var p := wall+X*(j-4)*PITCH
		# Reduce contrast from the firing line toward the sand catcher.
		var fade := smoothstep(1.,7.,float(j))
		var rib := K.INK.lerp(SLATE,fade)
		var cap := K.GOLD if j%2 == 0 else K.CU
		k.box(p+Y*.984,Vector3(.196,1.968,.35),rib,K.ENAMEL)
		k.box(p+Y*1.925,Vector3(.276,.155,.36),cap.lerp(K.PLATE,fade),K.METAL)
		# The taller ribs beside the working stations have splayed copper
		# shoes. Their wings return into the backing below the cushion.
		if j > 0 and j <= 4:
			var copper := K.CU.lerp(SLATE,smoothstep(0.,4.,float(j)))
			for end: float in K.SIDES:
				var a := p+X*.097*end-Z*.13*side
				var b := p+X*.417*end-Z*.0895*side
				k.face(a,b,b+Y*.124,a+Y*.304,copper,K.METAL)
		if j < 8:
			_cushion(k,p+X*PITCH*.5,side,fade)


static func _cushion(k: K, p: Vector3, side: float, fade: float) -> void:
	var across := -X*side
	var inward := -Z*side
	var cloth := FELT.lerp(SLATE,fade*.86)
	var hem := K.INDIGO.lerp(SLATE,fade)
	var crown := Color("6da99c").lerp(SLATE,fade*.9)
	var low := p+Y*.404+inward*.126
	var high := p+Y*1.456+inward*.126
	var toe := p+Y*.17+inward*.0895
	var head := p+Y*1.694+inward*.0895
	var half := across*1.638
	k.face(low-half,low+half,high+half,high-half,cloth,K.CLOTH)
	k.face(high-half,high+half,head+half,head-half,crown,K.CLOTH)
	k.face(toe-half,toe+half,low+half,low-half,hem,K.CLOTH)
	for end: float in K.SIDES:
		var edge := across*1.837*end-inward*.0365
		var a := low+half*end
		var b := high+half*end
		var c := high+edge
		var d := low+edge
		k.face(a,d,c,b,cloth.darkened(.16*(1.-fade)),K.CLOTH)
		k.face(b,c,head+half*end,head+half*end,hem,K.TILE)
		k.face(a,toe+half*end,d,d,hem,K.TILE)
