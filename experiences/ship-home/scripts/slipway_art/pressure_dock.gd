# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## A sea terminal and an open fabrication dock. The same press bends the
## canopy of the ferry stop, the ribs of the repair line and house airlocks.
## Everything is measured from the existing dock, scale and crane datums.
const Bench = preload("bench.gd")
const FRONT := Basis(Vector3.UP,PI)
const NIGHT := Color("273f48")
const OXIDE := Color("b85236")
const LAMP := Color("e7c581")
const CLOCK := Vector3(-11.848,0,50.924)

func _stanchion(p: Vector3, h: float, side: float, front: bool) -> void:
	var jaw := p + Y*(h-.21)
	var base := p+Y*.412
	k.pad(p+Y*.207,Vector3(.51,.414,.557),.103,JADE,K.ENAMEL)
	k.box(base+Y*(h-.446)*.5,Vector3(.26,h-.41,.365),GASKET,K.METAL)
	k.solid(p+Y*h*.5,Vector3(.332,h,.402))
	k.box((base+jaw)*.5-Z*.18,Vector3(.30,h-.616,.122),TEAL,K.ENAMEL)
	k.beam(jaw-Y*.96,jaw-X*side*.932,.208,.32,IVORY,K.ENAMEL)
	k.box(jaw+Y*.098,Vector3(.537,.347,.631),JADE,K.ENAMEL)
	k.use(K.CARVING)
	var q := base+X*(side*.144)
	k.rod(q,q+Y*(h-.64),.065,BRONZE,K.METAL,-1.,6)
	for level: float in [.61,h-.532]:
		k.pad(p+Y*level,Vector3(.412,.151,.531),.082,NICKEL,K.METAL)
	if front:
		k.box(p+Vector3(0,1.95,-.251),Vector3(.103,1.21,.029),MINT,K.LIT)
	k.use(K.FRAME)

func canopy(bench: Bench, base: Vector3) -> void:
	k = bench
	k.place(base,PI*.5)
	var lead := Vector3(0,3.694,-.468)
	var aft := Vector3(0,4.951,5.191)
	var centre := (lead+aft)*.5
	var run := lead.distance_to(aft)
	var heading := lead.direction_to(aft)
	var orbit := Basis(X,heading.cross(X),heading)
	var top := orbit.y
	# Continuous insulated underside, a return lip and two serviceable
	# cowls. The middle strip is the plenum, not a second roof.
	plate(centre,Vector3(8.51,run,.311),.536,JADE,K.ENAMEL,orbit*DECK,3)
	k.solid(centre,Vector3(8.346,.306,run-.06),orbit)
	for side: float in K.SIDES:
		for j in 2:
			var post := Vector3(3.696*side,0,.415+j*4.26)
			_stanchion(post,3.756 if j==0 else 4.683,side,j==0)
		var duct := centre+X*(side*2.285)
		plate(duct+top*.176,Vector3(3.886,run-.123,.323),.526,IVORY,K.ENAMEL,orbit*DECK,3)
		plate(duct+top*.338+heading*.32,Vector3(3.385,run-1.106,.125),.314,TEAL,K.ENAMEL,orbit*DECK)
		k.box(duct-top*.161,Vector3(.184,.055,run-.533),GLOW,K.LIT,orbit)
		var lamp := MINT if side<0. else GLOW
		plate(lead+top*.014+X*(side*2.456),Vector3(2.704,.171,.091),.078,lamp,K.LIT,orbit*FRONT)
		var pole := Vector3(side*2.951,4.769,4.713)
		k.rod(pole,pole+Y*2.158,.163,TEAL,K.ENAMEL,.081)
		k.drum(pole+Y*.321,.302,.433,BRONZE,K.METAL,.172)
		k.drum(pole+Y*1.898,.155,.412,NICKEL,K.METAL,.136)
		bench.lantern(pole+Y*2.3,.175,lamp)
		k.solid(pole+Y*1.117,Vector3(.266,2.287,.266))
		k.use(K.CARVING)
		for i in 5:
			var vane := duct+top*.408+heading*(1.529-i*.69)
			k.box(vane,Vector3(2.994,.055,.049),NICKEL,K.METAL,orbit)
		k.rod(pole+Y*1.716,lead+X*(3.71*side)+top*.193,.035,NICKEL,K.METAL)
		k.use(K.FRAME)
	k.box(centre+top*.194,Vector3(.409,.197,run-.133),NIGHT,K.METAL,orbit)
	k.box(centre+top*.296,Vector3(.143,.056,run-.152),BRONZE,K.METAL,orbit)
	# Folded wing symbol on both sides of the arch.
	var nose := lead+Y*.168-Z*.102
	for side: float in K.SIDES:
		var middle := nose+X*(side*.297)+Y*.029
		k.beam(nose-Y*.119,middle,.133,.128,IVORY,K.ENAMEL)
		k.beam(middle,nose+X*(side*.711)+Y*.22,.147,.114,AMBER,K.ENAMEL)
	k.rod(nose-Z*.045,nose-Z*.135,.108,MINT,K.LIT,.095)
	_departures()
	k.place()
	k = null

