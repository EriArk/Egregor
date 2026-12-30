# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lantern Reach, seen from the orchard. All plates use left_page's paper
## coordinates. The journal owns the tilt of the print and its binding tape.
const PAPER=Color("ffedc7")
const LIGHT=Color("fff9dc")
const INK=Color("172e35")
const IRON=Color("32505a")
const PINE=Color("165552")
const JADE=Color("308371")
const MINT=Color("99f5cf")
const HONEY=Color("e69335")
const GOLD=Color("ffc963")
const RUST=Color("ac482c")
const FLARE=Color("f26237")

static func draw(page:CanvasItem,row:Dictionary)->void:
 var ink:=str(row.get("ink","post"))
 var hurt:=ink in ["lost","evac","home","repair"]
 _reach(page,ink)
 if ink=="repair":_gantry(page)
 _drives(page,ink=="line")
 _hull(page,hurt)
 _rack(page,hurt)
 if hurt:_breach(page)
 match ink:
  "lost":_blackout(page)
  "evac":_capsule(page)
  "home":_tow(page)
  "repair":_cradle(page)
 _orchard(page)

# Alternating x,y pairs follow the edge of each block of colour.
static func _points(xy:Array[int],at:Vector2)->PackedVector2Array:
 var path:=PackedVector2Array()
 for i in range(0,xy.size(),2):
  path.append(at+Vector2(xy[i],xy[i+1]))
 return path

static func _cut(p:CanvasItem,c:Color,xy:Array[int],at:=Vector2.ZERO)->void:
 p.draw_colored_polygon(_points(xy,at),c)

static func _stroke(p:CanvasItem,c:Color,width:float,xy:Array[int],at:=Vector2.ZERO)->void:
 p.draw_polyline(_points(xy,at),c,width,true)

static func _reach(p:CanvasItem,ink:String)->void:
 var storm:=ink in ["lost","evac"]
 var sky:=Color("243956") if storm else Color("32747a")
 var haze:=Color("ee9976") if storm else Color("ffd69e")
 p.draw_polygon(_points([10,10,431,10,431,216,10,216],Vector2.ZERO),
  PackedColorArray([sky,sky.lightened(.14),PAPER,haze]))
 p.draw_circle(Vector2(302,77),56,Color("ffe8a02e"))
 p.draw_circle(Vector2(302,77),49,Color("ffa263") if storm else Color("ffda85"))
 _cut(p,Color("fff1bd75"),[388,99,241,63,272,106])
 _cut(p,Color("ffedc790"),[10,83,30,80,43,75,65,74,80,68,117,67,93,72,86,76,143,76,100,81,10,88])
 _cut(p,Color("fff4d58a"),[325,75,370,69,382,61,396,60,411,53,431,52,431,73])
 _cut(p,Color("fff2c5ad"),[10,137,80,133,142,138,74,141,10,144])
 _cut(p,Color("fff4d67d"),[10,201,91,189,122,190,183,179,248,180,289,170,366,172,431,160,431,216,10,216])
 for pos:Vector2 in [Vector2(59,105),Vector2(111,165),Vector2(252,168),Vector2(342,125)]:
  _cut(p,Color("597c7c"),[-29,1,-12,-3,-7,-9,-2,-5,5,-6,10,-2,25,0,13,5,6,15,3,11,-4,22,-12,8],pos)
  _cut(p,Color("95a68a"),[-29,1,-12,-3,-7,-9,-2,-5,5,-6,10,-2,25,0,-9,3],pos)
  _cut(p,Color("597c7c"),[13,11,18,9,14,17],pos)
 _cut(p,Color("fff6dcad"),[49,179,115,174,131,176,217,171,183,177,100,181])
 _cut(p,Color("fffae2b8"),[177,195,263,182,311,183,356,177,333,184,388,184,323,191])
 _beacon(p)
 if ink in ["post","line"]:
  for pos:Vector2 in [Vector2(342,44),Vector2(367,33),Vector2(380,46)]:
   _cut(p,LIGHT,[-10,-3,-3,-2,0,0,4,-4,11,-6,5,-2,0,4,-4,1],pos)

