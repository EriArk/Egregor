# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Original cabin geometry. Static utensils are merged into the saloon batches.
## Leave the tap, both hotplates and the passenger's ladle sweep clear.
static func mount(a,wall:Node3D):
 var rail:=Color("ad6b4a")
 var steel:=Color("b5cecb")
 var saffron:=Color("d89246")
 var coral:=Color("bb5041")
 for x in [-.75,.75]:
  a.beam(wall,Vector3(x,1.503,-.26),Vector3(x,1.503,-.118),.016,a.BRASS)
 a.beam(wall,Vector3(-.78,1.503,-.118),Vector3(.78,1.503,-.118),.012,a.BRASS)
 # Hanging copper pan, a ladle, slotted turner and whisk.
 for i in 4:
  var x:float=[-.155,.065,.228,.392][i]
  var hanger:=Node3D.new();wall.add_child(hanger);hanger.position=Vector3(x,1.503,-.118)
  hanger.rotation.z=[-.12,.02,-.02,.055][i]
  var hook:Array[Vector3]=[Vector3(0,-.038,-.018),Vector3(0,.022,-.018),Vector3(0,.022,.023),Vector3(0,-.05,.023)]
  a.tube(hanger,hook,.005,a.BRASS)
  a.cylinder(hanger,Vector3(0,-.112,.023),.019 if i==0 else .014,.154,a.WALNUT,.013)
  a.cylinder(hanger,Vector3(0,-.175,.023),.019,.024,a.BRASS)
  a.cylinder(hanger,Vector3(0,-.219,.023),.009,.082,steel)
  if i==0:
   for spec in [[.042,.129,.05,rail],[.072,.132,.012,a.BRASS],[.08,.122,.009,a.TRIM],[.086,.095,.006,a.NIGHT]]:
    var pan=a.cylinder(hanger,Vector3(0,-.357,spec[0]),spec[1],spec[2],spec[3])
    pan.rotation.x=PI/2
   for side in [-1,1]:
    a.cylinder(hanger,Vector3(side*.018,-.263,.091),.007,.01,steel).rotation.x=PI/2
  elif i==1:
   a.cylinder(hanger,Vector3(0,-.311,.026),.036,.054,steel,.062).rotation.x=PI/2
   a.cylinder(hanger,Vector3(0,-.311,.054),.053,.004,a.TRIM).rotation.x=PI/2
  elif i==2:
   a.faceplate(hanger,Vector3(0,-.312,.026),Vector2(.09,.134),.023,steel)
   for j in 3:a.faceplate(hanger,Vector3((j-1)*.022,-.31,.029),Vector2(.01,.081),.005,a.NIGHT)
  else:
   for j in 4:
    var arc:Array[Vector3]=[]
    for k in 17:
     var t:=k*TAU/16.
     arc.append(Vector3(.045*sin(t),-.327+.092*cos(t),0).rotated(Vector3.UP,j*.785)+Vector3(0,0,.023))
    a.tube(hanger,arc,.003,steel)
 # Enamel spice tins have distinct glaze and dotted brass bands.
 a.box(wall,Vector3(-.557,1.288,-.17),Vector3(.458,.025,.176),a.WALNUT)
 for i in 3:
  var p:=Vector3(-.69+.139*i,1.303,-.166)
  a.cylinder(wall,p+Vector3.UP*.061,.057,.122,[saffron,a.ENAMEL,coral][i])
  a.cylinder(wall,p+Vector3.UP*.117,.06,.024,a.BRASS)
  a.cylinder(wall,p+Vector3.UP*.131,.046,.014,a.PAPER)
  a.faceplate(wall,p+Vector3(0,.062,.057),Vector2(.072,.046),.009,a.PAPER)
  for j in i+1:a.cylinder(wall,p+Vector3((j-i*.5)*.016,.062,.061),.005,.006,a.TRIM).rotation.x=PI/2
 # Two stacks of nested soup bowls.
 for j in 2:
  var p:=Vector3(.658,1.46-j*.223,-.15)
  a.box(wall,p-Vector3.UP*.179,Vector3(.32,.022,.21),a.WALNUT)
  for i in 3:
   var at:=p+Vector3.UP*(-.14+i*.031)
   a.cylinder(wall,at,.068,.056,a.PAPER if j else coral,.105)
   a.cylinder(wall,at+Vector3.UP*.027,.106,.008,a.BRASS)
  a.cylinder(wall,p-Vector3.UP*.045,.097,.005,a.ENAMEL)
 var board:=Node3D.new();wall.add_child(board);board.position=Vector3(.06,.922,.347)

 a.box(board,Vector3(0,.019,0),Vector3(.49,.038,.215),a.WOOD)
 for i in 7:a.box(board,Vector3((i-3)*.068,.039,0),Vector3(.067,.006,.211),a.WOOD if i%2 else Color("b5734d"))
 a.cylinder(board,Vector3(.205,.043,-.08),.014,.005,a.TRIM)

static func resting_knife(a,wall:Node3D)->Node3D:
 var steel:=Color("b5cecb")
 var knife:=Node3D.new();wall.add_child(knife);knife.rotation.y=-.24;knife.position=Vector3(.06,.974,.347)
 a.box(knife,Vector3(-.131,0,0),Vector3(.146,.023,.027),a.WALNUT)
 for x in [-.17,-.105]:a.cylinder(knife,Vector3(x,.012,0),.004,.003,a.BRASS)
 a.box(knife,Vector3(-.055,0,0),Vector3(.016,.023,.032),a.BRASS)
 var blade:Array[Vector3]=[Vector3(-.05,0,-.014),Vector3(-.05,0,.038),Vector3(.119,0,.032),Vector3(.184,0,-.014)]
 a.panel(knife,blade,steel)
 return knife