func _departures() -> void:
	var foot := Vector3(-2.416,0,-.312)
	var dial := foot+Y*1.537
	k.pad(foot+Y*.106,Vector3(.688,.212,.617),.124,JADE,K.ENAMEL)
	k.box(foot+Y*.707,Vector3(.336,1.163,.288),TEAL,K.ENAMEL)
	plate(dial,Vector3(1.063,.914,.261),.212,IVORY,K.ENAMEL,FRONT)
	plate(dial-Z*.146,Vector3(.904,.756,.078),.143,NIGHT,K.GLASS,FRONT)
	k.solid(foot+Y*1.011,Vector3(.737,2.022,.404))
	k.use(K.CARVING)
	var p := dial-Z*.196-X*.116+Y*.008
	k.hoop(p,Z,.264,.028,.019,MINT,K.LIT,16)
	k.beam(p,p+Y*.191,.036,.02,GLOW,K.LIT)
	k.beam(p,p+X*.126-Y*.058,.036,.02,GLOW,K.LIT)
	k.rod(p,p-Z*.019,.039,BRONZE,K.METAL)
	for i in 4:
		k.box(p+X*.411+Y*(.146-i*.093),Vector3(.148,.03,.019),GLOW if i==0 else NICKEL,K.LIT if i==0 else K.ENAMEL)
	k.use(K.FRAME)

# A sectional roof rolls over two transverse pressure rings. The atrium
# between the ribs remains open to the hoist at the eastern end.
func hangar(bench: Bench) -> void:
	k = bench
	k.place()
	var origin := Vector3(-50.47,4.446,42.192)
	# A shallow rounded roof in sections across the dock, three removable
	# ceramic panels and two continuous strips of overhead light.
	var pattern := [
		Vector2(-4.067,.036),Vector2(-3.957,.533),Vector2(-3.466,1.069),
		Vector2(-2.664,1.321),Vector2(-1.812,1.424),Vector2(1.812,1.424),
		Vector2(2.664,1.321),Vector2(3.466,1.069),Vector2(3.957,.533),Vector2(4.067,.036)]
	for i in pattern.size()-1:
		var a: Vector2 = pattern[i]
		var b: Vector2 = pattern[i+1]
		var left := origin+Vector3(a.x,a.y,0)
		var right := origin+Vector3(b.x,b.y,0)
		var axes := K.span(left,right)
		var centre := (left+right)*.5
		var pitch := a.distance_to(b)
		var glass := i==2 or i==6
		var outer := i==0 or i==8
		var colour := LENS if glass else (TEAL if outer else IVORY)
		var finish := K.GLASS if glass else K.ENAMEL
		k.box(centre,Vector3(pitch+.021,.162,10.096),colour,finish,axes)
		k.solid(centre,Vector3(pitch+.036,.171,10.094),axes)
		for dz: float in [-4.881,-1.62,1.622,4.883]:
			var seam := centre+Z*dz
			k.box(seam,Vector3(pitch+.081,.319,.248),JADE,K.ENAMEL,axes)
			if absf(dz) > 4.:
				k.box(seam+Z*signf(dz)*.13,Vector3(pitch+.024,.083,.069),
					AMBER if outer else BRONZE,K.METAL,axes)
		if not glass and not outer:
			continue
		k.use(K.CARVING)
		k.box(centre-axes.y*.091,Vector3(.108,.068,9.144),GLOW if glass else MINT,K.LIT,axes)
		k.use(K.FRAME)
	# The continuous feed and return on the open face carry current from
	# the street under the access hatch over to the carriage bus.
	for side: float in K.SIDES:
		_longeron(origin+X*(side*3.894),side)
	_cooler(origin)
	k = null