static func _beacon(p:CanvasItem)->void:
 _cut(p,IRON,[342,148,359,144,371,136,408,134,431,140,431,149,420,154,410,168,405,164,389,198,377,173,367,169,362,157])
 _cut(p,JADE,[342,148,359,144,371,136,408,134,431,140,410,147,382,145,363,152])
 _cut(p,INK,[379,153,402,149,395,171,389,198,387,166])
 _cut(p,PINE,[410,135,417,113,425,137,427,123,431,136,431,142,410,140])
 _cut(p,INK,[362,144,362,133,371,126,383,132,383,141])
 _cut(p,HONEY,[358,134,370,124,379,126,375,132])
 p.draw_rect(Rect2(367,135,5,5),GOLD)
 _cut(p,INK,[374,141,380,108,376,105,376,101,401,101,401,106,397,109,404,140])
 _cut(p,PAPER,[378,138,383,109,394,109,399,137])
 _cut(p,RUST,[381,120,395,113,397,121,379,129])
 _stroke(p,INK,2,[389,92,389,78])
 _cut(p,INK,[374,94,389,84,403,94,398,94,398,104,379,104,379,94])
 p.draw_circle(Vector2(388,98),12,Color("ffcb654d"))
 p.draw_rect(Rect2(382,94,13,8),GOLD)
 p.draw_circle(Vector2(388,98),4,LIGHT)
 _cut(p,LIGHT,[355,99,387,96,419,98,389,100])

static func _orchard(p:CanvasItem)->void:
 # Two paper lanterns hang from the same bough at every point in the story.
 _cut(p,INK,[10,10,119,10,93,17,60,18,43,26,22,29,10,41])
 _cut(p,PINE,[10,10,72,10,51,17,40,15,20,26,10,25])
 for pos:Vector2 in [Vector2(32,60),Vector2(82,37)]:
  _stroke(p,INK,2,[int(pos.x),14,int(pos.x),int(pos.y)+20])
  p.draw_circle(pos,16,Color("ffbb4545"))
  _cut(p,INK,[-6,-12,6,-12,6,-9,10,-5,10,5,5,10,5,12,-5,12,-5,10,-10,5,-10,-5,-6,-9],pos)
  _cut(p,HONEY,[-4,-8,4,-8,8,-4,8,4,4,8,-4,8,-8,4,-8,-4],pos)
  _cut(p,LIGHT,[-2,-8,2,-8,4,0,2,8,-2,8,-4,0],pos)
  _cut(p,FLARE,[0,13,3,21,-3,21],pos)
 _cut(p,PINE,[10,161,21,168,35,167,50,186,71,185,104,199,136,202,164,216,10,216])
 _cut(p,INK,[10,133,25,156,48,169,66,194,104,203,126,216,10,216])
 _stroke(p,INK,5,[24,204,51,178,85,169])
 for pos:Vector2 in [Vector2(33,148),Vector2(73,164),Vector2(49,185)]:
  _cut(p,RUST,[-23,2,-13,-6,-2,-11,12,-9,25,0,15,6,-3,7,-14,5],pos)
  _cut(p,HONEY,[-23,2,-13,-6,-2,-11,12,-9,19,-4,2,-5,-10,2],pos)
 _cut(p,INK,[431,180,419,196,398,198,379,209,352,216,431,216])
 _cut(p,JADE,[431,185,425,196,395,210,408,200,422,194])

static func _drives(p:CanvasItem,running:bool)->void:
 for pos:Vector2 in [Vector2(88,116),Vector2(97,139)]:
  if running:
   _cut(p,PINE,[-73,8,-27,-3,5,-10,7,10,-18,12,-37,10,-51,13,-44,8],pos)
   _cut(p,MINT,[-69,8,-26,0,4,-7,4,8,-16,9,-25,7],pos)
   _cut(p,LIGHT,[-42,5,4,-4,4,5],pos)
  _cut(p,INK,[-3,-9,2,-13,37,-17,37,10,3,14,-3,10],pos)
  _cut(p,PINE,[1,-9,35,-13,35,5,2,9],pos)
  _stroke(p,HONEY,3,[9,-11,13,-6,13,6,11,11],pos)
  _stroke(p,IRON,3,[17,-12,21,-7,21,6,19,10],pos)
  _cut(p,INK,[-4,-8,1,-11,6,-7,6,6,1,11,-4,8],pos)
  _cut(p,LIGHT if running else IRON,[-4,-5,0,-8,2,-4,2,5,0,8,-4,6],pos)

