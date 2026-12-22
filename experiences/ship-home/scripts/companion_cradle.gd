# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One charging port on the outer starboard end of the workbench.
## The sleep pad is also the navigation reference, even when she is away.
const Cast=preload("res://scripts/companion_cast.gd")
const Anchor:=Vector3(1.246,.804,-1.524)
const Facing:=-.095
const BLUE:=Color("173943")
const SHADOW:=Color("142632")
const COPPER:=Color("c88553")
const EDGE:=Color("f5c88d")
const PORCELAIN:=Color("f9ecd1")
const JADE:=Color("386766")
const SEA:=Color("74e6d5")
var guard:=StaticBody3D.new()
var ring_light:StandardMaterial3D
var key:SpotLight3D
var call_sign:MeshInstance3D
var centre:=Vector3(.0,.163,-.181)

func build():
 name="CompanionCradle"
 position=Anchor;rotation.y=Facing
 var body:=Cast.new();var lit:=Cast.new()
 body.loft([[0,.179,-.35,.0,.0,BLUE],[0,.179,-.326,.225,.232,BLUE],[0,.179,-.282,.276,.3,BLUE],
 [0,.181,-.239,.287,.307,COPPER],[0,.182,-.221,.28,.304,EDGE],
 [0,.181,-.196,.276,.297,PORCELAIN],[0,.181,-.182,.267,.284,PORCELAIN],
 [0,.181,-.183,.243,.261,JADE],[0,.181,-.189,.234,.252,SHADOW],
 [0,.181,-.205,.209,.228,BLUE],[0,.181,-.215,0,0,BLUE]],JADE,36)
 # Rounded saddle wrapped under the existing brass sill. No extra leg
 # in the aisle, and no change to either instrument or its controls.
 for z in [-.15,.009]:
  body.pipe(Vector3(-.518,-.189,z),Vector3(-.068,-.19,z),.042,BLUE,.039)
  body.pipe(Vector3(-.168,-.193,z),Vector3(.07,-.098,z),.052,COPPER,.028)
  body.pipe(Vector3(-.162,-.189,z),Vector3(-.057,-.043,z),.038,BLUE,.034)
 body.pipe(Vector3(0,-.113,-.063),Vector3(0,-.061,-.063),.148,SHADOW,.164,24)
 # Recessed contact bands and a cut at six o'clock for the cradle fork.
 for i in 24:
  var a:=TAU*i/24;var b:=TAU*(i+.922)/24
  if i>=14 and i<=21:continue
  var p:=centre+Vector3(.217*cos(a),.237*sin(a),-.014)
  var q:=centre+Vector3(.217*cos(b),.237*sin(b),-.014)
  lit.pipe(p,p.lerp(q,1.14),.0045,SEA,.0045,6)
 body.loft([[0,-.116,-.036,.121,.146],[0,-.071,-.033,.219,.204,BLUE],
 [0,-.048,-.017,.24,.212,BLUE],[0,-.04,-.017,.244,.216,COPPER],
 [0,-.031,-.017,.242,.216,EDGE],[0,-.017,-.014,.225,.21,PORCELAIN],
 [0,-.012,-.017,.207,.198,SHADOW],[0,-.004,-.018,.193,.181,JADE],[0,0,-.018,0.,0.,JADE]],BLUE,36,Vector3.UP)
 for s in [-1.,1.]:
  body.pipe(Vector3(s*.149,-.109,-.221),Vector3(s*.143,-.055,.093),.032,COPPER,.019)
  body.pipe(Vector3(s*.129,.049,-.22),Vector3(s*.184,-.032,-.037),.023,EDGE,.017)
  body.pipe(Vector3(s*.033,.117,-.221),Vector3(s*.033,.117,-.076),.025,SHADOW,.017)
  body.pipe(Vector3(s*.033,.117,-.094),Vector3(s*.033,.117,-.068),.014,COPPER,.011)
  for j in 3:
   var at:=Vector3(s*.126,-.047,.159)-Vector3(s*.018*j,0,-.008*j)
   body.dome(at,Vector3(.006,.012,.01),BLUE,4,8)
 lit.dome(Vector3(0.,-.052,.196),Vector3(.043,.004,.007),SEA,6,14)
 body.draw_on(self,"Enamel",Cast.lacquer(.19,.338))
 ring_light=Cast.lacquer(.04,.38,.44)
 lit.draw_on(self,"Charge",ring_light)
 key=SpotLight3D.new()
 key.light_color=Color("ffdbb0");key.light_energy=.295
 key.position=Vector3(.044,.422,.27);key.spot_range=.882;key.spot_angle=41.
 key.light_specular=.193;key.shadow_enabled=false
 add_child(key)
 key.look_at(to_global(Vector3(0,.138,.0)))
 # A shallow guard only where the shell actually protrudes from the desk.
 var shape:=CylinderShape3D.new();shape.radius=.208;shape.height=.481
 var collider:=CollisionShape3D.new();collider.shape=shape
 guard.add_child(collider);guard.position=Vector3(0,.116,-.044)
 add_child(guard)

