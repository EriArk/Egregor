# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/population.gd"

# Shopkeepers work at the storefronts. Keep the same identities, dialogue and
# rental projections as the Crates square, without its off-island room teleports.
func merchant(species:String,at:Vector3,yaw:float,title:String,detail:String,approach:Vector3) -> void:
 if world.counters.has(title):
  var desk:Dictionary=world.counters[title]
  at=desk.seller;yaw=desk.yaw;approach=desk.position
 super(species,at,yaw,title,detail,approach)

func ground(at:Vector3) -> Vector3:
 at.y=.145 if at.z>=59. else .03
 return at
