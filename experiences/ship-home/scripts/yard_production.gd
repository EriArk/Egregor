# SPDX-License-Identifier: GPL-3.0-or-later
# Batch input checks and consumption adapted from The Space Project, MIT, © 2026 Kalcode.
# See licenses/Regional-simulation.md and licenses/The-Space-Project-MIT.txt.
extends RefCounted

# Commodity indices match Region Director's regional warehouse catalogue.
const COMPONENTS:=1
const INPUTS:={0:2,2:2}
const OUTPUT:=4
const CYCLE:=60
const BUFFER_BATCHES:=5

static func accepts(good:int) -> bool:
 return INPUTS.has(good)

static func has_space(stock:Array,capacity:int) -> bool:
 return int(stock[COMPONENTS])+OUTPUT<=capacity

static func ready(stock:Array) -> bool:
 for good:int in INPUTS:
  if stock[good]<INPUTS[good]:return false
 return true

# The deadline is also the reservation for the four output slots. A yard only
# imports its inputs; freight pickups may free more slots while a batch runs.
static func tick(port:Dictionary,now:int,capacity:int) -> void:
 var stock:Array=port.stock
 if port.batch_due>0:
  if now<port.batch_due:return
  stock[COMPONENTS]+=OUTPUT
  port.batches+=1;port.batch_due=0
 if not has_space(stock,capacity) or not ready(stock):return
 for good:int in INPUTS:stock[good]-=INPUTS[good]
 port.batch_due=now+CYCLE
