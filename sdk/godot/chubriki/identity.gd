# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One traveller has one appearance, even across transfers, shifts and saves.
## A field has its own permanent salt. Adding a new field cannot reroll the old ones.
## Never use a translated name, the order of spawning, or the actor's current position.
const SELLA := "orchard/gardener/0"
const NILA := "atoll/Nila"
const FLORIST := "orchard/florist"
const TRAVELLER := "bazaar/Marin"
const SKIN := ["f4b184","eca474","985738","b87652","e1a17f","955738","704538","d28c60"]
const HAIR := ["923d23","683527","502b26","412128","cf6230","73415a","d29852","a02c50","292532","82502b"]
const SILVER := ["f1e0c6","e4ded9","aa9e98","b6a598","ece2d2"]
const FABRIC := ["2d6660","335671","883d4f","bd6637","516d40","5d555f","68628d","a85642"]
const LEATHER := ["723f2c","704130","442933","824733","9b4f34","5a382c"]
const PANTS := ["42465a","344954","634337","3f413a","795344","3b3538"]
const ACCENTS := ["eab654","b04e37","37908a","df8968","78a9a2","b05969"]
const MOODS := ["oval","almond"]
const ROLES := {
 "Chef_Female":"kitchen","Witch":"botany","Wizard":"scholar",
 "OldClassy_Male":"traveller","Kimono_Female":"attendant",
 "Casual_Female":"resident","Casual_Male":"resident"
}

static func _pick(id:String,field:String,parts:Array):
 var index := (id + "/" + field).sha256_text().left(7).hex_to_int()
 return parts[index % parts.size()]

static func _dye(id:String,field:String,swatches:Array) -> Color:
 return Color(_pick(id,field,swatches))

static func _featured(id:String) -> Dictionary:
 match id:
  FLORIST:
   return {"hair":"wave","hat":"straw","face":"soft","skin":Color("f4b184"),"hair_color":Color("b84a23"),
    "freckles":true,"glasses":false,"beard":false,"eyes":"oval","shape":1.07,"coat":"garden",
    "shirt":Color("ffe5c0"),"main":Color("425d34"),"trim":Color("e7be6c"),"pants":Color("466334"),
    "shoe":"garden","leather":Color("4b6135"),"bottom":"socks","prop":"sprout","joy":.83}
  SELLA:
   return {"hair":"quiff","hat":"band","face":"heart","skin":Color("eca474"),"hair_color":Color("b41352"),
    "freckles":true,"glasses":false,"beard":false,"eyes":"almond","shape":.977,"coat":"purser",
    "shirt":Color("fff1db"),"main":Color("ffe9da"),"trim":Color("ba2639"),"pants":Color("f9e0c6"),
    "shoe":"deck","leather":Color("884137"),"bottom":"capri","prop":"ticket","joy":.78}
  NILA:
   # Mother and daughter share their hair colour, eyes and freckles.
   return {"hair":"buns","hair_color":Color("b41352"),"skin":Color("eca474"),"face":"soft",
    "freckles":true,"glasses":false,"beard":false,"eyes":"almond","hat":"band","coat":"smock"}
  TRAVELLER:
   return {"hair":"silver","hat":"top","face":"round","skin":Color("985738"),"hair_color":Color("f1e0c6"),
    "freckles":true,"glasses":true,"beard":true,"eyes":"arc","shape":1.13,"coat":"tweed",
    "shirt":Color("f8dcbd"),"main":Color("9c4f2c"),"trim":Color("69313f"),"pants":Color("693f2d"),
    "shoe":"oxford","leather":Color("5d2e1f"),"bottom":"breeches","prop":"case","joy":.92}
 return {}

static func describe(id:String,model:String,uniform:=Color.TRANSPARENT,role:="") -> Dictionary:
 var seed := id.sha256_text().left(7).hex_to_int()
 var elder:bool= model=="OldClassy_Male" or _pick(id,"senior",[0,0,0,0,0,0,1])==1
 if role.is_empty():role=ROLES.get(model,"resident")
 var hair:String=_pick(id,"hair",["silver","crop","wave"] if elder else ["crop","quiff","wave","buns"])
 var coat:String=_pick(id,"coat",["tweed","purser","smock","garden"])
 var hat:String=_pick(id,"hat",["none","none","straw","band","top"])
 var prop:="none"
 match role:
  "attendant":coat="purser";hat=_pick(id,"attendant_hat",["band","none"])
  "botany","kitchen":coat="garden";hat="band" if role=="kitchen" else "straw"
  "scholar","traveller":
   coat=_pick(id,"vest",["tweed","tweed","smock"])
   hat=_pick(id,"brim",["none","top","top","straw"])
  "fitter":coat="smock";hat=_pick(id,"fitter_hat",["none","band","cap"])
  "courier":coat="smock";hat="band"
 if model in ["Wizard","Witch"]:hat="sage"
 elif role=="kitchen":hat="toque"
 elif role=="attendant" and _pick(id,"cap",[0,0,1])==1:hat="cap"
 # Cargo is reserved for free hands. Special jobs can draw from the same
 # props as the three familiar faces even when their face or coat differs.
 var accent: String=_pick(id,"accessory",["none","none","ribbon","kerchief","pin"])
 if coat=="tweed":accent=_pick(id,"lapel",["none","pin"])
 if coat=="smock" and accent=="pin":accent="none"
 if role=="fitter":accent=_pick(id,"fitter_tools",["lenses","lenses","kerchief"])
 elif role=="courier":accent="kerchief"
 elif role=="kitchen":accent=_pick(id,"kitchen",["ribbon","kerchief"])
 elif role=="botany":prop=_pick(id,"nursery",["sprout","none"])
 elif role=="traveller":prop=_pick(id,"luggage",["case","none","none"])
 elif role=="attendant" and id.begins_with("ferry/"):prop="ticket"
 if id in [SELLA,FLORIST,TRAVELLER]:accent="none"
 var shirt := _dye(id,"shirt",["ffeed9","f7d6b4","f4e9cf","e9dfc9","e8ebe0","f1dfc6"])
 var main := _dye(id,"main",FABRIC) if uniform.a<.1 else uniform
 var palette := {
  "id":id,"seed":seed,"role":role,
  "skin":_dye(id,"skin",SKIN),"hair_color":_dye(id,"mane",SILVER if elder else HAIR),
  "hair":hair,"hat":hat,"beard":elder and hair!="wave" and _pick(id,"beard",[true,true,false]),
  "glasses":_pick(id,"glasses",[true,true,false] if elder else [false,false,false,true]),
  "freckles":_pick(id,"flecks",[false,true,true]),"face":_pick(id,"face",["soft","heart","round"]),
  "eyes":_pick(id,"eyes",MOODS),"iris":_dye(id,"iris",["5f3035","60402b","38453d","43354a"]),
  "shape":_pick(id,"shape",[.90,.96,1.,1.02,1.08,1.13]),"coat":coat,
  "shirt":shirt,"main":main,"trim":_dye(id,"trim",ACCENTS),"pants":_dye(id,"pants",PANTS),
  "shoe":_pick(id,"shoe",["garden","deck","oxford"]),"leather":_dye(id,"leather",LEATHER),
  "bottom":"socks" if coat=="garden" else _pick(id,"bottom",["capri","breeches"]),
  "accessory":accent,"prop":prop,"joy":_pick(id,"joy",[.24,.41,.54,.60,.74])}
 palette.merge(_featured(id),true)
 return palette
