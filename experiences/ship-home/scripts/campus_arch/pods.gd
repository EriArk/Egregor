# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## Standing positions on the island pavement. The west jambs curve away
## from the crossing. Turn each open side into that approach.
const Cockpit = preload("cockpit.gd")
const STOPS := {
	"flight_pod":Vector3(46.92,6,-36.52),
	"service_pod":Vector3(46.92,6,-44.72)}
const STEP_OUT := 1.18

func build() -> void:
	var studio := k.frame
	var cabin := Cockpit.new()
	cabin.k = k
	for id: String in STOPS:
		var emergency := id=="service_pod"
		var side := 1. if emergency else -1.
		var yaw := -.38 if emergency else PI+.38
		var stop: Vector3 = STOPS[id]
		var entry := X*side*STEP_OUT
		k.place(stop-Basis(Y,yaw)*entry,yaw)
		var glow := AMBER if emergency else MINT
		k.use(K.CARVING)
		_shell(FEED if emergency else LAGOON,glow)
		_threshold(entry,side,glow)
		cabin.fit(side,emergency,glow)
	# Stay in the same seal as the studios. The cradle above still uses
	# the hall's frame, not the last simulator's instrument frame.
	k.frame = studio
	k.use(K.FRAME)

# Pilot looks down -Z. The windscreen is open at the sides, with a rolled
# brow and a separate rear hoop. No transparent sheet across the entrance.
func _shell(dye: Color, glow: Color) -> void:
	form(-Z*.068,DECK,[
		[.563,.978,.362,0.,GASKET,K.METAL],
		[.652,1.061,.433,.083,dye,K.ENAMEL],
		[.646,1.055,.419,.139,BRONZE,K.METAL],
		[.583,1.013,.381,.168,PORT,K.ENAMEL]],2)
	form(-Z*.795,DECK,[
		[.481,.291,.188,.156,JADE,K.ENAMEL],
		[.579,.309,.23,.419,dye,K.ENAMEL],
		[.635,.351,.224,.696,IVORY,K.ENAMEL],
		[.619,.356,.228,.776,WALNUT,K.WOOD],
		[.609,.363,.201,.832,GASKET,K.ENAMEL]],2)
	var centre := -Z*.308
	arc(centre,PI-.934,1.868,10,[
		[.717,.796,BRONZE,K.METAL],[.789,.796,LENS,K.GLASS],
		[.811,1.29,SKY,K.GLASS],[.751,1.54,LENS,K.GLASS],
		[.637,1.761,JADE,K.ENAMEL],[.55,1.741,LENS,K.GLASS]])
	arc(centre,PI-.977,1.954,10,[
		[.505,1.724,glow,K.LIT],[.644,1.723,IVORY,K.ENAMEL],
		[.655,1.809,PEARL,K.ENAMEL],[.492,1.858,dye,K.ENAMEL]])
	form(Y*.13,Basis.IDENTITY,[
		[.489,1.588,.439,.687,BRONZE,K.METAL],
		[.609,1.779,.514,.692,PEARL,K.ENAMEL],
		[.623,1.767,.506,.842,dye,K.ENAMEL],
		[.562,1.711,.454,.94,dye,K.ENAMEL],
		[.474,1.604,.407,.901,JADE,K.ENAMEL]],3,HATCH)
	var brow := Vector3(0,1.806,-.876)
	var crown := Vector3(0,1.852,.81)
	k.beam(brow,crown,.293,.109,dye,K.ENAMEL,Y)
	k.solid((brow+crown)*.5,Vector3(brow.distance_to(crown),.293,.109),K.span(brow,crown,Y))
	for edge: float in K.SIDES:
		var rim := Basis(Y,PI-edge*.934).z
		pipe(PackedVector3Array([centre+rim*.757+Y*.784,centre+rim*.777+Y*1.277,
				centre+rim*.718+Y*1.51,centre+rim*.592+Y*1.766]),.044,IVORY,K.ENAMEL)
		k.beam(Vector3(edge*.55,.323,.68),Vector3(edge*.55,1.286,.68),.046,.035,glow,K.LIT)
	# Split the contact at the open waist, below the two tall end frames.
	k.solid(Vector3(0,.906,-.78),Vector3(1.246,1.812,.65))
	k.solid(Vector3(0,.46,.114),Vector3(1.184,.92,1.138))
	k.solid(Vector3(0,.931,.81),Vector3(1.202,1.862,.258))

# Flush inlay, with two chevrons pointing from the foot mark to the grips.
func _threshold(entry: Vector3, side: float, glow: Color) -> void:
	var out := X*side
	inset(entry+Y*.008,X*.423,-Z*.394,JADE,K.TILE)
	for edge: float in K.SIDES:
		var p := entry+Y*.012+Z*edge*.356
		inset(p,X*.392,-Z*.021,glow,K.LIT)
		for step in 2:
			var tip := entry+Y*.013+out*(step*.271-.244)
			var tail := tip+out*.164+Z*edge*.222
			inset((tip+tail)*.5,(tail-tip)*.5,X*edge*.038,glow,K.LIT)