func _longeron(p: Vector3, side: float) -> void:
	var out := X*side
	var pipe_axis := p+out*.151-Y*.202
	k.box(p-Y*.111,Vector3(.477,.492,10.32),TEAL,K.ENAMEL)
	k.box(p+out*.212-Y*.269,Vector3(.136,.198,10.291),GASKET,K.METAL)
	k.rod(pipe_axis+out*.147-Z*5.077,pipe_axis+out*.147+Z*5.077,.096,BRONZE,K.METAL)
	for z: float in [-4.166,.168,4.356]:
		var shoulder := p+Z*z
		var a := shoulder-out*.287-Y*.191
		var b := a-out*1.142-Y*.131
		var c := a-Y*1.071
		k.beam(c,b,.19,.327,IVORY,K.ENAMEL)
		var base := a-Y*4.237
		k.rod(base,base+Y*2.718,.179,JADE,K.METAL,.153)
		k.drum(base+Y*.214,.247,.417,NICKEL,K.METAL,.219)
		k.drum(base+Y*.433,.23,.138,OXIDE,K.ENAMEL)
		k.rod(base+Y*2.679,a,.126,NICKEL,K.METAL)
		k.use(K.CARVING)
		k.rod(c-Z*.209,c+Z*.209,.212,BRONZE,K.METAL,.212,10)
		var half := a+out*.188
		pipe(PackedVector3Array([base+out*.204,half-Y*.535,half-Y*.273+out*.045,
			half-Y*.12+out*.157,shoulder+out*.29-Y*.188]),.064,OXIDE,K.ENAMEL)
		k.box(shoulder-Y*.226+out*.182,Vector3(.413,.516,.22),TEAL,K.ENAMEL)
		k.box(shoulder-Y*.107+out*.394,Vector3(.037,.166,.14),MINT,K.LIT)
		k.use(K.FRAME)
	# Thin luminous strip tucked under the main guide, away from the eyes.
	k.box(p-Y*.367,Vector3(.211,.061,8.39),GLOW,K.LIT)

func _cooler(origin: Vector3) -> void:
	var hub := origin+Vector3(0,1.549,-.418)
	k.pad(hub,Vector3(3.24,.323,6.104),.407,JADE,K.ENAMEL)
	k.solid(hub,Vector3(3.144,.369,5.976))
	for side: float in K.SIDES:
		var c := hub+Z*1.346*side+Y*.152
		k.drum(c,.979,.202,GASKET,K.METAL,1.063,12)
		k.hoop(c+Y*.133,Y,.966,.175,.228,NICKEL,K.METAL,16)
		k.drum(c+Y*.199,.298,.152,OXIDE,K.ENAMEL,.231,10)
		k.use(K.CARVING)
		for i in 10:
			var spin := Basis(Y,TAU*i*.1)
			var fin := c+spin*Vector3(.12,.147,.565)
			k.box(fin,Vector3(.191,.068,.713),TEAL,K.ENAMEL,spin*Basis(Z,.315))
		k.hoop(c+Y*.249,Y,.824,.048,.054,MINT,K.LIT,16)
		k.use(K.FRAME)
		plate(hub+X*side*1.194+Y*.18,Vector3(.361,5.418,.211),.164,IVORY,K.ENAMEL,DECK)
