# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local +Z is forward on both vehicles. Suspension, access hinges and the
## four axles remain in MissionDeck's coordinate system on and off the ship.
const Kit = preload("res://scripts/wayfarer_engine_kit.gd")
const KITE = preload("res://assets/wayfarer_engine/_kite.res")
const BUGGY = preload("res://assets/wayfarer_engine/_buggy.res")
const TIRE = preload("res://assets/wayfarer_engine/_wheel.res")
const RAIL = preload("res://assets/wayfarer_engine/_rail.res")
var hold := Kit.new()
var field := Kit.new(true)

func fighter(base:Node3D, solid:bool) -> void:
 var kit:=hold if solid else field
 kit.replace(base)
 kit.fit(base,"Kite",KITE)

func buggy(base:Node3D, solid:bool, wheels:Array) -> void:
 var kit:=hold if solid else field
 kit.replace(base)
 kit.fit(base,"RoverBody",BUGGY)
 for pivot:Node3D in wheels:
  kit.fit(pivot,"HubAndTire",TIRE,Vector3.ZERO,PI if pivot.position.x<0. else 0.)

func rail(hinge:Node3D) -> void:
 var kit:=hold if hinge.position.y>.8 else field
 kit.replace(hinge)
 kit.fit(hinge,"AccessBar",RAIL)