static func _hull(p:CanvasItem,hurt:bool)->void:
 # Keels and broad port shoulder. The cream belt separates the decks.
 _cut(p,INK,[122,151,260,139,254,157,143,173,124,168])
 _stroke(p,HONEY,3,[145,169,248,156])
 _cut(p,INK,[104,103,119,88,161,70,194,60,264,52,300,59,316,69,321,81,
  321,116,315,131,298,142,243,155,149,167,124,161,109,148,104,136])
 _cut(p,HONEY,[109,104,121,91,195,63,263,55,298,62,312,69,279,79,208,95,113,112])
 _cut(p,GOLD,[138,87,196,63,262,55,298,62,252,68,204,85])
 _cut(p,PAPER,[110,101,207,89,273,72,313,70,317,78,279,91,213,107,110,119])
 _cut(p,PINE,[108,110,211,98,276,83,284,128,248,149,146,162,126,157,113,145,108,134])
 _cut(p,JADE,[110,113,212,101,208,119,112,131])
 _cut(p,INK,[110,133,211,120,254,136,238,149,148,163,124,157,112,145])
 _cut(p,PAPER,[110,126,213,114,220,124,111,139])
 _cut(p,HONEY,[113,138,213,125,222,138,125,153,115,146])
 _cut(p,RUST,[125,153,225,137,216,146,146,157])
 _cut(p,GOLD,[211,99,274,81,281,127,254,148,213,153,207,138])
 _cut(p,HONEY,[211,122,258,104,273,125,250,147,214,151,210,137])
 _cut(p,RUST,[214,144,258,134,276,122,271,137,244,151,215,154])
 _cut(p,PINE,[209,95,273,79,273,92,211,110])
 for i in 3:
  _cut(p,FLARE,[0,0,6,-2,6,3,0,5],Vector2(236+i*9,92-i*2))
 # A small split-tailed bird stencilled below the navigation lights.
 _cut(p,PINE,[218,131,232,121,221,116,241,117,248,110,259,111,251,115,
  242,125,229,128,218,137,223,130])
 _cut(p,PAPER,[223,121,241,117,235,122])
 for i in 3:
  _cut(p,IRON,[0,0,16,-2,14,3,-2,5],Vector2(152+i*20,149-i*3))
 _bow(p,hurt)

static func _bow(p:CanvasItem,hurt:bool)->void:
 _cut(p,INK,[265,83,274,70,312,66,319,78,321,115,314,131,299,142,271,145,261,134])
 _cut(p,PINE,[269,83,277,72,310,69,316,78,317,115,310,129,296,139,274,141,265,131])
 _cut(p,JADE,[267,118,269,83,279,73,279,110,273,135])
 _cut(p,PAPER,[266,79,275,69,312,66,317,73,279,76,266,84])
 _cut(p,INK,[269,84,278,77,316,74,317,89,279,93,268,98])
 for i in 4:
  var pos:=Vector2(281+i*9,80-i)
  _cut(p,IRON if hurt else JADE,[0,0,7,-1,7,9,0,10],pos)
  _stroke(p,FLARE if hurt else MINT,2,[0,1,7,0],pos)
 _stroke(p,GOLD,2,[268,101,277,97,293,95])
 # Octagonal highlights on the round boarding collar, below the bridge.
 var centre:=Vector2(295,116)
 p.draw_circle(centre,22,INK)
 p.draw_circle(centre,19,HONEY)
 for i in 4:
  var axis:=Vector2.RIGHT.rotated(i*PI*.5)
  p.draw_line(centre+axis*14,centre+axis*19,PAPER,6,true)
 p.draw_circle(centre,14,MINT if hurt else GOLD)
 p.draw_circle(centre,11,INK)
 if not hurt:
  p.draw_circle(centre,8,PINE)
  p.draw_line(Vector2(295,109),Vector2(295,123),PAPER,2)

