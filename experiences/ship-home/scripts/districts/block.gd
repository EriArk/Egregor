# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/village/atelier.gd"
## One ArtisanVillage for the whole block. Reuse the commissioned joinery,
## collision, sill and depot. The continuous upper deck replaces short bridges.
const Words = preload("res://scripts/game_language.gd")
const Survey = preload("survey.gd")
const Trestles = preload("trestles.gd")
const BOARDS := {"council":"Chart room", "range":"Wool house",
 "exchange":"Parts shop", "loom":"Weavers", "glass":"Glassworks", "coolant":"Cold store"}
var garden:=preload("gardens.gd").new()
var contact_map:=preload("contact.gd").new()
var plan: Survey
var wheel: MeshInstance3D
var folio: MeshInstance3D
var counter: Transform3D
var approach: Vector3

func boardwalk(_vertices:Array) -> void:
 var wood=street.ink.get_shader_parameter("wood")
 street.ink.shader=preload("patina.gdshader")
 street.ink.set_shader_parameter("wood",wood)
 Trestles.new().build(plan,self)
 _model("shelter_"+style,plan.shelter)
 if not plan.title.is_empty():folio=_model("folio",plan.shelter)
 garden.plant(plan,self,contact_map)
 var seat:=plan.shelter.origin
 contact_map.stamp(Vector2(seat.x,seat.z),Vector2(1.09,.34),.54,1.,1)
 var awning:=plan.shelter*Vector3(0.,0.,.24)
 contact_map.stamp(Vector2(awning.x,awning.z),Vector2(1.18,.77),.34,1.,3)
 for fence in plan.fences:
  for p in fence:contact_map.stamp(Vector2(p.x,p.z),Vector2(.06,.06),.26,.43,1)
 for span in plan.spans:
  var deck:=Survey.bounds(span)
  contact_map.stamp(deck.get_center(),deck.size*.5,.68,.75)
 for lot in plan.plots:
  var base:=Survey.walls(lot)
  contact_map.stamp(base.get_center(),base.size*.5,.91)
  contact_map.stamp(base.get_center(),base.size*.5,.95,.94,1)
  contact_map.stamp(base.get_center(),base.size*.5+Vector2(.09,.09),.36,1.,2)

func footbridge(_lane:Vector3,_door:Vector3) -> void:
 # The landing extends to the entire sill, including the dispatch hatch.
 pass

func _model(key:String,frame:Transform3D) -> MeshInstance3D:
 var draw:=MeshInstance3D.new()
 draw.name=key.capitalize()
 draw.mesh=load(Trestles.ASSETS+key+".res")
 draw.material_override=street.ink
 draw.transform=frame
 draw.visibility_range_end=250.
 street.add_child(draw)
 return draw

# These two signs belong to a distant street. Match the actual board
# width, and use the same local typeface and name as the arrival visor.
static func signboard(frame:Transform3D,caption:String,trade:bool,climate_name:=false) -> Label3D:
 var board:=Label3D.new()
 board.font=Words.font_for(Words.current())
 board.text=Words.t(caption,"frontier" if climate_name else "frontier-signs").to_upper()
 board.font_size=51 if trade else 54
 var pixels:=board.font.get_string_size(board.text,HORIZONTAL_ALIGNMENT_LEFT,-1,board.font_size).x
 board.pixel_size=minf(.003,(2.29 if trade else 2.56)/maxf(1.,pixels))
 board.transform=frame
 board.modulate=Color("f9dcaa" if trade else "fff0ce")
 board.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 board.double_sided=false;board.outline_size=0
 board.visibility_range_end=36. if trade else 42.
 return board

func fit_house(frame:Transform3D,lot:Dictionary,kind:String) -> void:
 if kind=="workshop":
  var shell:=_model("mill_"+style,frame)
  shell.set_meta("parcel",lot.id)
  _model("bench_"+plan.craft,frame)
  porch(street,frame*Vector3(-1.219,1.105,1.641),2.5)
  wheel=_model("pinwheel",frame.translated_local(Vector3(0.,3.231,1.614)))
  var label:String=BOARDS.get(plan.craft,WORKS.get(plan.craft,""))
  street.add_child(signboard(frame.translated_local(Vector3(0.,1.723,1.514)),label,true))
  return
 super.fit_house(frame,lot,kind)
 if kind!="depot":return
 var title:String=plan.title if not plan.title.is_empty() else climate.recipe.name
 street.add_child(signboard(sign_frame,title,false,plan.title.is_empty()))
 # The marker on the first rail faces the apron. The matching office
 # seal sits on the crown of its original Village signboard.
 var marks:Array[Transform3D]=[
  Transform3D(Basis(Vector3.UP,-.74),plan.marker+Vector3.UP*1.79),
  sign_frame.translated_local(Vector3(0.,.571,-.057))]
 repeat_model("WindRose",load(Trestles.ASSETS+"waymark.res"),marks,95.)
 var span:Vector2=load(ART+style+"_depot.res").get_meta("span")
 counter=frame.translated_local(Vector3(lot.width*.196,.14,lot.depth*(.5-.47/span.y)))
 approach=frame*Vector3(lot.width*.21,.20,lot.depth*.5+1.21)