# The headset has no actor to tap. A small, lazily built glass inset on
# the existing charging dock shows which station still takes questions.
func link_active(enabled:bool,lit:bool):
 if enabled and not call_sign:
  var logo:=Cast.new()
  var wire:=Color("76f2ce")
  var rim:=Color("f2b471")
  for s in [-1.,1.]:
   var p:=Vector3(.106*s,.284,-.189)
   var ear:=Vector3(.045*s,.248,-.189)
   var jaw:=Vector3(.111*s,.196,-.189)
   logo.pipe(p,ear,.007,rim,.008,7)
   logo.pipe(p,jaw,.008,rim,.008,7)
   logo.pipe(jaw+Vector3(.011*s,.009,0.),Vector3(.0,.142,-.189),.006,wire,.008,7)
   logo.pipe(ear+Vector3(.0,.008,0.),Vector3(.0,.242,-.189),.006,rim,.006,7)
   logo.pipe(Vector3(.021*s,.249,-.189),Vector3(.039*s,.303,-.189),.009,wire,.004,7)
   logo.dome(Vector3(.053*s,.211,-.189),Vector3(.01,.016,.006),wire,4,7)
   for j in [0,1]:
    var r:float=.146+j*.023
    for k in 6:
     var a:=float(k-3)*.131
     var b:=a+.161
     logo.pipe(Vector3(s*r*cos(a),.209+r*sin(a),-.193),Vector3(s*r*cos(b),.209+r*sin(b),-.193),.0045,wire,.0045,5)
  logo.dome(Vector3(.0,.173,-.189),Vector3(.012,.008,.005),rim,4,7)
  call_sign=logo.draw_on(self,"Headset",Cast.lacquer(.13,.36,.58))
  call_sign.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 if call_sign:
  if call_sign.visible!=enabled:call_sign.visible=enabled
  if enabled and call_sign.material_override.emission_enabled!=lit:call_sign.material_override.emission_enabled=lit

func intensity(working:bool,flare:float):
 key.visible=working
 ring_light.emission_energy_multiplier=.16+flare*.42

# A clip-on support behind the instrument coaming. It folds in with the
# companion, has no hit area and leaves the original console untouched.
static func catch_rail(root:Node3D):
 root.name="NavigatorPerch"
 var body:=Cast.new()
 var rail:=Color("294350")
 body.loft([[0,-.074,0.,.115,.112,SHADOW],[0,-.052,0.,.174,.164,rail],
 [0,-.031,0.,.211,.186,BLUE],[0,-.023,0.,.213,.187,COPPER],
 [0,-.015,0.,.208,.186,EDGE],[0,-.008,0.,.203,.181,rail],
 [0,.0,0.,.176,.158,SHADOW],[0,.0,0.,0.,0.,SHADOW]],BLUE,28,Vector3.UP)
 var rim:=Vector3(.815,.787,-4.43)-root.position
 for s in [1.,-1.]:
  var knee:=Vector3(-.054+s*.06,-.168,.257)
  body.pipe(rim+Vector3.RIGHT*(s*.046),knee,.036,rail)
  body.pipe(knee,Vector3(.055*s,-.056,.026),.033,rail)
  body.dome(knee,Vector3.ONE*.039,COPPER)
 body.draw_on(root,"Starboard",Cast.lacquer(.246,.34))