static func _rack(p:CanvasItem,hurt:bool)->void:
 # Open gallery with four cross-loaded containers and daylight above them.
 _cut(p,INK,[126,84,156,65,245,54,252,67,217,87,128,98])
 _stroke(p,PINE,5,[131,84,131,55,162,37,250,27,250,62])
 _stroke(p,GOLD,2,[133,53,162,36,250,26])
 _stroke(p,INK,5,[216,81,216,45,250,27])
 for i in 4:
  var pos:=Vector2(134+i*20,68-i*2)
  var outer:=i==0 or i==3
  _cut(p,INK,[0,0,28,-17,47,-19,47,0,19,18,0,20],pos)
  _cut(p,GOLD if outer else JADE,[1,1,29,-15,45,-17,18,0],pos)
  _cut(p,HONEY if outer else PINE,[2,3,18,1,18,15,2,17],pos)
  _stroke(p,INK,3,[8,2,36,-16],pos)
  _stroke(p,PAPER,2,[5,5,5,14],pos)
 _cut(p,IRON,[213,59,244,40,244,57,213,77])
 _stroke(p,HONEY,3,[218,60,239,47])
 _stroke(p,INK,6,[130,87,130,54,217,44,217,82])
 _stroke(p,PAPER,3,[130,81,130,57])
 _stroke(p,PAPER,3,[217,47,217,80])
 _stroke(p,GOLD,2,[128,51,216,41,248,25])
 _stroke(p,INK,6,[116,113,209,102])
 _stroke(p,GOLD,2,[116,111,208,100])
 for i in 7:
  if hurt and i in [1,2]:continue
  var pos:=Vector2(110+13*i,81-1.5*i)
  _cut(p,INK,[0,0,12,-1,21,26,9,29],pos)
  _cut(p,PINE,[3,4,10,3,17,24,11,26],pos)
  _cut(p,JADE,[3,4,6,4,12,25,10,25],pos)
  _stroke(p,GOLD,3,[1,1,11,0],pos)

static func _breach(p:CanvasItem)->void:
 _cut(p,INK,[124,117,144,119,151,110,157,119,177,114,171,129,184,137,
  163,139,160,155,151,144,132,150,135,138,121,134,134,129])
 _stroke(p,FLARE,3,[126,118,143,122,151,115,157,123,175,116])
 _stroke(p,RUST,3,[133,148,149,140,158,147,162,137,177,136])
 _stroke(p,IRON,4,[139,126,143,134,154,130,164,133])
 _stroke(p,INK,3,[144,112,131,101,128,87])

static func _blackout(p:CanvasItem)->void:
 # The transmission breaks in the middle of the last wave.
 var source:=Vector2(298,62)
 p.draw_circle(source,4,INK)
 p.draw_circle(source,2,LIGHT)
 for r:int in [13,23]:
  p.draw_arc(source,r,-1.51,-.04,12,INK,4,true)
 p.draw_arc(source,35,-1.51,-1.08,6,INK,4,true)
 p.draw_arc(source,35,-.46,-.04,6,INK,4,true)
 _cut(p,RUST,[344,19,335,33,344,31,322,53,330,38,323,39])
 _cut(p,FLARE,[91,99,137,118,132,86,150,116,183,98,166,124,206,136,
  164,139,176,172,151,149,123,185,135,143,92,150,127,130])
 _cut(p,GOLD,[111,112,142,123,139,105,151,124,174,112,159,128,191,135,
  156,136,165,155,149,141,132,166,142,137,107,145,137,131])
 _cut(p,LIGHT,[126,120,146,128,147,116,153,128,177,134,153,135,141,153,146,135,127,136,142,131])
 for pos:Vector2 in [Vector2(95,91),Vector2(109,158),Vector2(166,177),Vector2(188,112)]:
  _cut(p,GOLD,[-4,0,0,-5,4,0,0,5],pos)

