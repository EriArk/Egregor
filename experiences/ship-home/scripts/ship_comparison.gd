# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The yard and a work offer use the same actual fleet limits. Read-only:
## comparing a model never reserves it, changes the hull or claims a sale.
const Fleet=preload("fleet.gd")
const P=preload("world_paper.gd")
const Lang=preload("game_language.gd")
const STATS:=[["user","Passenger seats","seats"],["ore","Ore per deposit","yield_ore"],["cargo","Yard sale limit","lot"],["boost","Acceleration","thrust"],["ship","Turn rate","turn"]]

static func t(words:String) -> String:
 return Lang.t(words,"workrooms")

static func draw(c,first:String,second:String):
 var models:Dictionary=Fleet.MODELS
 c.heading(t("Compare ships"),"tune",P.BLUE,c.OCEAN)
 for i in 2:
  var model:Dictionary=models[[first,second][i]]
  c.centered(1006+i*127,218,model.title,107,18,c.OCEAN if i==0 else P.HEAD)
 for i in STATS.size():
  var stat:Array=STATS[i]
  var y:=249.+i*46
  if i%2==0:c.box(Rect2(780,y-21,401,42),P.PAPER,P.PAPER,13)
  c.S.Icons.draw(c,stat[0],Vector2(801,y),21,P.MUTED)
  P.print_at(c,Vector2(820,y+7),t(stat[1]),154,18,c.INK)
  var before:float=models[first][stat[2]]
  var after:float=models[second][stat[2]]
  for j in 2:
   var num:=before if j==0 else after
   var ink:Color=c.OCEAN if j==0 else P.HEAD if after>=before else c.RUST
   c.centered(1006+j*127,y+7,"%d%%"%roundi(100*num) if i>=3 else str(int(num)),67,19,ink)
  c.S.Icons.draw(c,"next",Vector2(1069,y),19,P.MUTED)
