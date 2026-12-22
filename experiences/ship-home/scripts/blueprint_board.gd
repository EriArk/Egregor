# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Show the four independent print recipes. The server quote and confirm
## action stay on the computer. A blueprint never grants the finished outfit.
const S=preload("terminal_style.gd")
const Plate=preload("fabricator_plate.gd")
const BLUE:=Color("a1d8ff")
var pieces:Array[Dictionary]=[]
var shell:=false

func describe(pc,row:Dictionary):
 var plan:String=pc.PLAN_STYLE[row.id]
 var printer=pc.ship.fabricator
 var stock:Dictionary=pc.workshop.inventory
 pieces.clear();shell=plan=="empty"
 if shell:
  pieces.append({"label":"Empty cartridge","costs":{"Plastic":1},"time":stock.get("case_hours",1)})
  return
 for i in 4:
  var part:String=printer.Garment.SLOTS[i].to_lower()
  var costs:Dictionary=stock.get("recipes",{}).get(plan,{}).get(part,printer.REQUIREMENTS[plan][i])
  var hours=stock.get("print_hours",{}).get(plan,{}).get(part)
  pieces.append({"label":printer.Garment.NAMES[plan][i],"costs":costs,"time":hours})

func present(view,row:Dictionary):
 var pc=view.pc
 describe(pc,row)
 pc.action.position=Vector2(901,160);pc.action.size=Vector2(335,49)
 for i in pieces.size():
  var img:=Plate.new();view.add_child(img);img.mouse_filter=Control.MOUSE_FILTER_IGNORE
  if shell:
   img.pigment(Color("b6b9aa"));img.position=Vector2(96,409);img.size=Vector2(221,175)
  else:
   img.present(pc.ship.fabricator.Garment.STYLES.find(pc.PLAN_STYLE[row.id]),i+1,false)
   img.position=Vector2(76+i*296,419);img.size=Vector2(101,104)

func paint(v,row:Dictionary):
 var pc=v.pc
 var selected:bool=not pc.confirmation.is_empty()
 var tone:=S.GOLD if selected else BLUE
 v.line(Vector2(592,191),row.measure,284,22,S.GOLD if selected else S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 v.box(Rect2(42,349,1193,257),Color("10293f"),tone,14)
 for x in range(61,1220,20):v.draw_line(Vector2(x,406),Vector2(x,596),Color(BLUE,.053))
 for y in range(416,600,20):v.draw_line(Vector2(53,y),Vector2(1223,y),Color(BLUE,.053))
 S.Icons.draw(v,"chart",Vector2(77,378),26,tone)
 v.line(Vector2(104,387),row.name,680,25,S.INK)
 v.line(Vector2(816,385),"Print materials    ·    Held / needed",393,18,BLUE,HORIZONTAL_ALIGNMENT_RIGHT)
 v.draw_line(Vector2(62,405),Vector2(1214,405),Color(BLUE,.35))
 if shell:
  v.line(Vector2(345,449),"One extra refinery batch",754,24,S.INK)
  v.line(Vector2(345,480),"Print the shell once per extra batch of metal or dye.",850,20,S.MUTED)
  S.Icons.draw(v,"clock",Vector2(356,516),21,BLUE)
  v.line(Vector2(376,523),"%d h"%pieces[0].time,165,19,BLUE)
  bill(v,pieces[0].costs,345,566,338)
  return
 for i in pieces.size():
  var piece:=pieces[i]
  var x:=48+i*296
  if i>0:v.draw_line(Vector2(x,420),Vector2(x,586),Color(BLUE,.27))
  var rect:=Rect2(x+23,421,111,101)
  for side in [-1,1]:
   for edge in [-1,1]:
    var corner:=rect.get_center()+Vector2(side,edge)*rect.size*.5
    v.draw_line(corner,corner-Vector2(9*side,0),BLUE,1.5)
    v.draw_line(corner,corner-Vector2(0,9*edge),BLUE,1.5)
  v.paragraph(Vector2(x+149,434),piece.label,132,20,S.INK,55)
  if piece.time!=null:
   S.Icons.draw(v,"clock",Vector2(x+160,504),20,BLUE)
   v.line(Vector2(x+180,510),"%d h"%piece.time,88,18,BLUE)
  bill(v,piece.costs,x+23,554,249)

func bill(v,costs:Dictionary,x:int,y:int,width:int):
 var pc=v.pc
 var step:=mini(27,floori(52./maxi(1,costs.size())))
 for key in costs:
  var held:int=pc.workshop.units("material",key)
  var tint:=S.MUTED if not pc.online() else (S.AQUA if held>=costs[key] else S.GOLD)
  var amount:="%s / %d"%[str(held) if pc.online() else "—",costs[key]]
  v.draw_circle(Vector2(x+4,y-6),3.5,tint)
  v.line(Vector2(x+16,y),key,width-108,18,S.MUTED)
  v.line(Vector2(x+width-90,y),amount,90,18,tint,HORIZONTAL_ALIGNMENT_RIGHT)
  y+=step
