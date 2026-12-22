# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
enum { CALL, REPLY }
const END:=1.11
# A short pair and a sustained note. The inverse cadence confirms reception.
const FLASHES=[[Vector2(0.,.19),Vector2(.32,.51),Vector2(.66,1.11)],
 [Vector2(0.,.45),Vector2(.6,.79),Vector2(.92,1.11)]]

static func intensity(phrase:int,elapsed:float)->float:
 if phrase<0 or phrase>=FLASHES.size() or elapsed<0. or elapsed>=END:return 0.
 for window:Vector2 in FLASHES[phrase]:
  if elapsed>=window.x and elapsed<=window.y:
   return smoothstep(0.,.075,minf(elapsed-window.x,window.y-elapsed))
 return 0.
