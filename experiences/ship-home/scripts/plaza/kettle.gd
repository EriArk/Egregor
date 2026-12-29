# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Kettle physics belong to one visit. A gentle boil never spoils the
## ingredients and a pilot can change the setting without racing a clock.
const Recipe=preload("recipe.gd")
const COLD:=20.
const RISE:=42.
const FALL:=25.
const HOLD:=.65
var island:=-1
var leaves:=-1
var setting:=-1
var degrees:=COLD
var turn:=0.
var settled:=0.

func reset()->void:
 island=-1;leaves=-1;setting=-1;degrees=COLD;turn=0.;settled=0.

func light(id:int,blend:int,mark:int)->bool:
 if id<24 or blend not in [0,1,2] or mark not in [0,1,2]:return false
 if island!=id or leaves!=blend:reset()
 if setting==mark:return false
 island=id;leaves=blend;setting=mark;settled=0.
 return true

func at_rest()->bool:return setting>=0 and settled>=HOLD
func right()->bool:return setting>=0 and setting==Recipe.setting(island,leaves)
func brewed(id:int,blend:int)->bool:return island==id and leaves==blend and at_rest() and right()
func hot()->float:return clampf((degrees-COLD)/(Recipe.TEMP[-1]-COLD),0.,1.)
func update(dt:float)->bool:
 if setting<0 or dt<=0. or not is_finite(dt) or at_rest():return false
 var target:float=Recipe.TEMP[setting]
 var rate:=RISE if degrees<target else FALL
 var rest:=maxf(0.,dt-absf(target-degrees)/rate)
 turn=fposmod(turn+minf(dt,dt-rest+HOLD-settled)*.63,1.)
 degrees=move_toward(degrees,target,dt*rate)
 settled=minf(HOLD,settled+rest)
 return at_rest()
