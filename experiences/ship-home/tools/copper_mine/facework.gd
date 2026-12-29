# SPDX-License-Identifier: GPL-3.0-or-later
extends "smith.gd"
## The lode is observed from the dry side of the rail. The riggers' stage
## beyond it keeps the same footprint for either grant of access.

func landing() -> void:
	slab(-Y*.149,Vector3(3.479,.294,2.005),"chestnut",.086)
	for hand: float in HANDS:
		var end := Z*hand*.836
		beam(end-X*1.708-Y*.284,end+X*1.722-Y*.284,.193,.161,"brass")
		for dx: float in HANDS:
			var p := X*dx*1.409+end
			beam(p-Y*6.894,p-Y*.148,.27,.26,"depth")
			beam(p-Y*2.131,p-Y*.286-X*dx*1.788,.131,.144,"elder")
			rod(p,p+Y*.501,.039,"brass",6)
			lamp(p+Y*.484,.079)
	chain(X*1.377-Z*.839+Y*.422,X*1.377+Z*.839+Y*.422,.123,.024,"bronzite")
	# Narrow bridge to the separate service bay, beyond the pilot guard.
	slab(Vector3(.174,-.073,1.214),Vector3(.907,.16,.713),"stone")
	for hand: float in HANDS:
		rod(Vector3(.174+.424*hand,.0,.96),Vector3(.174+.424*hand,-.161,1.678),.042,"brass",6)

func survey() -> void:
	var lens := Vector3(-.765,1.263,.018)
	for i in 3:
		var end := X.rotated(Y,i*TAU/3.)*.563+lens*Vector3(1.,.0,1.)
		rod(end,lens,.039,"brass",7,.065)
		rod(end,end.lerp(lens,.39),.057,"pool",7)
	rod(lens-Y*.087,lens+Y*.226,.159,"bronzite",9)
	# Survey telescope aimed along the uncovered fault, and an illuminated
	# line of cores cut from different depths.
	var pivot := lens+Y*.244
	var aim := Vector3(-.627,-.485,-.656).normalized()
	rod(pivot-aim*.407,pivot+aim*.612,.106,"pearl",9,.231)
	collar(pivot-aim*.34,aim,.113,"brass")
	collar(pivot+aim*.198,aim,.18,"pool")
	collar(pivot+aim*.54,aim,.202)
	rod(pivot+aim*.588,pivot+aim*.644,.193,"cool",9)
	var centre := Vector3(.521,.591,-.095)
	panel(centre,Vector3(.907,1.197,.853),"pool",.063)
	slab(centre+Y*.563,Vector3(1.258,.126,.984),"pearl",.105)
	for i in 4:
		var p := centre+Y*.631+X*(i-1.5)*.266
		rod(p,p+Y*(.531+.079*i),.091,"lump",7)
		rod(p+Y*(.529+.079*i),p+Y*(.641+.079*i),.122,"cool",7)
	panel(centre+Z*.43,Vector3(.734,.511,.067),"depth",.082)
	tide_sign(centre+Z*.478,.385,"cool")
	# Tensioned chalk-white wing over the sample table.
	for dx: float in HANDS:
		var foot := Vector3(dx*1.314,.0,-.609)
		rod(foot,foot+Y*2.945,.057,"steel",6)
		rod(foot+Y*1.993,foot+Y*2.43+Z*1.277,.031,"brass",5)
		lamp(foot+Y*2.922,.117,"cool")
	for j in 7:
		var p := Vector3(-1.196+j*.399,2.577,.073)
		box(p,Vector3(.415,.082,1.678),"pearl" if j%2==0 else "pool",.0,.0,Basis(X,.257))
		rod(p-Y*.223+Z*.786-X*.2,p-Y*.223+Z*.786+X*.2,.041,"cool",6)

func stewards() -> void:
	# Cross-braced amber stop and a small derrick, leaving the seam in view.
	for hand: float in HANDS:
		var p := X*hand*1.324+Z*.614
		slab(p+Y*.084,Vector3(.483,.161,.44),"bronzite")
		rod(p,p+Y*1.484,.087,"honey",6)
		lamp(p+Y*1.394,.16,"lit")
		beam(p+Y*.27,p-X*hand*2.648+Y*.963,.087,.083,"brass")
	beam(Vector3(-1.432,1.106,.661),Vector3(1.432,1.106,.661),.277,.134,"stop")
	var pivot := X*.681-Z*.31
	rod(pivot,pivot+Y*3.71,.211,"sea",9,.162)
	for i in 3: collar(pivot+Y*(.389+i*1.543),Y,.204)
	var tip := pivot+Y*3.654-X*2.169
	beam(pivot+Y*3.277,tip,.207,.174,"chestnut")
	beam(pivot+Y*2.2,tip,.119,.147,"brass")
	wheel_rim(tip+Z*.071,.242,.067,"brass")
	rod(tip-Z*.123,tip+Z*.202,.162,"bronzite",7)
	rod(tip-X*.253,tip-X*.253-Y*1.227,.027,"steel",6)
	var hook := tip-X*.253-Y*1.23
	panel(hook,Vector3(.252,.324,.189),"stop",.078)
	wheel_rim(hook-Y*.241,.129,.051,"brass",12)
	for i in 2:
		var p := X*(-.971+i*.821)-Z*.123
		panel(p+Y*.347,Vector3(.69,.691,.792),"elder",.06)
		for hand: float in HANDS:
			panel(p+X*hand*.18+Y*.349,Vector3(.069,.72,.833),"steel")
