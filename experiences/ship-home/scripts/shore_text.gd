# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Presentation only. Keep the field catalogue, catches and save keys unchanged.
const L=preload("game_language.gd")
const Catch=preload("shore_catch.gd")
const HINT_DOMAINS={"Aim":"controls","Select":"devices","Leave":"payday"}

static func t(ship,source:String,domain:="shore")->String:
 return L.t(source,domain) if ship and ship.desktop_input else source

static func product(ship,source:String)->String:
 if not ship.desktop_input or L.current()=="en":return source
 var dye:=source.to_lower().replace(" ","-")
 return L.t(dye if dye in ["saffron","sea-glass","aurora"] else source,"shore")

static func catch_title(ship,item:Dictionary)->String:
 var species:String=Catch.SPECIES[item.species][0]
 return t(ship,"%s · %d cm")%[t(ship,species,"goods"),Catch.length_cm(item)]

static func hints(ship,rows:Array)->Array:
 if ship.desktop_input:
  for row in rows:
   row[1]=L.t(row[1],HINT_DOMAINS.get(row[1],"shore"))
 return rows