static func _capsule(p:CanvasItem)->void:
 # Ivory pod, paired observation windows and the medic's diamond.
 _stroke(p,LIGHT,3,[266,149,290,161])
 _stroke(p,LIGHT,2,[262,158,285,170])
 _cut(p,INK,[301,153,324,148,332,154,339,191,333,200,309,205,301,199,294,162])
 _cut(p,IRON,[298,163,308,158,315,201,304,197])
 _cut(p,LIGHT,[300,158,324,152,329,156,335,191,331,197,310,201])
 _stroke(p,HONEY,4,[301,161,328,155])
 _stroke(p,HONEY,4,[309,197,334,191])
 for i in 2:
  var pos:=Vector2(305+i*11,165-i*2)
  _cut(p,INK,[0,0,9,-2,11,10,2,12],pos)
  _stroke(p,JADE,3,[2,3,8,2],pos)
 _cut(p,PINE,[313,187,319,177,329,184,323,194])
 _stroke(p,MINT,3,[316,186,325,184])
 _stroke(p,MINT,3,[320,181,322,190])

static func _tow(p:CanvasItem)->void:
 _stroke(p,INK,2,[319,104,365,72,315,124])
 _stroke(p,LIGHT,2,[322,105,365,74])
 _cut(p,MINT,[324,84,356,61,367,74])
 _cut(p,LIGHT,[339,77,357,65,363,71])
 _cut(p,INK,[347,60,367,48,370,36,385,29,399,32,407,30,416,44,414,53,381,79,366,80,355,74])
 _cut(p,RUST,[353,61,390,41,408,36,413,46,376,72,362,74])
 _cut(p,FLARE,[355,61,384,45,404,38,377,59,359,68])
 _cut(p,PAPER,[369,51,373,38,385,33,397,36,380,49])
 _cut(p,INK,[375,40,386,35,393,36,382,43,374,46])
 _stroke(p,GOLD,4,[366,73,377,66,383,57])
 p.draw_circle(Vector2(364,72),6,INK)
 p.draw_circle(Vector2(364,72),3,GOLD)
 _stroke(p,INK,2,[374,35,369,25])
 p.draw_circle(Vector2(369,25),3,FLARE)

static func _gantry(p:CanvasItem)->void:
 for x:int in [58,327]:
  var at:=Vector2(x,22)
  _cut(p,IRON,[0,0,22,0,22,159,0,159],at)
  _stroke(p,INK,5,[1,159,1,0,21,0,21,159],at)
  for i in 5:
   _stroke(p,HONEY,4,[2,0,20,15,2,30],at+Vector2(0,i*30+4))
 _cut(p,INK,[52,16,354,16,354,29,338,29,303,57,292,57,321,29,88,29,58,39,52,29])
 _stroke(p,HONEY,4,[54,20,352,20])
 _stroke(p,IRON,3,[271,28,271,42,278,42,278,28])
 p.draw_rect(Rect2(260,17,29,13),RUST)
 p.draw_rect(Rect2(266,19,18,7),GOLD)
 _cut(p,INK,[266,39,283,39,278,48,271,48])
 _stroke(p,INK,3,[275,46,275,52,280,52,283,49])

static func _cradle(p:CanvasItem)->void:
 _cut(p,INK,[44,178,350,178,370,189,350,196,80,196])
 _stroke(p,HONEY,4,[61,183,353,183])
 for x:int in [110,259]:
  var at:=Vector2(x,178)
  _cut(p,INK,[-10,0,8,-25,40,-25,22,0],at)
  _cut(p,IRON,[-2,0,11,-21,29,-21,16,0],at)
  _stroke(p,GOLD,4,[6,-22,37,-22],at)
 # A replacement plate on the hoist still leaves the torn edge exposed.
 _stroke(p,INK,6,[167,178,167,150])
 _stroke(p,IRON,4,[173,178,173,150])
 _cut(p,INK,[141,136,187,130,191,151,144,158])
 _cut(p,HONEY,[145,139,185,134,187,148,147,154])
 _stroke(p,PAPER,4,[146,140,185,135])
 for i in 3:
  _stroke(p,INK,4,[0,0,-5,8],Vector2(164+i*9,141-i))
 _cut(p,LIGHT,[128,123,142,131,143,115,147,130,157,126,150,135,160,141,146,138,137,148,140,136,122,139,137,133])
