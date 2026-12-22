# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rearrange only personal, movable stops. Never turn a pickup, delivery,
## pinned call, return endpoint, or a live dispatch into a free target.
const Plan=preload("passage_plan.gd")
var edges:={}
var bound:={}
var original:=[]
var champion:=[]
var score:=[]
var candidates:=0

static func obligations(f)->Dictionary:
 var lot:Dictionary=f.get_parent().computer.freight.manifest()
 var ids:={}
 if not lot.is_empty():
  ids[int(lot.source)]=true;ids[int(lot.dest)]=true
 var orbit:int=f.avionics.world.orbital.destination()
 if orbit>=0:ids[orbit]=true
 return ids

static func fixed(row:Dictionary,required:Dictionary)->bool:
 return row.pin or row.intent in Plan.HARD or required.has(row.id)

func evaluate(f,rows:Array)->Dictionary:
 var parts:=[]
 var last:=-1
 for row in rows:
  if row.id==last or last<0 and Plan.here(f)==row.id:return {}
  var pair:=Vector2i(last,row.id)
  if not edges.has(pair):edges[pair]=Plan.leg(f,last,row.id)
  if edges[pair].is_empty():return {}
  parts.append(edges[pair]);last=row.id
 return Plan.total_for(f,parts)

static func better(now:Array,previous:Array)->bool:
 if previous.is_empty():return true
 for i in now.size():
  if now[i]<previous[i]:return true
  if now[i]>previous[i]:return false
 return false

func consider(f,rows:Array)->bool:
 var result:=evaluate(f,rows)
 if result.is_empty():return false
 candidates+=1
 var rank:=[int(result.beyond),int(result.dry),result.total,roundi(result.seconds),roundi(result.burn*100.)]
 if not better(rank,score):return false
 champion=rows.duplicate();score=rank
 return true

func enumerate(f,rows:Array,free:Array,at:int):
 if at>=free.size():consider(f,rows);return
 var a:int=free[at]
 var before:Dictionary=rows[a]
 for i in range(at,free.size()):
  var b:int=free[i]
  var other:Dictionary=rows[b]
  rows[a]=other;rows[b]=before
  enumerate(f,rows,free,at+1)
  rows[a]=before;rows[b]=other

func suggest(f,rows:Array)->Dictionary:
 original=rows.duplicate(true)
 edges.clear();score.clear();champion=[];candidates=0
 if not Plan.valid(original):return {}
 var free:=[]
 bound=obligations(f)
 for i in original.size():
  if not Plan.known(f.avionics,original[i].id):return {}
  if i+1<original.size() and not fixed(original[i],bound):free.append(i)
 if free.size()<2:return {}
 var before:=evaluate(f,original)
 if before.is_empty():return {}
 consider(f,original)
 if free.size()<=6:
  enumerate(f,original.duplicate(),free,0)
 else:
  # Large lists use a bounded pair exchange. This is a suggestion, never a
  # claim to have solved a global optimum. Do not block the simulation.
  for pass_ in 4:
   var improved:=false
   for i in free.size():
    for j in range(i+1,free.size()):
     var proposal:=champion.duplicate()
     proposal[free[i]]=champion[free[j]];proposal[free[j]]=champion[free[i]]
     if consider(f,proposal):improved=true
   if not improved:break
 if original==champion:return {}
 var after:=evaluate(f,champion)
 if after.is_empty() or after.dry or after.beyond:return {}
 return {"before":before,"after":after,"rows":champion.duplicate(true),"bound":bound.duplicate()}
