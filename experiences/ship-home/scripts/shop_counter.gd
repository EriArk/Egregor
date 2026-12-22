# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One logical frame for trade, including the boardwalk office. Keep the
## parent console theme independent. Both game paths scale this canvas to fit.
const CANVAS:=Vector2(1280,720)
const SHELF:=Rect2(67,110,651,516)
const DETAILS:=Rect2(748,110,465,516)
const FRAME:=Rect2(SHELF.position,Vector2(1146,516))
const HEADER:=Rect2(67,22,1146,48)
const FOOTER:=Rect2(67,654,1146,47)
const INSET:=32
const TILE:=Vector2(187,124)
const PITCH:=Vector2(200,135)
const GRID:=Vector2(99,198)
const RING:=4
const BACK:=Rect2(1093,22,120,47)
const WALLET:=Rect2(932,22,149,48)
const ACTION:=Rect2(780,537,401,56)
const Deck=preload("terminal_style.gd")
const COAST=preload("res://assets/pockets/coast.jpg")
const CABIN=preload("res://assets/academy/plates/cabin.jpg")
const CREAM=Color("fffae8")
const PAPER=Color("f4eed6")
const TEXT=Color("354d43")
const HEAD=Color("236559")
const SEA=Color("15816f")
const SOFT=Color("d8efd0")
const SUN=Color("f5ce6c")
static var faces:={}
static var backgrounds:={}

static func face(weight:=900)->FontVariation:
 var locale:=preload("game_language.gd").current()
 var cjk:=locale in ["ja","zh_Hans"]
 var key:=str(weight)+(locale if cjk else "")
 if not faces.has(key):
  var latin:=FontVariation.new()
  var cyrillic:=FontVariation.new()
  latin.base_font=preload("res://assets/pockets/nunito-latin.ttf")
  cyrillic.base_font=preload("res://assets/pockets/nunito-cyrillic.ttf")
  var axis:=TextServerManager.get_primary_interface().name_to_tag("wght")
  for font in [latin,cyrillic]:font.variation_opentype={axis:weight}
  latin.fallbacks=[cyrillic]
  if cjk:
   var fonts:=latin.fallbacks.duplicate()
   fonts.append(preload("game_language.gd").font_for(locale))
   latin.fallbacks=fonts
  faces[key]=latin
 return faces[key]

# Make the soft focus once per plate. No live screen reads or full-frame blur.
static func backdrop(c:Control,cabin:=false):
 if not backgrounds.has(cabin):
  var image:Image=(CABIN if cabin else COAST).get_image()
  image.resize(112,63,Image.INTERPOLATE_TRILINEAR)
  image.resize(448,252,Image.INTERPOLATE_CUBIC)
  backgrounds[cabin]=ImageTexture.create_from_image(image)
 var s:=c.size
 c.draw_texture_rect(backgrounds[cabin],Rect2(-Vector2.ONE*3,s+Vector2.ONE*6),false)
 var levels:=[0.,.18,.58,.8,1.]
 var left:=[Color("0b3531cc"),Color("15433982"),Color("15433972"),Color("15433986"),Color("0c332aec")]
 var right:=[Color("103f3d99"),Color("fff38925"),Color("fff38920"),Color("15433942"),Color("12362be7")]
 for i in range(1,levels.size()):
  var y0:float=s.y*levels[i-1]-(3 if i==1 else 0)
  var y1:float=s.y*levels[i]+(3 if i==levels.size()-1 else 0)
  c.draw_polygon(PackedVector2Array([Vector2(-3,y0),Vector2(s.x+3,y0),Vector2(s.x+3,y1),Vector2(-3,y1)]),
   PackedColorArray([left[i-1],right[i-1],right[i],left[i]]))

static func sheet(warm:=false,pad:=0)->StyleBoxFlat:
 var paper:=Deck.frame(Color("fff7df") if warm else CREAM,Color("fffced"),pad,pad,44,4)
 paper.corner_detail=14
 paper.shadow_color=Color("1b3b3244")
 paper.shadow_size=15
 paper.shadow_offset=Vector2(0,10)
 return paper

