# SPDX-License-Identifier: GPL-3.0-or-later
extends "shop_counter.gd"
## The public concourse and its job counter share the shop's safe area.
## All colour and type choices here are local to these two desks.
const DARK:=Color("223e36")
const MUTED:=Color("51665a")
const RULE:=Color("d9cfaa")
const PEACH:=Color("ffd6b6")
const BLUE:=Color("bfdfef")
const LILAC:=Color("e1d5f6")

static func print_at(c:Control,at:Vector2,words:String,width:float,px:int,tone:=TEXT,align:=HORIZONTAL_ALIGNMENT_LEFT,weight:=900):
 var font:=face(weight)
 while px>14 and font.get_string_size(words,0,-1,px).x>width:px-=1
 c.draw_string(font,at,words,align,width,px,tone)

static func lines(c:Control,r:Rect2,words:String,px:int,tone:=TEXT,weight:=800,align:=HORIZONTAL_ALIGNMENT_LEFT):
 var font:=face(weight)
 while px>14 and font.get_multiline_string_size(words,align,r.size.x,px).y>r.size.y:px-=1
 c.draw_multiline_string(font,r.position+Vector2.DOWN*font.get_ascent(px),words,align,r.size.x,px,maxi(1,floori(r.size.y/font.get_height(px))),tone)

static func pill(c:Control,r:Rect2,fill:Color,rim:=Color.TRANSPARENT,edge:=0):
 c.draw_style_box(Deck.frame(fill,rim,0,0,ceili(r.size.y*.5),edge),r)

static func balance(c:Control,wallet:String):
 pill(c,WALLET,Color("704d32"),CREAM,2)
 print_at(c,WALLET.position+Vector2(6,30),wallet,WALLET.size.x-12,19,CREAM,HORIZONTAL_ALIGNMENT_CENTER)

static func header(c:Control,wallet:String,back:=false):
 balance(c,wallet)
 pill(c,BACK,SEA if back else CREAM,CREAM,2)
 var ink:=CREAM if back else DARK
 Deck.Icons.draw(c,"back",BACK.position+Vector2(28,24),20,ink)
 print_at(c,BACK.position+Vector2(47,30),"Back",66,20,ink)

static func footer(c:Control,keys,action:String,board:=false,shortcut:=false,services:=false):
 var y:=FOOTER.get_center().y
 var x:=FOOTER.position.x
 var pad:bool=keys.gamepad
 if action!="":x=hint(c,Vector2(x,y),keys.menu_key(true) if pad else "Enter",action,pad)
 if board:x=hint(c,Vector2(x,y),keys.glyph("tab_pair"),"Offices",false)
 if shortcut:x=hint(c,Vector2(x,y),keys.glyph("pick_item") if pad else "Tab","Journal",pad)
 if services:hint(c,Vector2(x,y),keys.glyph("quick_ship"),"Services",pad)
 hint(c,Vector2(1115,y),keys.menu_key(false) if pad else "Esc","Back",pad)
