# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Stable addresses, independent of simulator ticks, language or ownership.
const EPOCH:="nearshore-1"
const SECTOR:=4
const GATE:=75
const HOME:=76
const BERTH:=33
const RADIUS:=256.
const ANGLE:=3.90
const PIER:=Vector3(-12,.12,57)
const SEED:=[{
 "name":"Nearshore","seed":"nearshore/v1","center":Vector3(-32,1,-12),
 "origin":Vector3(-85000,1100,14500),"tint":Color("ffce8c"),
 "office":"Keel Exchange","industry":"rigging","goods":[2,1],
 "workrooms":["TRANSIT HALL","MATERIALS LAB"],
 "key":"keel-exchange","courier":"Bobbin","lifeboat":"Dawn Watch",
 "islands":[
  {"name":"Threshold Isle","key":"threshold-isle","form":"ridge","goods":[1,2],
   "district":"exchange","shipyard":true,"centre":true,"contour":[RADIUS,ANGLE]},
  {"name":"Spindle Heath","key":"spindle-heath","form":"mesa","goods":[1,0],"district":"mine"},
  {"name":"Long Window","key":"long-window","form":"ridge","goods":[0,1],"district":"nursery"}]}]

static func seed()->Dictionary:
 return {"epoch":EPOCH,"origin":HOME,"gate":GATE,"source":0,"sector":SEED[0].name}