static func draw_sheet(c:Control,r:Rect2,warm:=false):
 var base:=Deck.frame(Color("ddcba4"),Color.TRANSPARENT,0,0,44,0)
 base.corner_detail=14
 c.draw_style_box(base,Rect2(r.position+Vector2(0,6),r.size))
 c.draw_style_box(sheet(warm),r)

static func panels(c:Control,continuous:=false):
 if continuous:
  draw_sheet(c,FRAME)
  var x:=(SHELF.end.x+DETAILS.position.x)*.5
  c.draw_dashed_line(Vector2(x,FRAME.position.y+INSET),Vector2(x,FRAME.end.y-INSET),Color("dbd1ae"),2.,5.)
 else:
  draw_sheet(c,SHELF)
  draw_sheet(c,DETAILS,true)

static func badge(c:Control,at:Vector2,key:String):
 var basket:=key=="basket"
 c.draw_set_transform(at,-.15)
 var tile:=Deck.frame(Color("fbd4a4") if basket else SUN,Color.TRANSPARENT,0,0,20,0)
 tile.corner_radius_top_left=16;tile.corner_radius_bottom_right=22
 c.draw_style_box(tile,Rect2(-23,-23,46,46))
 if basket:
  var ink:=Color("9a4336")
  c.draw_polyline(PackedVector2Array([Vector2(-11,-2),Vector2(-8,9),Vector2(8,9),Vector2(11,-2)]),ink,2.5,true)
  c.draw_line(Vector2(-13,-2),Vector2(13,-2),ink,2.5,true)
  c.draw_line(Vector2(-9,3),Vector2(9,3),ink,2,true)
  for d in [-1,1]:
   c.draw_line(Vector2(4*d,-11),Vector2(9*d,-2),ink,2.5,true)
   c.draw_line(Vector2(3*d,-1),Vector2(3*d,9),ink,2,true)
 else:Deck.Icons.draw(c,key,Vector2.ZERO,30,Color("724427"))
 c.draw_set_transform(Vector2.ZERO)

static func cell(c:Control,r:Rect2,selected:bool,active:bool):
 if active:c.draw_style_box(Deck.frame(Color.TRANSPARENT,SEA,0,0,25,3),r.grow(4))
 c.draw_style_box(Deck.frame(SOFT if selected else PAPER,Color("89c5a4") if selected else Color("eae4c7"),0,0,21,2),r)

static func coin(c:Control,at:Vector2,scale:=1.):
 c.draw_set_transform(at,0,Vector2.ONE*scale)
 c.draw_circle(Vector2.ZERO,9,Color("ffde85"),true,-1,true)
 c.draw_circle(Vector2.ZERO,7,Color("b07928"),false,1.5,true)
 c.draw_colored_polygon(PackedVector2Array([Vector2(0,-5),Vector2(2.6,0),Vector2(0,5),Vector2(-2.6,0)]),Color("91501d"))
 c.draw_set_transform(Vector2.ZERO)

static func hint(c:Control,at:Vector2,key:String,words:String,pad:bool)->float:
 var font:=face(800)
 var width:=28. if pad else maxf(36.,font.get_string_size(key,0,-1,16).x+18)
 if pad:Deck.Icons.pad_button(c,key,at+Vector2(14,0),CREAM,TEXT)
 else:
  c.draw_style_box(Deck.frame(CREAM,CREAM,0,0,10,0),Rect2(at-Vector2(0,14),Vector2(width,28)))
  c.draw_string(font,at+Vector2(0,6),key,HORIZONTAL_ALIGNMENT_CENTER,width,16,TEXT)
 c.draw_string(font,at+Vector2(width+10,6),words,0,-1,18,CREAM)
 return at.x+width+font.get_string_size(words,0,-1,18).x+40
